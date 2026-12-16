// SmartStock admin console - runtime configuration.
//
// Two switchable profiles; change `mode` below and hard-reload the page:
//
//   LIVE (default) - talks to the FastAPI backend in ../server:
//       window.SMARTSTOCK_CONFIG = { mode: 'live', apiBase: 'http://127.0.0.1:8000' };
//       start it with:  cd server && uvicorn app.main:app --reload --port 8000
//
//   DEMO fallback - no backend at all, mock-api.js + localStorage:
//       window.SMARTSTOCK_CONFIG = { mode: 'demo', apiBase: '/api' };
//
// `apiBase` is the backend origin. app.js appends the '/api' prefix unless it
// is already part of the value, so both 'http://127.0.0.1:8000' and
// 'http://127.0.0.1:8000/api' are valid. The backend CORS allow-list
// (ALLOWED_ORIGINS, default '*') must cover the origin this page is served
// from - opening index.html straight from disk still works with the default.
window.SMARTSTOCK_CONFIG = { mode: 'live', apiBase: 'http://127.0.0.1:8000' };
