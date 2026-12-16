"""``/api/facilities`` - list and maintain store facilities.

``facilities`` columns: id, name, address, latitude, longitude, created_at.
"""

from __future__ import annotations

from fastapi import APIRouter, Depends, HTTPException, Query, status

from ..deps import get_current_admin, get_db
from ..schemas import (
    Facility,
    FacilityCreate,
    FacilityList,
    FacilityUpdate,
    MessageResponse,
)
from ..errors import to_http_error
from ..supabase_client import SupabaseClient, SupabaseError

router = APIRouter(
    prefix="/api/facilities",
    tags=["facilities"],
    dependencies=[Depends(get_current_admin)],
)

FACILITY_COLUMNS = "id,name,address,latitude,longitude,created_at"


@router.get("", response_model=FacilityList, summary="List facilities")
async def list_facilities(
    db: SupabaseClient = Depends(get_db),
    limit: int = Query(default=100, ge=1, le=500),
    offset: int = Query(default=0, ge=0),
) -> FacilityList:
    try:
        rows = await db.select(
            "facilities",
            [
                ("select", FACILITY_COLUMNS),
                ("order", "name.asc"),
                ("limit", str(limit)),
                ("offset", str(offset)),
            ],
        )
        total = await db.count("facilities")
    except SupabaseError as exc:
        raise to_http_error(exc) from None

    return FacilityList(items=[Facility(**row) for row in rows], total=total)


@router.post(
    "",
    response_model=Facility,
    status_code=status.HTTP_201_CREATED,
    summary="Create a facility",
)
async def create_facility(
    payload: FacilityCreate,
    db: SupabaseClient = Depends(get_db),
) -> Facility:
    data = payload.model_dump(mode="json", exclude_none=True)
    try:
        rows = await db.insert("facilities", data)
    except SupabaseError as exc:
        raise to_http_error(exc) from None
    if not rows:
        raise HTTPException(status_code=502, detail="Supabase did not return the created row")
    return Facility(**rows[0])


@router.patch("/{facility_id}", response_model=Facility, summary="Update a facility")
async def update_facility(
    facility_id: int,
    payload: FacilityUpdate,
    db: SupabaseClient = Depends(get_db),
) -> Facility:
    data = payload.model_dump(mode="json", exclude_unset=True, exclude_none=True)
    if not data:
        raise HTTPException(status_code=422, detail="at least one field must be provided")
    try:
        rows = await db.update("facilities", [("id", f"eq.{facility_id}")], data)
    except SupabaseError as exc:
        raise to_http_error(exc) from None
    if not rows:
        raise HTTPException(status_code=404, detail="Facility not found")
    return Facility(**rows[0])


@router.delete("/{facility_id}", response_model=MessageResponse, summary="Delete a facility")
async def delete_facility(
    facility_id: int,
    db: SupabaseClient = Depends(get_db),
) -> MessageResponse:
    try:
        rows = await db.delete("facilities", [("id", f"eq.{facility_id}")])
    except SupabaseError as exc:
        raise to_http_error(exc) from None
    if not rows:
        raise HTTPException(status_code=404, detail="Facility not found")
    return MessageResponse(detail=f"Facility {facility_id} deleted")
