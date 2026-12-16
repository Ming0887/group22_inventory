"""Shared FastAPI dependencies: settings, DB client and admin authentication."""

from __future__ import annotations

from dataclasses import dataclass

from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from .config import Settings, get_settings
from .schemas import Role
from .security import TokenError, decode_access_token
from .supabase_client import SupabaseClient

# auto_error=False so that a missing header yields our own {detail: str} 401
# instead of FastAPI's default 403 payload.
bearer_scheme = HTTPBearer(auto_error=False, scheme_name="AdminBearer")


@dataclass(frozen=True)
class Principal:
    """Authenticated caller of the admin API."""

    sub: str
    role: Role = "admin"
    email: str | None = None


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
) -> Principal:
    """Require a valid Bearer token whose ``role`` claim is ``admin``."""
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
    return Principal(sub=str(payload["sub"]), role="admin", email=payload.get("email"))


CurrentAdmin = Depends(get_current_admin)
