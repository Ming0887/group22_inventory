"""Translate upstream Supabase/PostgREST failures into client-facing errors.

Before this module existed every upstream 4xx was surfaced as ``502`` together
with the raw Postgres message (table name, constraint name, failing row). That
leaked schema details to the browser and turned ordinary input mistakes into
"server errors". The mapping below keeps the technical detail in the server log
while returning a short, actionable message to the client.
"""

from __future__ import annotations

import logging

from fastapi import HTTPException

from .supabase_client import SupabaseError

logger = logging.getLogger("smartstock.admin.upstream")

# Constraint name -> (HTTP status, user facing message).
# Names come from ``supabase/schema.sql`` and the migrations.
CONSTRAINT_RULES: dict[str, tuple[int, str]] = {
    "products_category_check": (
        422,
        "category must be one of: Food, Dairy, Drinks, Others",
    ),
    "products_name_check": (422, "name must be 2-80 characters"),
    "products_notes_check": (422, "notes must be 350 characters or fewer"),
    "products_quantity_check": (422, "quantity cannot be negative"),
    "products_min_stock_check": (422, "min_stock cannot be negative"),
    "products_user_id_fkey": (409, "The selected owner account does not exist"),
    "products_user_client_ref_idx": (409, "This product was already submitted"),
    "profiles_role_check": (422, "role must be 'user' or 'admin'"),
    "profiles_active_check": (422, "active must be true or false"),
}

# SQLSTATE -> (HTTP status, message). PostgREST reports the SQLSTATE in "code".
SQLSTATE_RULES: dict[str, tuple[int, str]] = {
    "23514": (422, "The submitted values are outside the allowed range"),
    "23503": (409, "A referenced record does not exist"),
    "23505": (409, "A record with these values already exists"),
    "23502": (422, "A required field is missing"),
    "22P02": (422, "One of the submitted values has an invalid format"),
    "42501": (403, "The backend is not allowed to perform this operation"),
    "PGRST116": (404, "Record not found"),
    # Synthetic codes raised by ``SupabaseClient`` itself.
    "EMAIL_TAKEN": (409, "An account with this email already exists"),
}


def to_http_error(exc: SupabaseError) -> HTTPException:
    """Map an upstream failure to an ``HTTPException`` with a safe message."""
    logger.warning(
        "supabase failure upstream_status=%s code=%s constraint=%s detail=%s",
        exc.upstream_status,
        exc.code,
        exc.constraint,
        exc.detail,
    )

    constraint = (exc.constraint or "").lower()
    if constraint in CONSTRAINT_RULES:
        status_code, detail = CONSTRAINT_RULES[constraint]
        return HTTPException(status_code=status_code, detail=detail)

    code = (exc.code or "").upper()
    if code in SQLSTATE_RULES:
        status_code, detail = SQLSTATE_RULES[code]
        return HTTPException(status_code=status_code, detail=detail)

    upstream = exc.upstream_status or 0
    if upstream == 404:
        return HTTPException(status_code=404, detail="Record not found")
    if upstream == 409:
        return HTTPException(status_code=409, detail="The record already exists")
    if upstream == 422:
        return HTTPException(status_code=422, detail="The submitted data is not valid")
    if upstream == 429:
        return HTTPException(
            status_code=503, detail="The data service is rate limited, try again shortly"
        )

    # 401/403 without a SQLSTATE almost always means a bad service_role key or
    # a revoked grant: a server-side configuration problem, not a client error.
    if upstream in (401, 403):
        return HTTPException(
            status_code=502,
            detail="The backend could not authenticate with the data service",
        )

    # ``exc.status_code`` is already the fallback chosen by the client layer
    # (500 for missing configuration, 502 for transport/5xx failures).
    fallback_status = exc.status_code if 500 <= exc.status_code <= 599 else 502
    return HTTPException(
        status_code=fallback_status,
        detail="The data service is currently unavailable",
    )


__all__ = ["CONSTRAINT_RULES", "SQLSTATE_RULES", "to_http_error"]
