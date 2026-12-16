"""Thin async client for Supabase Auth REST + PostgREST.

Every database read/write performed by this service goes through PostgREST
using the **service_role** key, which bypasses Row Level Security. That is why
the key is only ever read from the server-side settings and never returned in
an API response.
"""

from __future__ import annotations

import re
from typing import Any, Iterable

import httpx

from .config import Settings, get_settings

# Columns read by every profile lookup. ``email``/``active``/``token_version``
# are added by ``supabase/migrations/00xx_profiles_hardening.sql``.
PROFILE_COLUMNS = "id,email,display_name,role,active,token_version,created_at"

# One shared connection pool for the whole process: creating an AsyncClient per
# request added a TLS handshake to every PostgREST call.
_shared_client: httpx.AsyncClient | None = None


def get_http_client(settings: Settings | None = None) -> httpx.AsyncClient:
    """Return the process-wide ``httpx.AsyncClient`` (created on first use)."""
    global _shared_client
    if _shared_client is None or _shared_client.is_closed:
        cfg = settings or get_settings()
        _shared_client = httpx.AsyncClient(
            timeout=cfg.upstream_timeout_seconds,
            limits=httpx.Limits(max_connections=20, max_keepalive_connections=10),
            headers={"User-Agent": "smartstock-admin-api"},
        )
    return _shared_client


async def close_http_client() -> None:
    """Close the shared pool (called from the FastAPI lifespan shutdown)."""
    global _shared_client
    if _shared_client is not None and not _shared_client.is_closed:
        await _shared_client.aclose()
    _shared_client = None


class SupabaseError(Exception):
    """Upstream (Supabase) failure, mapped to ``{detail: str}`` by the API.

    ``status_code`` is the status this service wants to answer with when no
    richer mapping applies; ``upstream_status`` / ``code`` / ``constraint``
    carry the raw PostgREST details so ``app.errors`` can translate them
    without leaking schema names to the client.
    """

    def __init__(
        self,
        status_code: int,
        detail: str,
        *,
        upstream_status: int | None = None,
        code: str = "",
        constraint: str = "",
    ) -> None:
        super().__init__(detail)
        self.status_code = status_code
        self.detail = detail
        self.upstream_status = upstream_status
        self.code = code
        self.constraint = constraint


class AuthError(SupabaseError):
    """Supabase Auth rejected the credentials."""


class SupabaseClient:
    """Minimal PostgREST/Auth client (no supabase-py dependency)."""

    def __init__(self, settings: Settings | None = None) -> None:
        self.settings = settings or get_settings()

    # ------------------------------------------------------------------
    # low level plumbing
    # ------------------------------------------------------------------
    def _service_headers(self, prefer: str | None = None) -> dict[str, str]:
        key = self.settings.supabase_service_role_key
        headers = {
            "apikey": key,
            "Authorization": f"Bearer {key}",
            "Content-Type": "application/json",
            "Accept": "application/json",
        }
        if prefer:
            headers["Prefer"] = prefer
        return headers

    def _table_url(self, table: str) -> str:
        if not self.settings.rest_url.startswith("http"):
            raise SupabaseError(500, "SUPABASE_URL is not configured")
        return f"{self.settings.rest_url}/{table}"

    async def _request(
        self,
        method: str,
        url: str,
        *,
        params: Any = None,
        json: Any = None,
        headers: dict[str, str] | None = None,
    ) -> httpx.Response:
        try:
            response = await get_http_client(self.settings).request(
                method,
                url,
                params=params,
                json=json,
                headers=headers or self._service_headers(),
            )
        except httpx.HTTPError as exc:
            raise SupabaseError(502, f"Supabase request failed: {exc}") from exc
        if response.status_code >= 400:
            body = _error_body(response)
            message = _error_snippet(response)
            raise SupabaseError(
                502,
                f"Supabase returned {response.status_code}: {message}",
                upstream_status=response.status_code,
                code=str(body.get("code") or ""),
                constraint=_constraint_name(" ".join(
                    str(body.get(key) or "") for key in ("message", "details", "hint")
                )),
            )
        return response

    # ------------------------------------------------------------------
    # Auth REST
    # ------------------------------------------------------------------
    async def sign_in_with_password(self, email: str, password: str) -> dict[str, Any]:
        """``POST /auth/v1/token?grant_type=password``.

        Supabase (GoTrue) is the only component that ever sees the password.
        """
        if not self.settings.base_url:
            raise SupabaseError(500, "SUPABASE_URL is not configured")
        key = self.settings.supabase_service_role_key
        headers = {"apikey": key, "Content-Type": "application/json"}
        try:
            client = get_http_client(self.settings)
            response = await client.post(
                self.settings.password_token_url,
                json={"email": email, "password": password},
                headers=headers,
            )
        except httpx.HTTPError as exc:
            raise SupabaseError(502, f"Supabase auth request failed: {exc}") from exc

        if response.status_code in (400, 401, 403, 422):
            raise AuthError(401, "Invalid email or password")
        if response.status_code >= 400:
            body = _error_body(response)
            raise SupabaseError(
                502,
                f"Supabase auth returned {response.status_code}: {_error_snippet(response)}",
                upstream_status=response.status_code,
                code=str(body.get("code") or ""),
            )
        payload = response.json()
        user = payload.get("user") or {}
        if not user.get("id"):
            raise SupabaseError(502, "Supabase auth response did not include a user id")
        return payload

    # ------------------------------------------------------------------
    # PostgREST
    # ------------------------------------------------------------------
    async def select(self, table: str, params: Any = None) -> list[dict[str, Any]]:
        response = await self._request("GET", self._table_url(table), params=params)
        data = response.json()
        return data if isinstance(data, list) else [data]

    async def count(self, table: str, params: Any = None) -> int:
        query: list[tuple[str, str]] = [("select", "id"), ("limit", "1")]
        query.extend(_as_pairs(params))
        headers = self._service_headers(prefer="count=exact")
        response = await self._request("GET", self._table_url(table), params=query, headers=headers)
        return _parse_content_range(response.headers.get("content-range"))

    async def insert(self, table: str, rows: dict[str, Any] | list[dict[str, Any]]) -> list[dict[str, Any]]:
        response = await self._request(
            "POST",
            self._table_url(table),
            json=rows,
            headers=self._service_headers(prefer="return=representation"),
        )
        data = response.json()
        return data if isinstance(data, list) else [data]

    async def update(self, table: str, params: Any, payload: dict[str, Any]) -> list[dict[str, Any]]:
        response = await self._request(
            "PATCH",
            self._table_url(table),
            params=params,
            json=payload,
            headers=self._service_headers(prefer="return=representation"),
        )
        data = response.json()
        return data if isinstance(data, list) else [data]

    async def delete(self, table: str, params: Any) -> list[dict[str, Any]]:
        response = await self._request(
            "DELETE",
            self._table_url(table),
            params=params,
            headers=self._service_headers(prefer="return=representation"),
        )
        if not response.content:
            return []
        data = response.json()
        return data if isinstance(data, list) else [data]

    # ------------------------------------------------------------------
    # convenience wrappers used by the routers
    # ------------------------------------------------------------------
    async def get_profile(self, user_id: str) -> dict[str, Any] | None:
        rows = await self.select(
            "profiles",
            [
                ("select", PROFILE_COLUMNS),
                ("id", f"eq.{user_id}"),
                ("limit", "1"),
            ],
        )
        return rows[0] if rows else None

    async def bump_token_version(self, user_id: str, current: int = 0) -> int:
        """Invalidate every token already issued to ``user_id``.

        ``get_current_admin`` compares the ``tv`` claim with the stored value,
        so a single increment logs the account out everywhere.
        """
        rows = await self.update(
            "profiles",
            [("id", f"eq.{user_id}")],
            {"token_version": int(current) + 1},
        )
        return int(rows[0].get("token_version", current + 1)) if rows else current + 1

    # ------------------------------------------------------------------
    # Auth Admin REST (used by ``python -m app.seed``)
    # ------------------------------------------------------------------
    async def create_auth_user(
        self, email: str, password: str, display_name: str = ""
    ) -> dict[str, Any]:
        """Create a pre-confirmed ``auth.users`` row via the service_role key."""
        if not self.settings.base_url:
            raise SupabaseError(500, "SUPABASE_URL is not configured")
        payload: dict[str, Any] = {
            "email": email,
            "password": password,
            "email_confirm": True,
        }
        if display_name:
            payload["user_metadata"] = {"name": display_name}
        try:
            response = await get_http_client(self.settings).post(
                f"{self.settings.base_url}/auth/v1/admin/users",
                json=payload,
                headers=self._service_headers(),
            )
        except httpx.HTTPError as exc:
            raise SupabaseError(502, f"Supabase auth request failed: {exc}") from exc
        if response.status_code >= 400:
            body = _error_body(response)
            message = _error_snippet(response)
            if response.status_code in (400, 409, 422) and "already" in message.lower():
                # GoTrue refuses duplicate emails; report it as a conflict
                # rather than as an upstream failure.
                raise SupabaseError(
                    409,
                    message,
                    upstream_status=response.status_code,
                    code="EMAIL_TAKEN",
                )
            raise SupabaseError(
                502,
                f"Supabase admin create user failed {response.status_code}: {message}",
                upstream_status=response.status_code,
                code=str(body.get("code") or ""),
            )
        body = response.json()
        user = body.get("user") or body
        if not user.get("id"):
            raise SupabaseError(502, "Supabase did not return the created user id")
        return user

    async def promote_to_admin(self, user_id: str) -> dict[str, Any]:
        rows = await self.update(
            "profiles", [("id", f"eq.{user_id}")], {"role": "admin"}
        )
        return rows[0] if rows else {}


# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------
def _as_pairs(params: Any) -> list[tuple[str, str]]:
    if not params:
        return []
    if isinstance(params, dict):
        return [(str(k), str(v)) for k, v in params.items()]
    return [(str(k), str(v)) for k, v in params]


def _parse_content_range(value: str | None) -> int:
    """``content-range`` looks like ``0-0/42`` or ``*/0``."""
    if not value or "/" not in value:
        return 0
    tail = value.rsplit("/", 1)[-1].strip()
    if tail in ("", "*"):
        return 0
    try:
        return int(tail)
    except ValueError:
        return 0


def _error_body(response: httpx.Response) -> dict[str, Any]:
    """Return the JSON error body (PostgREST/GoTrue) or an empty dict."""
    try:
        body = response.json()
    except ValueError:
        return {}
    return body if isinstance(body, dict) else {}


# Postgres quotes the failing constraint: ``violates check constraint "..."``
# / ``violates foreign key constraint "..."``.
_CONSTRAINT_RE = re.compile(r'constraint\s+"([^"]+)"', re.IGNORECASE)


def _constraint_name(message: str) -> str:
    match = _CONSTRAINT_RE.search(message or "")
    return match.group(1) if match else ""


def _error_snippet(response: httpx.Response) -> str:
    try:
        body = response.json()
    except ValueError:
        return (response.text or "")[:200]
    if isinstance(body, dict):
        for key in ("message", "error_description", "msg", "details", "error", "hint"):
            if body.get(key):
                return str(body[key])[:200]
    return str(body)[:200]


def iter_pairs(pairs: Iterable[tuple[str, str]]) -> list[tuple[str, str]]:
    return [(str(k), str(v)) for k, v in pairs]


__all__ = [
    "AuthError",
    "PROFILE_COLUMNS",
    "SupabaseClient",
    "SupabaseError",
    "close_http_client",
    "get_http_client",
    "iter_pairs",
]
