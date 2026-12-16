"""``GET /api/facilities`` - read-only list of facilities.

``facilities`` columns: id, name, address, latitude, longitude, created_at.
"""

from __future__ import annotations

from fastapi import APIRouter, Depends, HTTPException, Query

from ..deps import get_current_admin, get_db
from ..schemas import Facility, FacilityList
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
        raise HTTPException(status_code=exc.status_code, detail=exc.detail) from None

    return FacilityList(items=[Facility(**row) for row in rows], total=total)
