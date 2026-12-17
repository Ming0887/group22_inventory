"""Regression tests for the hardening pass (2026-12-16).

These use a configurable fake Supabase client so the checks that a pure mock
cannot cover can still run without network access:

* the JWT is only the *first* gate - the profile is re-read on every request
  (deleted / demoted / suspended admins lose access immediately)
* the ``tv`` claim is compared with ``profiles.token_version``
* upstream Postgres errors are translated instead of leaking constraint names
* request validation rejects what the database would reject anyway

Run from the ``server`` directory::

    python -m pytest -q
"""

from __future__ import annotations

from datetime import date, datetime, timezone

import pytest
from fastapi import HTTPException
from fastapi.testclient import TestClient
from pydantic import ValidationError

from app.config import get_settings
from app.deps import get_db
from app.errors import to_http_error
from app.main import app
from app.schemas import UserCreate
from app.security import create_access_token
from app.supabase_client import SupabaseError

ADMIN_ID = "11111111-1111-4111-8111-111111111111"
OTHER_ID = "33333333-3333-4333-8333-333333333333"


class ProfileAwareSupabase:
    """Fake client whose profile lookup can be tuned per test."""

    def __init__(
        self,
        *,
        role: str = "admin",
        active: bool = True,
        token_version: int = 0,
        profile_exists: bool = True,
        products: list[dict] | None = None,
    ) -> None:
        self.role = role
        self.active = active
        self.token_version = token_version
        self.profile_exists = profile_exists
        self.created_users: list[dict] = []
        self.updates: list[tuple[str, dict]] = []
        self.deletes: list[str] = []
        # Stored product rows. Empty by default, so the pre-existing tests keep
        # seeing an empty `products` table.
        self.products: list[dict] = list(products or [])

    def _profile(self, user_id: str) -> dict:
        return {
            "id": user_id,
            "email": "admin@smartstock.test",
            "display_name": "Admin User",
            "role": self.role,
            "active": self.active,
            "token_version": self.token_version,
            "created_at": datetime(2026, 1, 1, tzinfo=timezone.utc).isoformat(),
        }

    async def get_profile(self, user_id: str):
        return self._profile(user_id) if self.profile_exists else None

    async def select(self, table: str, params=None):
        if table == "profiles":
            return [self._profile(OTHER_ID)]
        if table == "products":
            return _filter_products(self.products, params)
        if table == "facilities":
            return [
                {
                    "id": 1,
                    "name": "Central Depot",
                    "address": "1 Main St",
                    "latitude": 1.5,
                    "longitude": 103.5,
                    "created_at": datetime(2026, 12, 1, tzinfo=timezone.utc).isoformat(),
                }
            ]
        return []

    async def count(self, table: str, params=None) -> int:
        return {"products": 0, "profiles": 1, "facilities": 1}.get(table, 0)

    async def insert(self, table: str, rows):
        payload = rows if isinstance(rows, dict) else rows[0]
        record = {
            **payload,
            "id": 77,
            "created_at": datetime(2026, 12, 16, tzinfo=timezone.utc).isoformat(),
            "updated_at": datetime(2026, 12, 16, tzinfo=timezone.utc).isoformat(),
        }
        return [record]

    async def update(self, table: str, params, payload: dict):
        self.updates.append((table, dict(payload)))
        base = self._profile(OTHER_ID) if table == "profiles" else {
            "id": 1,
            "name": "Central Depot",
            "address": "1 Main St",
            "latitude": 1.5,
            "longitude": 103.5,
            "created_at": None,
            "updated_at": None,
        }
        base.update(payload)
        return [base]

    async def delete(self, table: str, params):
        self.deletes.append(table)
        return [{"id": 1}]

    async def bump_token_version(self, user_id: str, current: int = 0) -> int:
        self.updates.append(("profiles", {"token_version": current + 1}))
        return current + 1

    async def create_auth_user(self, email: str, password: str, display_name: str = ""):
        self.created_users.append({"email": email, "display_name": display_name})
        return {"id": OTHER_ID, "email": email}

    async def promote_to_admin(self, user_id: str):
        return self._profile(user_id)


def _filter_products(rows: list[dict], params) -> list[dict]:
    """Apply the PostgREST filters the products router actually sends."""
    result = list(rows)
    for key, value in params or []:
        if key in {"select", "limit", "offset", "order"} or not isinstance(value, str):
            continue
        if value.startswith("eq."):
            wanted = value[3:]
            result = [row for row in result if str(row.get(key)) == wanted]
        elif value.startswith("ilike."):
            needle = value[6:].strip("*").lower()
            result = [
                row for row in result if needle in str(row.get(key) or "").lower()
            ]
    return result


class NameIndexSupabase(ProfileAwareSupabase):
    """Pre-check sees nothing, but the write collides on the unique index.

    This is the two-requests-at-once case: both pass the application check and
    the database has the final word.
    """

    async def select(self, table: str, params=None):
        if table == "products":
            return []
        return await super().select(table, params)

    async def insert(self, table: str, rows):
        if table == "products":
            raise SupabaseError(
                409,
                'duplicate key value violates unique constraint "products_user_name_unique_idx"',
                upstream_status=409,
                code="23505",
                constraint="products_user_name_unique_idx",
            )
        return await super().insert(table, rows)


def _client(fake: ProfileAwareSupabase) -> TestClient:
    app.dependency_overrides[get_db] = lambda: fake
    return TestClient(app)


@pytest.fixture()
def fake() -> ProfileAwareSupabase:
    instance = ProfileAwareSupabase()
    yield instance
    app.dependency_overrides.clear()


def _headers(role: str = "admin", token_version: int = 0, sub: str = ADMIN_ID) -> dict[str, str]:
    token = create_access_token(
        sub,
        role,
        email="admin@smartstock.test",
        settings=get_settings(),
        token_version=token_version,
    )
    return {"Authorization": f"Bearer {token}"}


# ---------------------------------------------------------------------------
# JWT is not trusted on its own
# ---------------------------------------------------------------------------
def test_token_without_profile_is_rejected(fake: ProfileAwareSupabase) -> None:
    fake.profile_exists = False
    with _client(fake) as client:
        response = client.get("/api/products", headers=_headers())
    assert response.status_code == 401
    assert "no longer exists" in response.json()["detail"].lower()


def test_deleted_admin_loses_access_immediately(fake: ProfileAwareSupabase) -> None:
    fake.role = "user"
    with _client(fake) as client:
        response = client.get("/api/products", headers=_headers())
    assert response.status_code == 403


def test_suspended_admin_is_forbidden(fake: ProfileAwareSupabase) -> None:
    fake.active = False
    with _client(fake) as client:
        response = client.get("/api/dashboard", headers=_headers())
    assert response.status_code == 403
    assert "disabled" in response.json()["detail"].lower()


def test_stale_token_version_is_rejected(fake: ProfileAwareSupabase) -> None:
    fake.token_version = 3
    with _client(fake) as client:
        response = client.get("/api/products", headers=_headers(token_version=2))
    assert response.status_code == 401
    assert "sign in again" in response.json()["detail"].lower()


def test_current_token_version_is_accepted(fake: ProfileAwareSupabase) -> None:
    fake.token_version = 3
    with _client(fake) as client:
        response = client.get("/api/products", headers=_headers(token_version=3))
    assert response.status_code == 200


def test_logout_bumps_token_version(fake: ProfileAwareSupabase) -> None:
    with _client(fake) as client:
        response = client.post("/api/logout", headers=_headers())
    assert response.status_code == 200
    assert ("profiles", {"token_version": 1}) in fake.updates


# ---------------------------------------------------------------------------
# Request validation now mirrors the database constraints
# ---------------------------------------------------------------------------
@pytest.mark.parametrize(
    "body",
    [
        {"name": "Milk", "category": "audit", "expiry_date": "2026-12-20"},
        {"name": "a", "category": "Dairy", "expiry_date": "2026-12-20"},
        {"name": "Milk", "category": "Dairy", "expiry_date": "2026-12-20", "notes": "x" * 351},
        {"name": "Milk", "category": "Dairy", "expiry_date": "2026-12-20", "quantity": -1},
        {
            "name": "Milk",
            "category": "Dairy",
            "expiry_date": "2026-12-20",
            "user_id": "not-a-uuid",
        },
    ],
)
def test_product_payload_matches_db_constraints(fake: ProfileAwareSupabase, body: dict) -> None:
    with _client(fake) as client:
        response = client.post("/api/products", headers=_headers(), json=body)
    assert response.status_code == 422, response.text


def test_product_name_is_trimmed(fake: ProfileAwareSupabase) -> None:
    with _client(fake) as client:
        response = client.post(
            "/api/products",
            headers=_headers(),
            json={"name": "  Milk  ", "category": "Dairy", "expiry_date": "2026-12-20"},
        )
    assert response.status_code == 201, response.text
    assert response.json()["name"] == "Milk"


# ---------------------------------------------------------------------------
# One row per product name
# ---------------------------------------------------------------------------
def _stored_product(product_id: int, name: str, user_id: str = ADMIN_ID) -> dict:
    return {"id": product_id, "user_id": user_id, "name": name, "quantity": 1}


@pytest.mark.parametrize("attempt", ["Cheese", "cheese", "  CHEESE  "])
def test_duplicate_product_name_is_rejected(attempt: str) -> None:
    fake = ProfileAwareSupabase(products=[_stored_product(1, "Cheese")])
    with _client(fake) as client:
        response = client.post(
            "/api/products",
            headers=_headers(),
            json={"name": attempt, "category": "Dairy", "expiry_date": "2026-12-20"},
        )
    assert response.status_code == 409, response.text
    assert "already exists" in response.json()["detail"]
    assert "products_user_name_unique_idx" not in response.text


def test_same_name_on_another_user_is_allowed() -> None:
    fake = ProfileAwareSupabase(products=[_stored_product(1, "Cheese", OTHER_ID)])
    with _client(fake) as client:
        response = client.post(
            "/api/products",
            headers=_headers(),
            json={"name": "Cheese", "category": "Dairy", "expiry_date": "2026-12-20"},
        )
    assert response.status_code == 201, response.text


def test_unique_index_blocks_a_racing_create() -> None:
    fake = NameIndexSupabase()
    with _client(fake) as client:
        response = client.post(
            "/api/products",
            headers=_headers(),
            json={"name": "Cheese", "category": "Dairy", "expiry_date": "2026-12-20"},
        )
    assert response.status_code == 409, response.text
    assert response.json()["detail"] == "A product with this name already exists"


def test_rename_onto_a_taken_name_is_rejected() -> None:
    fake = ProfileAwareSupabase(
        products=[_stored_product(1, "Cheese"), _stored_product(2, "Butter")]
    )
    with _client(fake) as client:
        response = client.patch(
            "/api/products/2",
            headers=_headers(),
            json={"name": "cheese"},
        )
    assert response.status_code == 409, response.text
    assert "already exists" in response.json()["detail"]


def test_rename_keeping_its_own_name_is_allowed() -> None:
    fake = ProfileAwareSupabase(
        products=[_stored_product(1, "Cheese"), _stored_product(2, "Butter")]
    )
    with _client(fake) as client:
        response = client.patch(
            "/api/products/2",
            headers=_headers(),
            json={"name": "Butter"},
        )
    assert response.status_code == 200, response.text


# ---------------------------------------------------------------------------
# Upstream errors are translated, never leaked
# ---------------------------------------------------------------------------
def test_check_constraint_maps_to_422() -> None:
    exc = SupabaseError(
        502,
        'new row for relation "products" violates check constraint "products_category_check"',
        upstream_status=400,
        code="23514",
        constraint="products_category_check",
    )
    mapped = to_http_error(exc)
    assert mapped.status_code == 422
    assert "category must be one of" in mapped.detail


def test_fk_violation_maps_to_409() -> None:
    exc = SupabaseError(
        502,
        'violates foreign key constraint "products_user_id_fkey"',
        upstream_status=409,
        code="23503",
        constraint="products_user_id_fkey",
    )
    mapped = to_http_error(exc)
    assert mapped.status_code == 409
    assert "constraint" not in mapped.detail.lower()


def test_bad_service_key_maps_to_502() -> None:
    exc = SupabaseError(502, "no pg_hba.conf entry", upstream_status=401)
    mapped = to_http_error(exc)
    assert isinstance(mapped, HTTPException)
    assert mapped.status_code == 502
    assert "pg_hba" not in mapped.detail


# ---------------------------------------------------------------------------
# Users: create + suspend
# ---------------------------------------------------------------------------
def test_create_user_returns_profile(fake: ProfileAwareSupabase) -> None:
    with _client(fake) as client:
        response = client.post(
            "/api/users",
            headers=_headers(),
            json={
                "email": "staff@smartstock.test",
                "password": "s3cret-pass",
                "display_name": "Staff One",
                "role": "user",
            },
        )
    assert response.status_code == 201, response.text
    assert response.json()["email"] == "staff@smartstock.test"
    assert fake.created_users[0]["email"] == "staff@smartstock.test"


def test_suspending_a_user_bumps_token_version(fake: ProfileAwareSupabase) -> None:
    with _client(fake) as client:
        response = client.patch(
            f"/api/users/{OTHER_ID}", headers=_headers(), json={"active": False}
        )
    assert response.status_code == 200, response.text
    assert ("profiles", {"token_version": 1}) in fake.updates


def test_cannot_suspend_self(fake: ProfileAwareSupabase) -> None:
    with _client(fake) as client:
        response = client.patch(
            f"/api/users/{ADMIN_ID}", headers=_headers(), json={"active": False}
        )
    assert response.status_code == 400


# ---------------------------------------------------------------------------
# Facilities CRUD + deep health
# ---------------------------------------------------------------------------
def test_facility_crud(fake: ProfileAwareSupabase) -> None:
    with _client(fake) as client:
        created = client.post(
            "/api/facilities",
            headers=_headers(),
            json={"name": "North Store", "address": "9 Road", "latitude": 2.0, "longitude": 101.0},
        )
        patched = client.patch(
            "/api/facilities/1", headers=_headers(), json={"address": "10 Road"}
        )
        deleted = client.delete("/api/facilities/1", headers=_headers())
    assert created.status_code == 201, created.text
    assert patched.status_code == 200, patched.text
    assert deleted.status_code == 200, deleted.text


def test_deep_health_reports_supabase(fake: ProfileAwareSupabase) -> None:
    with _client(fake) as client:
        response = client.get("/health/deep")
    body = response.json()
    assert response.status_code == 200
    assert body["supabase"] is True
    assert body["profiles"] == 1


def test_user_create_normalises_email_before_pattern() -> None:
    # Leading/trailing spaces and upper case must be normalised before the
    # e-mail pattern runs, otherwise a pasted address is rejected with a 422.
    payload = UserCreate(
        email="  New.Manager@Example.COM  ",
        password="Str0ngPass!23",
        display_name="  New Manager  ",
    )
    assert payload.email == "new.manager@example.com"
    assert payload.display() == "New Manager"
    assert payload.role == "user"


def test_user_create_rejects_short_password_and_bad_email() -> None:
    for bad in (
        {"email": "no-at-sign", "password": "Str0ngPass!23"},
        {"email": "ok@example.com", "password": "short"},
    ):
        try:
            UserCreate(**bad)
        except ValidationError:
            continue
        raise AssertionError(f"expected rejection for {bad}")
