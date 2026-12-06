# SmartStock — Web Admin Frontend

Standalone HTML/CSS/JavaScript frontend for the SmartStock coursework. No Flutter, Python, Node, database or server is required to run demo mode. All records are fictional. This is not a secure authentication system. Do not enter real credentials or private data.

## Run on Windows
1. Extract the ZIP to `C:\src\smartstock_admin_frontend` (ensure `index.html` is directly inside that folder).
2. Double-click `index.html` to open in Chrome or Edge. Keep the files together. Alternatively use VS Code's Live Server extension: open the folder, right-click `index.html`, Open with Live Server. Using a local HTTP preview gives more predictable browser storage than `file://`.
3. Sign in using `admin@smartstock.test` / `AdminDemo2026!`.
4. Explore Overview, Inventory, Users, Stock alerts and Reports. Demo login is simulated; user creation does not create working login accounts. Changes are saved in browser localStorage when permitted, otherwise demo records are in memory. Reset demo records restores seed data. Sign out clears the local session.

## File responsibilities
- index.html: semantic shell, login, navigation, modal form.
- style.css: shared color variables, cards, tables, responsive layout breakpoints (800px and 420px).
- app.js: state, rendering, validation, search, filters, charts, dialogs, CSV export and request wrapper.
- mock-api.js: simulated request/response interface and fictional records; not a backend or secure database.
- config.js: demo/live mode and API base URL.
- test-demo.js: optional Node test for mock logic (`node test-demo.js`).

## Handover to backend teammate
The existing mobile app is not changed; no data synchronizes until integration. The request wrapper in app.js calls mockRequest in demo mode or fetch in live mode. Your teammate must agree on the API contract, real authentication, authorization, validation, persistence, HTTPS, and deployment. For live mode, change config.js to `window.SMARTSTOCK_CONFIG = {mode:'live', apiBase:'/api'};` and serve the frontend from the same origin as the API, or use the actual HTTPS API base and configure CORS on the server. The live adapter expects JSON responses (including for deletes/logout) and a bearer token. Adapt the wrapper if using cookies or a different contract. The browser session token approach is for initial integration; review token security before production. Never deploy demo mode as real admin authentication.

| Method | Path | Expected data |
|---|---|---|
| POST | /login | request email/password; response {token,user} |
| GET | /me | user object |
| POST | /logout | JSON acknowledgement |
| GET | /products | array of product objects |
| POST | /products | product fields below |
| PUT | /products/{id} | product fields below |
| DELETE | /products/{id} | JSON acknowledgement |
| GET | /users | array of public users |
| POST | /users | name,email,password (live only) |
| PATCH | /users/{id} | {active:boolean} |
| GET | /dashboard | {users,products,units,lowStock,expired,statuses,categories} |

Product object: {id:number, owner_id:number, owner:string, name:string, category:string, quantity:number, minStock:number, expiryDate:'YYYY-MM-DD', status:'In Stock'|'Low Stock'|'Expiring Soon'|'Expired'}. Mutations send owner_id,name,category,quantity,minStock,expiryDate. Public user: {id:number,name:string,email:string,role:'admin'|'user',active:boolean}. Statuses and categories map labels to counts and units respectively. Errors should return JSON {error:'message'} and appropriate HTTP status. Backend must enforce admin-only access and avoid exposing password hashes. If using a different API, update app.js to map fields. Demo status prioritizes expiry over low stock; alerts still include low quantities.

## Coursework demo checklist
- Correct/incorrect demo login, logout, every navigation link.
- Create/edit/delete a fictional product; check dashboard changes and search/status filter.
- Create a fictional user, suspend/reactivate it, and show empty search results.
- View stock alerts and download CSV in Reports.
- Refresh the page and check browser persistence, then reset sample data.
- Use Chrome DevTools (Ctrl+Shift+I, Ctrl+Shift+M) to test 1440px, 768px and 390px; check keyboard tab navigation and form labels.
- Explain mock mode versus real API; show frontend source and capture actual screenshots for report.

## Verification and limitations
JavaScript syntax checks and mock logic test passed. Browser execution could not be verified here because the browser blocked both file URLs and localhost. Test the UI locally before submission. No live API, real authentication, mobile sync, or production deployment is included. The exact lecturer-specific admin page rubric was not supplied.
