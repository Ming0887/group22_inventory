"""HS256 token issuing/verification for the admin API.

The admin API does not store passwords and does not touch ``auth.users``
credential material: password verification is delegated to Supabase Auth.
After that check succeeds and the caller's ``profiles.role`` is confirmed to be
``admin``, this module issues a short-lived token of our own.
"""

from __future__ import annotations

from datetime import datetime, timedelta, timezone
from typing import Any

from jose import JWTError, jwt

from .config import Settings, get_settings

ADMIN_ROLE = "admin"


class TokenError(Exception):
    """Raised when a token is missing, malformed, mis-signed or expired."""


def _settings(settings: Settings | None = None) -> Settings:
    return settings or get_settings()


def create_access_token(
    subject: str,
    role: str = ADMIN_ROLE,
    *,
    email: str | None = None,
    token_version: int = 0,
    expires_minutes: int | None = None,
    settings: Settings | None = None,
) -> str:
    """Return a signed HS256 JWT with ``sub`` = user uuid and ``role``.

    ``tv`` is the account's ``profiles.token_version`` at issue time. ``logout``
    and role changes increment the stored counter, so any token carrying an
    older ``tv`` is rejected by :func:`app.deps.get_current_admin` even though
    its signature and ``exp`` are still valid.
    """
    cfg = _settings(settings)
    minutes = cfg.jwt_expire_minutes if expires_minutes is None else expires_minutes
    now = datetime.now(timezone.utc)
    payload: dict[str, Any] = {
        "sub": str(subject),
        "role": role,
        "tv": int(token_version),
        "iat": int(now.timestamp()),
        "exp": int((now + timedelta(minutes=minutes)).timestamp()),
        "iss": "smartstock-admin-api",
    }
    if email:
        payload["email"] = email
    return jwt.encode(payload, cfg.jwt_secret, algorithm=cfg.jwt_algorithm)


def decode_access_token(token: str, *, settings: Settings | None = None) -> dict[str, Any]:
    """Validate a token and return its claims. Raises :class:`TokenError`."""
    cfg = _settings(settings)
    if not token:
        raise TokenError("missing token")
    try:
        payload = jwt.decode(
            token,
            cfg.jwt_secret,
            algorithms=[cfg.jwt_algorithm],
            options={"verify_aud": False},
        )
    except JWTError as exc:  # expired, bad signature, malformed ...
        raise TokenError(str(exc)) from exc
    if not payload.get("sub"):
        raise TokenError("token is missing the subject claim")
    return payload


def token_ttl_seconds(settings: Settings | None = None) -> int:
    return int(_settings(settings).jwt_expire_minutes) * 60
