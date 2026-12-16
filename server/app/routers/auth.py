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
        raise to_http_error(exc) from None

    user = auth_result.get("user") or {}
    user_id = str(user.get("id"))
    email = user.get("email") or payload.email

    profile = await _profile_or_error(db, user_id)
    if profile is None or profile.get("role") != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Admin privileges required",
        )
    if profile.get("active") is False:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Account is disabled",
        )

    display_name = profile.get("display_name") or ""
    token = create_access_token(
        user_id,
        "admin",
        email=email,
        token_version=int(profile.get("token_version") or 0),
        settings=settings,
    )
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
    settings: Settings = Depends(get_settings),
) -> TokenResponse:
    """Re-issue a token for the caller.

    ``get_current_admin`` already re-read the profile, so no second query is
    needed: role, ``active`` and ``token_version`` are known to be current.
    """
    profile = principal.profile or {}
    display_name = profile.get("display_name") or ""
    token = create_access_token(
        principal.sub,
        "admin",
        email=principal.email,
        token_version=principal.token_version,
        settings=settings,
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
async def logout(
    principal: Principal = Depends(get_current_admin),
    db: SupabaseClient = Depends(get_db),
) -> MessageResponse:
    """Revoke every outstanding token for this account.

    JWTs cannot be "deleted", so logout increments ``profiles.token_version``:
    every token whose ``tv`` claim is now stale is rejected by
    ``get_current_admin`` on the next request.
    """
    try:
        await db.bump_token_version(principal.sub, principal.token_version)
    except SupabaseError as exc:
        raise to_http_error(exc) from None
    return MessageResponse(detail="Logged out")


@router.get("/me", response_model=MeResponse, summary="Current admin profile")
async def me(principal: Principal = Depends(get_current_admin)) -> MeResponse:
    profile = principal.profile or {}
    display_name = profile.get("display_name") or ""
    return MeResponse(
        id=str(profile.get("id", principal.sub)),
        email=profile.get("email") or principal.email,
        display_name=display_name,
        full_name=display_name,
        role=profile.get("role", "admin"),
        active=profile.get("active", True),
        last_login_at=None,
    )


async def _profile_or_error(db: SupabaseClient, user_id: str) -> dict | None:
    try:
        return await db.get_profile(user_id)
    except SupabaseError as exc:
        raise to_http_error(exc) from None
