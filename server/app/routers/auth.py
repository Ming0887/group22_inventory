"""Admin authentication endpoints.

Flow for ``POST /api/login``:
1. verify email/password against Supabase Auth REST
   (``POST /auth/v1/token?grant_type=password``) - passwords never reach us;
2. read ``profiles.role`` through PostgREST with the service_role key and
   reject non-admins with 403;
3. issue our own short-lived HS256 JWT (``sub`` = user uuid, ``role`` =
   ``admin``), which is what every protected endpoint accepts.
"""

from __future__ import annotations

from fastapi import APIRouter, Depends, HTTPException, status

from ..config import Settings, get_settings
from ..deps import Principal, get_current_admin, get_db
from ..schemas import (
    AdminUser,
    LoginRequest,
    MeResponse,
    MessageResponse,
    TokenResponse,
)
from ..security import create_access_token, token_ttl_seconds
from ..supabase_client import AuthError, SupabaseClient, SupabaseError

router = APIRouter(prefix="/api", tags=["auth"])


@router.post("/login", response_model=TokenResponse, summary="Admin login")
async def login(
    payload: LoginRequest,
    db: SupabaseClient = Depends(get_db),
    settings: Settings = Depends(get_settings),
) -> TokenResponse:
    try:
        auth_result = await db.sign_in_with_password(payload.email, payload.password)
    except AuthError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password",
        ) from None
    except SupabaseError as exc:
        raise HTTPException(status_code=exc.status_code, detail=exc.detail) from None

    user = auth_result.get("user") or {}
    user_id = str(user.get("id"))
    email = user.get("email") or payload.email

    profile = await _profile_or_502(db, user_id)
    if profile is None or profile.get("role") != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Admin privileges required",
        )

    display_name = profile.get("display_name") or ""
    token = create_access_token(user_id, "admin", email=email, settings=settings)
    return TokenResponse(
        access_token=token,
        expires_in=token_ttl_seconds(settings),
        role="admin",
        user=AdminUser(
            id=user_id,
            email=email,
            display_name=display_name,
            full_name=display_name,
            role="admin",
        ),
    )


@router.post("/refresh", response_model=TokenResponse, summary="Rotate the admin token")
async def refresh(
    principal: Principal = Depends(get_current_admin),
    db: SupabaseClient = Depends(get_db),
    settings: Settings = Depends(get_settings),
) -> TokenResponse:
    """Re-issue a token for the caller; role is re-checked against the DB."""
    profile = await _profile_or_502(db, principal.sub)
    if profile is None or profile.get("role") != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Admin privileges required",
        )
    display_name = profile.get("display_name") or ""
    token = create_access_token(
        principal.sub, "admin", email=principal.email, settings=settings
    )
    return TokenResponse(
        access_token=token,
        expires_in=token_ttl_seconds(settings),
        role="admin",
        user=AdminUser(
            id=principal.sub,
            email=principal.email,
            display_name=display_name,
            full_name=display_name,
            role="admin",
        ),
    )


@router.post("/logout", response_model=MessageResponse, summary="Logout")
async def logout(principal: Principal = Depends(get_current_admin)) -> MessageResponse:
    """Tokens are stateless: the client discards it. Endpoint provided so the
    web admin has a uniform call to make."""
    return MessageResponse(detail="Logged out")


@router.get("/me", response_model=MeResponse, summary="Current admin profile")
async def me(
    principal: Principal = Depends(get_current_admin),
    db: SupabaseClient = Depends(get_db),
) -> MeResponse:
    profile = await _profile_or_502(db, principal.sub)
    if profile is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Profile not found",
        )
    display_name = profile.get("display_name") or ""
    return MeResponse(
        id=str(profile.get("id", principal.sub)),
        email=principal.email,
        display_name=display_name,
        full_name=display_name,
        role=profile.get("role", "user"),
    )


async def _profile_or_502(db: SupabaseClient, user_id: str) -> dict | None:
    try:
        return await db.get_profile(user_id)
    except SupabaseError as exc:
        raise HTTPException(status_code=exc.status_code, detail=exc.detail) from None
