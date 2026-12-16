"""Shared FastAPI dependencies: settings, DB client and admin authentication."""

from __future__ import annotations

from dataclasses import dataclass
from typing import Any

from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from .config import Settings, get_settings
from .errors import to_http_error
from .schemas import Role
from .security import TokenError, decode_access_token
from .supabase_client import SupabaseClient, SupabaseError

# auto_error=False so that a missing header yields our own {detail: str} 401
# instead of FastAPI's default 403 payload.
bearer_scheme = HTTPBearer(auto_error=False, scheme_name="AdminBearer")


@dataclass(frozen=True)
class Principal:
    """Authenticated caller of the admin API."""

    sub: str
    role: Role = "admin"
    email: str | None = None
    token_version: int = 0
    profile: dict[str, Any] | None = None


def get_db(settings: Settings = Depends(get_settings)) -> SupabaseClient:
    """Supabase PostgREST/Auth client (overridable in tests)."""
    return SupabaseClient(settings)


def _unauthorized(detail: str = "Invalid or expired token") -> HTTPException:
    return HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail=detail,
        headers={"WWW-Authenticate": "Bearer"},
    )


async def get_current_admin(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
    settings: Settings = Depends(get_settings),
    db: SupabaseClient = Depends(get_db),
) -> Principal:
    """Require a valid Bearer token belonging to an active admin account.

    The signature and ``role`` claim alone are not enough: the profile is
    re-read on every request so that a demoted, disabled or deleted account
    loses access immediately instead of keeping it for the token's lifetime.
    """
    if credentials is None or not (credentials.credentials or "").strip():
        raise _unauthorized("Not authenticated")
    if (credentials.scheme or "").lower() != "bearer":
        raise _unauthorized("Unsupported authentication scheme")
    try:
        payload = decode_access_token(credentials.credentials.strip(), settings=settings)
    except TokenError:
        raise _unauthorized() from None
    if payload.get("role") != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Admin privileges required",
        )

    user_id = str(payload["sub"])
    try:
        profile = await db.get_profile(user_id)
    except SupabaseError as exc:
        raise to_http_error(exc) from None

    if profile is None:
        raise _unauthorized("Account no longer exists")
    if profile.get("role") != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Admin privileges required",
        )
    if profile.get("active") is False:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Account is disabled",
        )

    stored_version = int(profile.get("token_version") or 0)
    token_version = int(payload.get("tv") or 0)
    if token_version < stored_version:
        # Logout / forced sign-out bumped the counter: this token is stale.
        raise _unauthorized("Session ended, please sign in again")

    return Principal(
        sub=user_id,
        role="admin",
        email=profile.get("email") or payload.get("email"),
        token_version=stored_version,
        profile=profile,
    )


CurrentAdmin = Depends(get_current_admin)
