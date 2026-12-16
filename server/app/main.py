"""SmartStock Admin API application factory.

Run locally:

    uvicorn app.main:app --reload --port 8000

OpenAPI docs: http://127.0.0.1:8000/docs
"""

from __future__ import annotations

import logging
from contextlib import asynccontextmanager

from fastapi import Depends, FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException

from . import __version__
from .config import Settings, get_settings
from .deps import get_db
from .errors import to_http_error
from .routers import auth, dashboard, facilities, products, users
from .schemas import DeepHealthResponse, HealthResponse, MessageResponse
from .supabase_client import SupabaseClient, SupabaseError, close_http_client

logger = logging.getLogger("smartstock.admin")

SERVICE_NAME = "SmartStock Admin API"


@asynccontextmanager
async def lifespan(app: FastAPI):
    settings = get_settings()
    if not settings.is_configured():
        logger.warning(
            "SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY are not set; "
            "Supabase-backed endpoints will fail until they are configured."
        )
    if settings.jwt_secret in ("", "change-me-in-production"):
        logger.warning("JWT_SECRET uses the insecure default value; set it in .env.")
    try:
        yield
    finally:
        # Release the shared httpx pool so reloads do not leak sockets.
        await close_http_client()


def _validation_detail(exc: RequestValidationError) -> str:
    errors = exc.errors()
    if not errors:
        return "Invalid request payload"
    first = errors[0]
    location = ".".join(str(part) for part in first.get("loc", ()) if part != "body")
    message = first.get("msg", "invalid value")
    return f"{location}: {message}" if location else str(message)


def create_app() -> FastAPI:
    settings: Settings = get_settings()
    origins = settings.origin_list
    allow_any = settings.allow_any_origin

    application = FastAPI(
        title=SERVICE_NAME,
        version=__version__,
        description=(
            "Web Admin backend for SmartStock. Admin login is delegated to "
            "Supabase Auth, role checks and data access use PostgREST with the "
            "server-side service_role key, and protected endpoints accept an "
            "HS256 Bearer token issued by this service."
        ),
        lifespan=lifespan,
    )

    application.add_middleware(
        CORSMiddleware,
        allow_origins=origins,
        # "*" cannot be combined with credentials, so credentials are only
        # enabled for explicit origin lists.
        allow_credentials=not allow_any,
        allow_methods=["*"],
        allow_headers=["*"],
        expose_headers=["Content-Range"],
    )

    # --- unified error envelope: {"detail": "<string>"} ------------------
    @application.exception_handler(StarletteHTTPException)
    async def http_exception_handler(request: Request, exc: StarletteHTTPException) -> JSONResponse:
        detail = exc.detail if isinstance(exc.detail, str) else str(exc.detail)
        return JSONResponse(
            status_code=exc.status_code,
            content={"detail": detail},
            headers=getattr(exc, "headers", None),
        )

    @application.exception_handler(RequestValidationError)
    async def validation_exception_handler(request: Request, exc: RequestValidationError) -> JSONResponse:
        return JSONResponse(status_code=422, content={"detail": _validation_detail(exc)})

    @application.exception_handler(Exception)
    async def unhandled_exception_handler(request: Request, exc: Exception) -> JSONResponse:
        logger.exception("Unhandled error on %s %s", request.method, request.url.path)
        return JSONResponse(status_code=500, content={"detail": "Internal server error"})

    @application.get("/health", response_model=HealthResponse, tags=["meta"], summary="Health probe")
    async def health() -> HealthResponse:
        return HealthResponse(status="ok", service=SERVICE_NAME, version=__version__)

    @application.get("/", response_model=MessageResponse, tags=["meta"], include_in_schema=False)
    async def root() -> MessageResponse:
        return MessageResponse(detail=f"{SERVICE_NAME} v{__version__} - see /docs")

    @application.get(
        "/health/deep",
        response_model=DeepHealthResponse,
        tags=["meta"],
        summary="Liveness plus a real Supabase round trip",
    )
    async def deep_health(db: SupabaseClient = Depends(get_db)) -> DeepHealthResponse:
        """Used by the demo checklist: proves the service_role key works."""
        try:
            profiles = await db.count("profiles")
        except SupabaseError as exc:
            mapped = to_http_error(exc)
            return DeepHealthResponse(
                status="degraded",
                service=SERVICE_NAME,
                version=__version__,
                supabase=False,
                profiles=0,
                detail=str(mapped.detail),
            )
        return DeepHealthResponse(
            status="ok",
            service=SERVICE_NAME,
            version=__version__,
            supabase=True,
            profiles=profiles,
            detail="",
        )

    application.include_router(auth.router)
    application.include_router(dashboard.router)
    application.include_router(products.router)
    application.include_router(users.router)
    application.include_router(facilities.router)

    return application


app = create_app()
