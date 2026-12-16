---
AIGC:
    Label: "1"
    ContentProducer: 001191440300708461136T1XGW3
    ProduceID: 9f3d7249bacac4923999ceda47b8083c_9c8c783cf8b311f191f5525400f8a581
    ReservedCode1: Rn9BkFuTJY5epaQpUtcoypFt4fIDyhH99hphUztshsB4cyzk0Gv//uy/kvivhM5tPIiOGW8o66aKyM/SFjRLIdF7uI7WvxefW2RTNueTWW9Xri9kyOd3P7AVT2MmInrhRQT80VtTW9RpOPZkCHJ/uzBKFTGJK3JUEygVuOsybzQ0M/QPAJ364ZbAvoU=
    ContentPropagator: 001191440300708461136T1XGW3
    PropagateID: 9f3d7249bacac4923999ceda47b8083c_9c8c783cf8b311f191f5525400f8a581
    ReservedCode2: Rn9BkFuTJY5epaQpUtcoypFt4fIDyhH99hphUztshsB4cyzk0Gv//uy/kvivhM5tPIiOGW8o66aKyM/SFjRLIdF7uI7WvxefW2RTNueTWW9Xri9kyOd3P7AVT2MmInrhRQT80VtTW9RpOPZkCHJ/uzBKFTGJK3JUEygVuOsybzQ0M/QPAJ364ZbAvoU=
---

# SmartStock Admin API

FastAPI backend for the SmartStock web admin console.

- **Python**: 3.11+
- **Stack**: FastAPI, uvicorn, httpx, python-jose[cryptography], pydantic-settings, pytest

## Security model

| Concern | Where it happens |
| --- | --- |
| Password verification | Supabase Auth REST: `POST {SUPABASE_URL}/auth/v1/token?grant_type=password`. This service never stores or hashes passwords. |
| Admin authorisation | Login requires `profiles.role = admin`. **Every protected request re-reads the profile** (`role`, `active`, `token_version`), so a demoted, suspended or deleted account loses access immediately instead of keeping its privileges until the JWT expires. |
| Session token | This service signs its own **HS256** JWT (`sub` = user uuid, `role` = `admin`, `tv` = profile `token_version`, `iat`/`exp`). Protected endpoints require `Authorization: Bearer <token>`; invalid/expired/unknown account → **401**; not an admin or `active = false` → **403**. |
| Revocation | `POST /api/logout` and suspending an account (`PATCH /api/users/{id}` with `active=false`) increment `profiles.token_version`, which invalidates every token already issued to that account. |
| Data access | All reads/writes go through Supabase **PostgREST** (`/rest/v1/...`) with the **service_role** key. |
| `SUPABASE_SERVICE_ROLE_KEY` | Server-side only. It bypasses RLS, so it is read from the environment, never returned in responses, and must never be shipped to the Flutter app or the browser bundle. |
| CORS | `ALLOWED_ORIGINS` (comma separated). All methods and headers are allowed; `*` disables credentialed requests automatically. |
| Errors | Every error response uses the envelope `{"detail": "<string>"}`. Upstream PostgREST/GoTrue failures are mapped: unique/foreign-key conflicts → **409**, check-constraint/validation violations → **422**, permission denied → **403**, duplicate e-mail on user creation → **409**, anything else → **502**. Raw Postgres messages (table and constraint names) are logged, never returned to the client. |

## Setup

```bash
cd server
python -m venv .venv
# Windows: .venv\Scripts\Activate.ps1   |   macOS/Linux: source .venv/bin/activate
pip install -r requirements.txt
copy .env.example .env      # Windows (cp on macOS/Linux) — then fill in real values
```

### Environment variables

| Variable | Required | Description |
| --- | --- | --- |
| `SUPABASE_URL` | yes | Project URL, e.g. `https://abcdefghijklmn.supabase.co` |
| `SUPABASE_SERVICE_ROLE_KEY` | yes | Service role key. **Server-side only**, bypasses RLS. |
| `JWT_SECRET` | yes | Secret for this service's HS256 tokens. Generate with `python -c "import secrets; print(secrets.token_urlsafe(48))"`. |
| `JWT_EXPIRE_MINUTES` | no (default `60`) | Access token lifetime in minutes. |
| `ALLOWED_ORIGINS` | no (default `*`) | Comma separated CORS allow-list, e.g. `http://localhost:5173,https://admin.example.com`. |

## Run

```bash
cd server
uvicorn app.main:app --reload --port 8000
```

- Swagger UI: <http://127.0.0.1:8000/docs>
- OpenAPI JSON: <http://127.0.0.1:8000/openapi.json>
- Health probe: <http://127.0.0.1:8000/health>

## Tests

```bash
cd server
python -m pytest -q
```

The smoke tests never touch the network: `get_db` is overridden with a fake
Supabase client, so no real project, credentials or database is required.

## API

| Method | Path | Auth | Purpose |
| --- | --- | --- | --- |
| GET | `/health` | – | Liveness probe (`status` / `service` / `version`) |
| GET | `/health/deep` | – | Real Supabase round-trip probe (`supabase`, `profiles`, `detail`); degrades to `status=degraded` instead of failing |
| POST | `/api/login` | – | Email + password → Supabase Auth, role + `active` check, then admin JWT |
| POST | `/api/refresh` | Bearer | Re-reads the profile and issues a fresh token |
| POST | `/api/logout` | Bearer | Bumps `token_version`, revoking every token issued to the account |
| GET | `/api/me` | Bearer | Current admin profile (`email`, `active`, `last_login_at` included) |
| GET | `/api/dashboard` | Bearer | `total_products`, `expiring_soon`, `expired`, `total_users` |
| GET | `/api/products` | Bearer | List, with `limit` / `offset` / `search` / `category` / `user_id` |
| POST | `/api/products` | Bearer | Create (`user_id` defaults to the caller); optional `client_ref` makes the call idempotent |
| GET | `/api/products/{id}` | Bearer | Detail |
| PATCH | `/api/products/{id}` | Bearer | Partial update (`client_ref` is ignored) |
| DELETE | `/api/products/{id}` | Bearer | Delete |
| GET | `/api/users` | Bearer | List `profiles` (`id`, `email`, `display_name`, `role`, `active`, `created_at`) with `limit` / `offset` / `search` / `role` |
| POST | `/api/users` | Bearer | Create a Supabase Auth account + profile (`email`, `password`, `display_name`, `role`) |
| PATCH | `/api/users/{id}` | Bearer | Update `role`, `display_name` and/or `active` (`full_name` accepted as alias); `active=false` revokes that account's tokens; refuses to disable/demote the caller |
| GET | `/api/facilities` | Bearer | List facilities |
| POST | `/api/facilities` | Bearer | Create (`name`, `address`, `latitude`, `longitude`) |
| PATCH | `/api/facilities/{id}` | Bearer | Partial update (at least one field required) |
| DELETE | `/api/facilities/{id}` | Bearer | Delete |

`expiring_soon` counts products with `expiry_date` between today and today + 7
days (inclusive); `expired` counts `expiry_date < today`.

Field names follow `supabase/schema.sql`: products use `user_id`, `min_stock`,
`expiry_date`, `image_url`; profiles use `display_name` + `role` (the API also
echoes `full_name` as an alias so both spellings work).

### Idempotent creates (`client_ref`)

`POST /api/products` accepts an optional `client_ref` (`str | None`, max 120
chars) — a client generated draft id. When it is present the endpoint first
looks up `products` filtered by `user_id = <owner>` **and**
`client_ref = <value>` (PostgREST `select` with `limit=1`):

| Situation | What happens | Status |
| --- | --- | --- |
| No row for `(user_id, client_ref)` | One `INSERT` is performed, `client_ref` is stored with the row | **201** |
| Row already exists | The stored row is returned as-is, **nothing is inserted** | **200** |

The pair is guaranteed unique by the partial index
`(user_id, client_ref) where client_ref is not null` from
`supabase/migrations`, so a retried request (offline queue replay, network
timeout, double submit) can never create a duplicate.

- `client_ref` is **create-only**: `PATCH /api/products/{id}` accepts the field
  (so a replayed create payload still validates) but drops it before writing,
  so the stored idempotency key is never overwritten.
- Omitting `client_ref` keeps the old behaviour: every `POST` inserts.
- `ProductCreate` / `ProductUpdate` keep `extra="forbid"`, so no other unknown
  field is silently accepted.

## curl examples

```bash
# health
curl http://127.0.0.1:8000/health

# login (admin account)
curl -X POST http://127.0.0.1:8000/api/login \
  -H "Content-Type: application/json" \
  -d '{"email":"admin@example.com","password":"secret"}'
# -> {"access_token":"...","token_type":"bearer","expires_in":3600,"role":"admin","user":{...}}

# store the token (bash / PowerShell respectively)
TOKEN=$(curl -s -X POST http://127.0.0.1:8000/api/login \
  -H "Content-Type: application/json" \
  -d '{"email":"admin@example.com","password":"secret"}' | python -c "import sys,json;print(json.load(sys.stdin)['access_token'])")

# current admin
curl http://127.0.0.1:8000/api/me -H "Authorization: Bearer $TOKEN"

# dashboard
curl http://127.0.0.1:8000/api/dashboard -H "Authorization: Bearer $TOKEN"

# products: list / create / patch / delete
curl "http://127.0.0.1:8000/api/products?limit=20&offset=0&search=milk" -H "Authorization: Bearer $TOKEN"

curl -X POST http://127.0.0.1:8000/api/products \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"name":"Milk","category":"Dairy","sku":"SKU-1","quantity":10,"min_stock":3,"expiry_date":"2027-01-05","image_url":"","notes":"","user_id":null}'

curl -X PATCH http://127.0.0.1:8000/api/products/1 \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"quantity":6}'

curl -X DELETE http://127.0.0.1:8000/api/products/1 -H "Authorization: Bearer $TOKEN"

# idempotent create: run twice, the second call answers 200 with the same row
curl -X POST http://127.0.0.1:8000/api/products \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"name":"Milk","category":"Dairy","sku":"SKU-1","quantity":10,"min_stock":3,"expiry_date":"2027-01-05","client_ref":"draft-0001"}'

# users / facilities
curl http://127.0.0.1:8000/api/users -H "Authorization: Bearer $TOKEN"

curl -X PATCH http://127.0.0.1:8000/api/users/<user-uuid> \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"role":"admin"}'

curl http://127.0.0.1:8000/api/facilities -H "Authorization: Bearer $TOKEN"
```

## Database migrations

Applied in order from `supabase/migrations/`, all idempotent:

| File | What it adds |
| --- | --- |
| `20261216000002_profiles_hardening.sql` | `profiles.email`, `active`, `token_version`, `handle_new_user()` keep-in-sync trigger, admin update policy, service_role grants |
| `20261216000003_products_updated_at.sql` | `set_updated_at()` + `products_set_updated_at` BEFORE UPDATE trigger, so editing a product refreshes `updated_at` |

`POST /api/login`, `PATCH /api/users/{id}` and every protected endpoint read
those three `profiles` columns, so the backend **requires** the first migration
before it can serve requests. `supabase/schema.sql` already contains the same
definitions for a fresh install.

## Seeding the first administrator

`POST /api/users` itself needs an admin token, so the very first account is
created with the service_role key instead:

```bash
cd server
python seed_admin.py     # prints the generated password once, writes nothing to disk
```

## Notes / caveats

- Tokens are stateless but carry `tv` (the profile's `token_version`). Logout and
  account suspension bump it, so revocation is immediate for that account; there
  is no per-token deny-list.
- `PATCH /api/users/{id}` refuses to demote or suspend the caller (`400`) to
  avoid an accidental admin lock-out; it does not guard against demoting the
  last admin of the system.
- The dashboard counters use PostgREST `count=exact`, so they reflect totals
  regardless of pagination.
*（内容由AI生成，仅供参考）*
