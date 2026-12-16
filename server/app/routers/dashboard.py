"""``GET /api/dashboard`` - aggregate counters for the web admin."""

from __future__ import annotations

from datetime import date, datetime, timedelta, timezone

from fastapi import APIRouter, Depends, HTTPException

from ..config import Settings, get_settings
from ..deps import get_current_admin, get_db
from ..schemas import DashboardStats
from ..supabase_client import SupabaseClient, SupabaseError

router = APIRouter(
    prefix="/api",
    tags=["dashboard"],
    dependencies=[Depends(get_current_admin)],
)


@router.get("/dashboard", response_model=DashboardStats, summary="Dashboard counters")
async def dashboard(
    db: SupabaseClient = Depends(get_db),
    settings: Settings = Depends(get_settings),
) -> DashboardStats:
    today = date.today()
    horizon = today + timedelta(days=max(settings.expiring_soon_days, 1))
    today_iso = today.isoformat()
    horizon_iso = horizon.isoformat()

    try:
        total_products = await db.count("products")
        expired = await db.count("products", [("expiry_date", f"lt.{today_iso}")])
        expiring_soon = await db.count(
            "products",
            [
                ("expiry_date", f"gte.{today_iso}"),
                ("expiry_date", f"lte.{horizon_iso}"),
            ],
        )
        total_users = await db.count("profiles")
    except SupabaseError as exc:
        raise HTTPException(status_code=exc.status_code, detail=exc.detail) from None

    return DashboardStats(
        total_products=total_products,
        expiring_soon=expiring_soon,
        expired=expired,
        total_users=total_users,
        generated_at=datetime.now(timezone.utc),
    )
