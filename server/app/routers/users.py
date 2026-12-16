"""User (``profiles``) administration endpoints.

``profiles`` columns: id, display_name, role, created_at. The display name is
persisted in ``display_name``; ``full_name`` is accepted/echoed as an alias.
"""

from __future__ import annotations

from fastapi import APIRouter, Depends, HTTPException, Query, status

from ..deps import Principal, get_current_admin, get_db
from ..errors import to_http_error
from ..schemas import AdminUserRow, UserCreate, UserList, UserUpdate
from ..supabase_client import SupabaseClient, SupabaseError

router = APIRouter(
    prefix="/api/users",
    tags=["users"],
    dependencies=[Depends(get_current_admin)],
)

USER_COLUMNS = "id,email,display_name,role,active,created_at"


def _escape(value: str) -> str:
    return value.replace(",", " ").replace("(", " ").replace(")", " ").strip()


@router.get("", response_model=UserList, summary="List users")
async def list_users(
    db: SupabaseClient = Depends(get_db),
    limit: int = Query(default=50, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
    search: str | None = Query(default=None, description="Match display_name"),
    role: str | None = Query(default=None, pattern="^(user|admin)$"),
) -> UserList:
    filters: list[tuple[str, str]] = [("select", USER_COLUMNS)]
    if search:
        filters.append(("display_name", f"ilike.*{_escape(search)}*"))
    if role:
        filters.append(("role", f"eq.{role}"))

    query = list(filters)
    query.extend(
        [("order", "created_at.desc"), ("limit", str(limit)), ("offset", str(offset))]
    )

    try:
        rows = await db.select("profiles", query)
        total = await db.count("profiles", filters)
    except SupabaseError as exc:
        raise to_http_error(exc) from None

    return UserList(
        items=[AdminUserRow(**row) for row in rows],
        total=total,
        limit=limit,
        offset=offset,
    )


@router.post(
    "",
    response_model=AdminUserRow,
    status_code=status.HTTP_201_CREATED,
    summary="Create a user",
)
async def create_user(
    payload: UserCreate,
    db: SupabaseClient = Depends(get_db),
) -> AdminUserRow:
    """Provision an account: ``auth.users`` row first, ``profiles`` row after.

    Passwords can only be set through the Supabase Auth admin API, which is why
    this endpoint exists instead of a plain ``profiles`` insert.
    """
    try:
        created = await db.create_auth_user(
            payload.email, payload.password, payload.display()
        )
        user_id = str(created.get("id") or "")
        if not user_id:
            raise HTTPException(status_code=502, detail="Account creation failed")

        profile = await db.get_profile(user_id)
        if profile is None:
            # ``handle_new_user()`` usually inserts the row; if it is not
            # installed, create it here so the account is still usable.
            rows = await db.insert(
                "profiles",
                [
                    {
                        "id": user_id,
                        "email": payload.email,
                        "display_name": payload.display(),
                        "role": payload.role,
                    }
                ],
            )
            profile = rows[0] if rows else {"id": user_id, "role": payload.role}

        patch: dict[str, object] = {}
        if profile.get("role") != payload.role:
            patch["role"] = payload.role
        if payload.email and profile.get("email") != payload.email:
            patch["email"] = payload.email
        if patch:
            rows = await db.update("profiles", [("id", f"eq.{user_id}")], patch)
            profile = rows[0] if rows else {**profile, **patch}
    except SupabaseError as exc:
        raise to_http_error(exc) from None

    return AdminUserRow(**profile)


@router.patch("/{user_id}", response_model=AdminUserRow, summary="Update a user")
async def update_user(
    user_id: str,
    payload: UserUpdate,
    principal: Principal = Depends(get_current_admin),
    db: SupabaseClient = Depends(get_db),
) -> AdminUserRow:
    if user_id == principal.sub and payload.role == "user":
        raise HTTPException(
            status_code=400,
            detail="You cannot revoke your own admin role",
        )
    if user_id == principal.sub and payload.active is False:
        raise HTTPException(
            status_code=400,
            detail="You cannot disable your own account",
        )

    data = payload.to_payload()
    if not data:
        raise HTTPException(status_code=422, detail="at least one field must be provided")

    try:
        rows = await db.update("profiles", [("id", f"eq.{user_id}")], data)
        if data.get("active") is False:
            # Disabling an account must also drop its outstanding tokens.
            await db.bump_token_version(user_id)
    except SupabaseError as exc:
        raise to_http_error(exc) from None
    if not rows:
        raise HTTPException(status_code=404, detail="User not found")
    return AdminUserRow(**rows[0])
