"""User (``profiles``) administration endpoints.

``profiles`` columns: id, display_name, role, created_at. The display name is
persisted in ``display_name``; ``full_name`` is accepted/echoed as an alias.
"""

from __future__ import annotations

from fastapi import APIRouter, Depends, HTTPException, Query

from ..deps import Principal, get_current_admin, get_db
from ..schemas import AdminUserRow, UserList, UserUpdate
from ..supabase_client import SupabaseClient, SupabaseError

router = APIRouter(
    prefix="/api/users",
    tags=["users"],
    dependencies=[Depends(get_current_admin)],
)

USER_COLUMNS = "id,display_name,role,created_at"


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
        raise HTTPException(status_code=exc.status_code, detail=exc.detail) from None

    return UserList(
        items=[AdminUserRow(**row) for row in rows],
        total=total,
        limit=limit,
        offset=offset,
    )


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

    data = payload.to_payload()
    if not data:
        raise HTTPException(status_code=422, detail="at least one field must be provided")

    try:
        rows = await db.update("profiles", [("id", f"eq.{user_id}")], data)
    except SupabaseError as exc:
        raise HTTPException(status_code=exc.status_code, detail=exc.detail) from None
    if not rows:
        raise HTTPException(status_code=404, detail="User not found")
    return AdminUserRow(**rows[0])
