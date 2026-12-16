"""Smoke tests - no network, no real Supabase.

Covers:
* ``GET /health`` -> 200
* protected endpoints without a Bearer token -> 401
* ``POST /api/login`` with missing fields -> 422 (unified {"detail": str})
* login happy path / non-admin 403 / bad credentials 401 using a fake client

Run from the ``server`` directory::

    python -m pytest -q
"""

from __future__ import annotations

from datetime import date, datetime, timezone

import pytest
from fastapi.testclient import TestClient

from app.config import get_settings
from app.deps import get_db
from app.main import app
from app.security import create_access_token
from app.supabase_client import AuthError

ADMIN_ID = "11111111-1111-4111-8111-111111111111"
USER_ID = "22222222-2222-4222-8222-222222222222"
ADMIN_EMAIL = "admin@smartstock.test"

PROTECTED_GET = ["/api/me", "/api/dashboard", "/api/products", "/api/users", "/api/facilities"]


class FakeSupabase:
    """Drop-in replacement for ``app.supabase_client.SupabaseClient``."""

    def __init__(self, role: str = "admin") -> None:
        self.role = role
        self.calls: list[tuple[str, str]] = []
        # idempotency bookkeeping for POST /api/products with ``client_ref``
        self.inserts: list[dict] = []
        self.updates: list[dict] = []
        self.by_client_ref: dict[tuple[str, str], dict] = {}

    # -- auth -----------------------------------------------------------
    async def sign_in_with_password(self, email: str, password: str) -> dict:
        self.calls.append(("auth", email))
        if password != "correct-horse":
            raise AuthError(401, "Invalid email or password")
        return {"access_token": "supabase-access-token", "user": {"id": ADMIN_ID, "email": email}}

    # -- data -----------------------------------------------------------
    async def get_profile(self, user_id: str) -> dict | None:
        self.calls.append(("profiles", user_id))
        return {
            "id": user_id,
            "display_name": "Admin User",
            "role": self.role,
            "created_at": datetime(2026, 1, 1, tzinfo=timezone.utc).isoformat(),
        }

    async def select(self, table: str, params=None) -> list[dict]:
        self.calls.append((table, "select"))
        pairs = _pairs(params)
        if table == "products":
            ref = _value(pairs.get("client_ref"))
            if ref is not None:
                # emulate the (user_id, client_ref) unique index lookup
                key = (_value(pairs.get("user_id")), ref)
                stored = self.by_client_ref.get(key)
                return [dict(stored)] if stored else []
            return [
                {
                    "id": 1,
                    "user_id": USER_ID,
                    "name": "Milk",
                    "category": "Dairy",
                    "sku": "SKU-1",
                    "quantity": 3,
                    "min_stock": 5,
                    "expiry_date": date(2026, 12, 20).isoformat(),
                    "image_url": "",
                    "notes": "",
                    "client_ref": None,
                    "created_at": datetime(2026, 12, 1, tzinfo=timezone.utc).isoformat(),
                    "updated_at": None,
                }
            ]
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
        if table == "profiles":
            return [
                {
                    "id": USER_ID,
                    "display_name": "Plain User",
                    "role": "user",
                    "created_at": datetime(2026, 1, 2, tzinfo=timezone.utc).isoformat(),
                }
            ]
        return []

    async def count(self, table: str, params=None) -> int:
        self.calls.append((table, "count"))
        return {"products": 12, "profiles": 4, "facilities": 2}.get(table, 0)

    async def insert(self, table: str, rows):
        self.calls.append((table, "insert"))
        payload = rows if isinstance(rows, dict) else rows[0]
        self.inserts.append(dict(payload))
        record = {
            **payload,
            "id": 99 + len(self.inserts) - 1,
            "created_at": datetime(2026, 12, 15, tzinfo=timezone.utc).isoformat(),
            "updated_at": None,
        }
        if table == "products" and payload.get("client_ref"):
            self.by_client_ref[(payload.get("user_id"), payload["client_ref"])] = dict(record)
        return [record]

    async def update(self, table: str, params, payload: dict):
        self.calls.append((table, "update"))
        self.updates.append(dict(payload))
        base = {"id": USER_ID, "display_name": "Admin User", "role": "admin"}
        if table == "products":
            base = {
                "id": 1,
                "user_id": USER_ID,
                "name": "Milk",
                "category": "Dairy",
                "sku": "SKU-1",
                "quantity": 3,
                "min_stock": 5,
                "expiry_date": date(2026, 12, 20).isoformat(),
                "image_url": "",
                "notes": "",
                "created_at": None,
                "updated_at": None,
            }
        base.update(payload)
        return [base]

    async def delete(self, table: str, params) -> list[dict]:
        self.calls.append((table, "delete"))
        return [{"id": 1}]


@pytest.fixture()
def client():
    fake = FakeSupabase()
    app.dependency_overrides[get_db] = lambda: fake
    try:
        with TestClient(app) as test_client:
            test_client.fake = fake  # type: ignore[attr-defined]
            yield test_client
    finally:
        app.dependency_overrides.clear()


def admin_headers() -> dict[str, str]:
    token = create_access_token(ADMIN_ID, "admin", email=ADMIN_EMAIL, settings=get_settings())
    return {"Authorization": f"Bearer {token}"}


def _pairs(params) -> dict[str, str]:
    """Normalise the PostgREST query params used by the fake client."""
    if not params:
        return {}
    if isinstance(params, dict):
        return {str(key): str(value) for key, value in params.items()}
    return {str(key): str(value) for key, value in params}


def _value(raw: str | None) -> str | None:
    """``eq.<value>`` -> ``<value>`` (``None`` when the filter is absent)."""
    if not raw:
        return None
    return raw[len("eq.") :] if raw.startswith("eq.") else raw


# ---------------------------------------------------------------------------
# POST /api/products idempotency (``client_ref``)
# ---------------------------------------------------------------------------
DRAFT_BODY = {
    "name": "Idempotent Yoghurt",
    "category": "Dairy",
    "sku": "SKU-IDEM",
    "quantity": 4,
    "min_stock": 2,
    "expiry_date": "2027-02-01",
    "client_ref": "3d7c1f1e-0000-4000-8000-0000000draft",
}


def test_create_product_with_client_ref_inserts_once(client):
    """A first call with ``client_ref`` performs exactly one insert."""
    response = client.post("/api/products", headers=admin_headers(), json=DRAFT_BODY)
    assert response.status_code == 201
    body = response.json()
    assert body["name"] == DRAFT_BODY["name"]
    assert body["user_id"] == ADMIN_ID
    # the idempotency key is persisted so a later replay can find the row
    assert len(client.fake.inserts) == 1
    assert client.fake.inserts[0]["client_ref"] == DRAFT_BODY["client_ref"]


def test_create_product_replay_with_same_client_ref_is_not_inserted(client):
    """Replaying the same ``(user_id, client_ref)`` returns the stored row."""
    first = client.post("/api/products", headers=admin_headers(), json=DRAFT_BODY)
    assert first.status_code == 201
    assert len(client.fake.inserts) == 1

    replay = client.post("/api/products", headers=admin_headers(), json=DRAFT_BODY)
    assert replay.status_code == 200  # 200 = already existed, not 201
    assert len(client.fake.inserts) == 1  # no duplicate insert
    assert replay.json()["id"] == first.json()["id"]
    assert replay.json()["name"] == DRAFT_BODY["name"]

    # a different key still creates a new row
    other = client.post(
        "/api/products",
        headers=admin_headers(),
        json={**DRAFT_BODY, "client_ref": "3d7c1f1e-0000-4000-8000-0000000other"},
    )
    assert other.status_code == 201
    assert len(client.fake.inserts) == 2


def test_patch_product_ignores_client_ref(client):
    """``client_ref`` is create-only and never written by PATCH."""
    response = client.patch(
        "/api/products/1",
        headers=admin_headers(),
        json={"quantity": 9, "client_ref": "should-not-be-written"},
    )
    assert response.status_code == 200
    assert client.fake.updates, "expected exactly one update call"
    written = client.fake.updates[-1]
    assert "client_ref" not in written
    assert written["quantity"] == 9


# ---------------------------------------------------------------------------
# health
# ---------------------------------------------------------------------------
def test_health_ok(client):
    response = client.get("/health")
    assert response.status_code == 200
    body = response.json()
    assert body["status"] == "ok"
    assert body["service"] == "SmartStock Admin API"


def test_openapi_docs_available(client):
    assert client.get("/openapi.json").status_code == 200
    assert client.get("/docs").status_code == 200
    schema = client.get("/openapi.json").json()
    assert schema["info"]["title"] == "SmartStock Admin API"
    for path in ("/api/login", "/api/dashboard", "/api/products", "/api/users", "/api/facilities"):
        assert path in schema["paths"]


# ---------------------------------------------------------------------------
# 401 without token
# ---------------------------------------------------------------------------
@pytest.mark.parametrize("path", PROTECTED_GET)
def test_protected_endpoints_require_token(client, path):
    response = client.get(path)
    assert response.status_code == 401
    assert isinstance(response.json()["detail"], str)
    assert response.headers.get("www-authenticate", "").lower().startswith("bearer")


def test_protected_post_requires_token(client):
    response = client.post(
        "/api/products",
        json={"name": "Milk", "quantity": 1, "min_stock": 0, "expiry_date": "2026-12-31"},
    )
    assert response.status_code == 401


def test_invalid_token_rejected(client):
    response = client.get("/api/me", headers={"Authorization": "Bearer not-a-real-token"})
    assert response.status_code == 401
    assert isinstance(response.json()["detail"], str)


def test_refresh_and_logout_require_token(client):
    assert client.post("/api/refresh").status_code == 401
    assert client.post("/api/logout").status_code == 401


# ---------------------------------------------------------------------------
# login validation / auth
# ---------------------------------------------------------------------------
def test_login_missing_fields_returns_422(client):
    response = client.post("/api/login", json={})
    assert response.status_code == 422
    body = response.json()
    assert isinstance(body["detail"], str) and body["detail"]

    response = client.post("/api/login", json={"email": "admin@smartstock.test"})
    assert response.status_code == 422
    assert isinstance(response.json()["detail"], str)


def test_login_bad_credentials_returns_401(client):
    response = client.post(
        "/api/login", json={"email": ADMIN_EMAIL, "password": "wrong-password"}
    )
    assert response.status_code == 401
    assert response.json()["detail"] == "Invalid email or password"


def test_login_non_admin_returns_403():
    app.dependency_overrides[get_db] = lambda: FakeSupabase(role="user")
    try:
        with TestClient(app) as test_client:
            response = test_client.post(
                "/api/login", json={"email": ADMIN_EMAIL, "password": "correct-horse"}
            )
        assert response.status_code == 403
        assert response.json()["detail"] == "Admin privileges required"
    finally:
        app.dependency_overrides.clear()


def test_login_success_and_me(client):
    response = client.post(
        "/api/login", json={"email": ADMIN_EMAIL, "password": "correct-horse"}
    )
    assert response.status_code == 200
    body = response.json()
    assert body["token_type"] == "bearer"
    assert body["role"] == "admin"
    assert body["expires_in"] == get_settings().jwt_expire_minutes * 60
    assert body["user"]["id"] == ADMIN_ID
    token = body["access_token"]

    me = client.get("/api/me", headers={"Authorization": f"Bearer {token}"})
    assert me.status_code == 200
    assert me.json()["role"] == "admin"
    assert me.json()["id"] == ADMIN_ID


def test_refresh_returns_new_token(client):
    response = client.post("/api/refresh", headers=admin_headers())
    assert response.status_code == 200
    assert response.json()["access_token"]


# ---------------------------------------------------------------------------
# data endpoints (happy path with an admin token)
# ---------------------------------------------------------------------------
def test_dashboard_shape(client):
    response = client.get("/api/dashboard", headers=admin_headers())
    assert response.status_code == 200
    body = response.json()
    assert set(body) >= {"total_products", "expiring_soon", "expired", "total_users"}
    assert body["total_products"] == 12
    assert body["total_users"] == 4


def test_products_endpoints(client):
    listing = client.get("/api/products", headers=admin_headers())
    assert listing.status_code == 200
    assert listing.json()["total"] == 12
    assert listing.json()["items"][0]["name"] == "Milk"

    created = client.post(
        "/api/products",
        headers=admin_headers(),
        json={
            "name": "Yoghurt",
            "category": "Dairy",
            "sku": "SKU-2",
            "quantity": 2,
            "min_stock": 1,
            "expiry_date": "2027-01-05",
        },
    )
    assert created.status_code == 201
    assert created.json()["user_id"] == ADMIN_ID  # defaults to the caller

    patched = client.patch(
        "/api/products/1", headers=admin_headers(), json={"quantity": 8}
    )
    assert patched.status_code == 200
    assert patched.json()["quantity"] == 8

    deleted = client.delete("/api/products/1", headers=admin_headers())
    assert deleted.status_code == 200
    assert isinstance(deleted.json()["detail"], str)


def test_create_product_validation_error_is_string_detail(client):
    response = client.post(
        "/api/products",
        headers=admin_headers(),
        json={"name": "", "quantity": -1, "expiry_date": "2027-01-05"},
    )
    assert response.status_code == 422
    assert isinstance(response.json()["detail"], str)


def test_users_endpoints(client):
    listing = client.get("/api/users", headers=admin_headers())
    assert listing.status_code == 200
    assert listing.json()["total"] == 4

    patched = client.patch(
        f"/api/users/{USER_ID}", headers=admin_headers(), json={"role": "admin"}
    )
    assert patched.status_code == 200
    assert patched.json()["role"] == "admin"


def test_cannot_revoke_own_admin_role(client):
    response = client.patch(
        f"/api/users/{ADMIN_ID}", headers=admin_headers(), json={"role": "user"}
    )
    assert response.status_code == 400
    assert isinstance(response.json()["detail"], str)


def test_facilities_endpoint(client):
    response = client.get("/api/facilities", headers=admin_headers())
    assert response.status_code == 200
    body = response.json()
    assert body["total"] == 2
    assert body["items"][0]["name"] == "Central Depot"
