"""Pydantic request/response schemas.

Field names mirror ``supabase/schema.sql`` exactly:

* ``public.products``  -> id, user_id, name, category, sku, quantity,
  min_stock, expiry_date, image_url, notes, created_at, updated_at
* ``public.profiles``  -> id, display_name, role, created_at
* ``public.facilities``-> id, name, address, latitude, longitude, created_at

Note on profiles: ``schema.sql`` stores the display name in ``display_name``.
``full_name`` is accepted as an alias on input and echoed on output for
compatibility with clients that use that spelling; ``display_name`` remains
the canonical/persisted column.
"""

from __future__ import annotations

from datetime import date, datetime
from typing import Any, Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

Role = Literal["user", "admin"]


# ---------------------------------------------------------------------------
# Auth
# ---------------------------------------------------------------------------
class LoginRequest(BaseModel):
    email: str = Field(min_length=3, max_length=254)
    password: str = Field(min_length=1, max_length=256)

    @field_validator("email")
    @classmethod
    def _normalise_email(cls, value: str) -> str:
        value = value.strip().lower()
        if "@" not in value or value.startswith("@") or value.endswith("@"):
            raise ValueError("a valid email address is required")
        return value


class AdminUser(BaseModel):
    id: str
    email: str | None = None
    display_name: str = ""
    full_name: str = ""
    role: Role = "admin"


class TokenResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    expires_in: int
    role: Role = "admin"
    user: AdminUser


class MeResponse(BaseModel):
    id: str
    email: str | None = None
    display_name: str = ""
    full_name: str = ""
    role: Role


class MessageResponse(BaseModel):
    detail: str


# ---------------------------------------------------------------------------
# Products
# ---------------------------------------------------------------------------
class ProductCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    name: str = Field(min_length=1, max_length=120)
    category: str = Field(default="", max_length=120)
    sku: str = Field(default="", max_length=120)
    quantity: int = Field(default=0, ge=0)
    min_stock: int = Field(default=0, ge=0)
    expiry_date: date
    image_url: str = Field(default="", max_length=2048)
    notes: str = Field(default="", max_length=2000)
    # Optional: assign the product to another user. Defaults to the caller.
    user_id: str | None = None
    # Optional client-side draft id used for idempotent creates: replaying the
    # same (user_id, client_ref) returns the row created by the first request
    # instead of inserting a duplicate. Never written on updates.
    client_ref: str | None = Field(default=None, max_length=120)


class ProductUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    name: str | None = Field(default=None, min_length=1, max_length=120)
    category: str | None = Field(default=None, max_length=120)
    sku: str | None = Field(default=None, max_length=120)
    quantity: int | None = Field(default=None, ge=0)
    min_stock: int | None = Field(default=None, ge=0)
    expiry_date: date | None = None
    image_url: str | None = Field(default=None, max_length=2048)
    notes: str | None = Field(default=None, max_length=2000)
    user_id: str | None = None
    # Accepted so replayed create payloads validate, but never written: the
    # product router drops this field before the PostgREST PATCH.
    client_ref: str | None = Field(default=None, max_length=120)

    @model_validator(mode="after")
    def _at_least_one_field(self) -> "ProductUpdate":
        if not self.model_dump(exclude_unset=True):
            raise ValueError("at least one field must be provided")
        return self


class Product(BaseModel):
    model_config = ConfigDict(extra="ignore")

    id: int
    user_id: str | None = None
    name: str
    category: str = ""
    sku: str = ""
    quantity: int = 0
    min_stock: int = 0
    expiry_date: date | None = None
    image_url: str = ""
    notes: str = ""
    created_at: datetime | None = None
    updated_at: datetime | None = None


class ProductList(BaseModel):
    items: list[Product]
    total: int
    limit: int
    offset: int


# ---------------------------------------------------------------------------
# Users (profiles)
# ---------------------------------------------------------------------------
class AdminUserRow(BaseModel):
    model_config = ConfigDict(extra="ignore")

    id: str
    display_name: str = ""
    full_name: str = ""
    role: Role = "user"
    created_at: datetime | None = None

    @model_validator(mode="after")
    def _mirror_name(self) -> "AdminUserRow":
        if not self.full_name:
            self.full_name = self.display_name
        if not self.display_name:
            self.display_name = self.full_name
        return self


class UserUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    role: Role | None = None
    display_name: str | None = Field(default=None, max_length=120)
    full_name: str | None = Field(default=None, max_length=120)

    @model_validator(mode="after")
    def _at_least_one_field(self) -> "UserUpdate":
        data = self.model_dump(exclude_unset=True)
        if not any(value is not None for value in data.values()):
            raise ValueError("at least one field must be provided")
        return self

    def to_payload(self, current: dict[str, Any] | None = None) -> dict[str, Any]:
        """Translate the patch body into ``profiles`` columns."""
        payload: dict[str, Any] = {}
        if self.role is not None:
            payload["role"] = self.role
        name = self.display_name if self.display_name is not None else self.full_name
        if name is not None:
            payload["display_name"] = name
        elif current is not None:
            # keep the existing value untouched
            payload.pop("display_name", None)
        return payload


class UserList(BaseModel):
    items: list[AdminUserRow]
    total: int
    limit: int
    offset: int


# ---------------------------------------------------------------------------
# Facilities
# ---------------------------------------------------------------------------
class Facility(BaseModel):
    model_config = ConfigDict(extra="ignore")

    id: int
    name: str
    address: str = ""
    latitude: float
    longitude: float
    created_at: datetime | None = None


class FacilityList(BaseModel):
    items: list[Facility]
    total: int


# ---------------------------------------------------------------------------
# Dashboard
# ---------------------------------------------------------------------------
class DashboardStats(BaseModel):
    total_products: int
    expiring_soon: int
    expired: int
    total_users: int
    generated_at: datetime


class HealthResponse(BaseModel):
    status: str = "ok"
    service: str = "SmartStock Admin API"
    version: str
