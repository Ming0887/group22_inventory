# SmartStock — Web Admin Frontend

Standalone HTML/CSS/JavaScript frontend for the SmartStock coursework. **Live mode is now the default**: the console talks to the FastAPI admin backend in `../server`. Demo mode is kept as an offline fallback that runs entirely in the browser with fictional records and no server. Demo mode is not a secure authentication system; never enter real credentials or private data there.

## Run on Windows
1. Start the backend: `cd ..\server` then `.\.venv\Scripts\python.exe -m uvicorn app.main:app --reload --port 8000` (see `server/README.md` for `.env` and Supabase settings).
2. Serve this folder over HTTP (VS Code Live Server, or `python -m http.server 5500` inside `smartstock_admin`) and open `index.html`. Keep all files together.
3. Sign in with a **real Supabase account whose `profiles.role` is `admin`**. Credentials are verified by the backend; the browser stores only the returned access token in `sessionStorage`.
4. Explore Overview, Inventory, Users, Stock alerts and Reports. Every list and mutation is served by the backend: `GET /api/products`, `GET /api/users`, `GET /api/dashboard`, `GET /api/facilities`, `POST /api/products`, `PATCH /api/products/{id}`, `DELETE /api/products/{id}`, `PATCH /api/users/{id}`. Sign out revokes the session on the server and clears the local token.

### Switching between live and demo
Edit `config.js` (this is the only switch):

```js
// live (default)
window.SMARTSTOCK_CONFIG = { mode: 'live', apiBase: 'http://127.0.0.1:8000' };
// demo fallback (no backend, mock-api.js + localStorage)
window.SMARTSTOCK_CONFIG = { mode: 'demo', apiBase: '/api' };
```

`apiBase` may be given with or without a trailing `/api`; `app.js` adds `/api` when it is missing. Demo mode keeps the original behaviour and demo credentials (`admin@smartstock.test` / `AdminDemo2026!`).

## File responsibilities
- index.html: semantic shell, login, navigation, modal form.
- style.css: shared color variables, cards, tables, responsive layout breakpoints (800px and 420px).
- app.js: state, live/demo request wrapper, live→demo field mapping, rendering, search, filters, charts, dialogs, CSV export.
- mock-api.js: demo-mode simulated request/response interface and fictional records; never used in live mode.
- config.js: live/demo mode and API base URL.
- test-demo.js: optional Node test for the demo mock logic (`node test-demo.js`).

## Backend contract (live mode)

| Method | Path | Request / response |
|---|---|---|
| POST | /api/login | `{email, password}` → `{access_token, token_type, expires_in, role, user}` |
| GET | /api/me | current admin profile |
| POST | /api/logout | JSON acknowledgement |
| GET | /api/products?limit=200 | `{items, total, limit, offset}` |
| POST | /api/products | product fields; `user_id` defaults to the caller; optional `client_ref` is idempotent |
| PATCH | /api/products/{id} | partial product fields (`client_ref` ignored) |
| DELETE | /api/products/{id} | JSON acknowledgement |
| GET | /api/users?limit=200 | `{items, total, limit, offset}` |
| POST | /api/users | `{email, password, display_name, role}` → created profile |
| PATCH | /api/users/{id} | `{role}`, `{display_name}` and/or `{active}` (suspending revokes that account's tokens) |
| GET | /api/dashboard | `{total_products, expiring_soon, expired, total_users, generated_at}` |
| GET / POST | /api/facilities | `{items, total}` / `{name, address, latitude, longitude}` |
| PATCH / DELETE | /api/facilities/{id} | partial facility fields / JSON acknowledgement |

Field mapping performed in `app.js`: `profiles.display_name` is used as the user name (`full_name` kept as a legacy alias), products use `user_id`, `min_stock`, `expiry_date`, `image_url`. Product status is not stored by the backend, so it is derived client-side from `expiry_date`, `quantity` and `min_stock` using the same precedence as demo mode (expiry first, then stock level). Dashboard cards, status bars and category bars are recomputed from the loaded product list, so the HTML structure and CSS classes are unchanged in both modes.

Errors: the backend returns `{"detail": "message"}`. `401` on `/api/login` is shown as an incorrect email/password message; `403` is shown as "This account does not have administrator privileges"; any `401` on another call clears the session and returns to the login view.

Live-mode notes: accounts are created through `POST /api/users` (the "+ Create user" dialog now posts email + initial password), and `profiles.active` drives the Suspend/Activate button — suspending bumps the server-side token version so the suspended account is logged out on its next request. Products use a fixed `Food / Dairy / Drinks / Others` category select, matching the database check constraint. Facilities is a full CRUD page shared with the mobile app. Lists request the first 200 rows; when the backend reports a larger `total`, the banner states how many are shown. Never deploy demo mode as real admin authentication.

## Coursework demo checklist
- Correct/incorrect login (live: wrong password → error, non-admin → privilege error; demo: demo credentials), logout, every navigation link.
- Create/edit/delete a product; check dashboard changes and search/status filter.
- Demo only: create a user, suspend/reactivate it, and show empty search results.
- View stock alerts and download CSV in Reports.
- Refresh the page and check that the session token survives (sessionStorage) and that demo data persists in localStorage; reset sample data in demo mode.
- Use Chrome DevTools (Ctrl+Shift+I, Ctrl+Shift+M) to test 1440px, 768px and 390px; check keyboard tab navigation and form labels.
- Capture screenshots for the report and explain the live/demo switch.

## Verification and limitations
`node --check app.js`, `node --check config.js` and `node test-demo.js` pass, and the backend smoke tests (24 tests) pass with fake PostgREST clients. A full live browser run requires Supabase credentials and a real admin account, so end-to-end clicks against a real database still need to be verified manually. Production deployment, HTTPS and token hardening are out of scope for the coursework.

