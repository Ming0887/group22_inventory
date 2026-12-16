"""Thin async client for Supabase Auth REST + PostgREST.

Every database read/write performed by this service goes through PostgREST
using the **service_role** key, which bypasses Row Level Security. That is why
the key is only ever read from the server-side settings and never returned in
an API response.
"""

from __future__ import annotations

from typing import Any, Iterable

import httpx

from .config import Settings, get_settings


class SupabaseError(Exception):
    """Upstream (Supabase) failure, mapped to ``{detail: str}`` by the API."""

    def __init__(self, status_code: int, detail: str) -> None:
        super().__init__(detail)
        self.status_code = status_code
        self.detail = detail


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
            async with httpx.AsyncClient(timeout=self.settings.upstream_timeout_seconds) as client:
                response = await client.request(
                    method,
                    url,
                    params=params,
                    json=json,
                    headers=headers or self._service_headers(),
                )
        except httpx.HTTPError as exc:
            raise SupabaseError(502, f"Supabase request failed: {exc}") from exc
        if response.status_code >= 400:
            raise SupabaseError(
                502,
                f"Supabase returned {response.status_code}: {_error_snippet(response)}",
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
            async with httpx.AsyncClient(timeout=self.settings.upstream_timeout_seconds) as client:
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
            raise SupabaseError(
                502,
                f"Supabase auth returned {response.status_code}: {_error_snippet(response)}",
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
            [("select", "id,display_name,role,created_at"), ("id", f"eq.{user_id}"), ("limit", "1")],
        )
        return rows[0] if rows else None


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


__all__ = ["AuthError", "SupabaseClient", "SupabaseError", "iter_pairs"]
