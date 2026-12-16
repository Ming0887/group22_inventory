"""Application settings.

All values come from environment variables or a local ``.env`` file
(see ``.env.example``). Defaults are intentionally safe/empty so that the
module can be imported (and unit tested) without any secrets present.
"""

from __future__ import annotations

from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Runtime configuration for the SmartStock Admin API."""

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        case_sensitive=False,
        extra="ignore",
    )

    # --- Supabase ---------------------------------------------------------
    supabase_url: str = ""

    # SERVICE ROLE KEY: bypasses Row Level Security.
    # SERVER-SIDE ONLY - never expose this value to the Flutter app, the web
    # admin bundle, API responses or logs.
    supabase_service_role_key: str = ""

    # --- Own admin token (HS256) -----------------------------------------
    jwt_secret: str = "change-me-in-production"
    jwt_algorithm: str = "HS256"
    jwt_expire_minutes: int = 60

    # --- HTTP -------------------------------------------------------------
    allowed_origins: str = "*"
    upstream_timeout_seconds: float = 15.0
    expiring_soon_days: int = 7

    # ------------------------------------------------------------------
    @property
    def origin_list(self) -> list[str]:
        """Parsed CORS allow-list."""
        raw = (self.allowed_origins or "*").replace(";", ",")
        origins = [item.strip() for item in raw.split(",") if item.strip()]
        return origins or ["*"]

    @property
    def allow_any_origin(self) -> bool:
        return "*" in self.origin_list

    @property
    def base_url(self) -> str:
        return (self.supabase_url or "").rstrip("/")

    @property
    def password_token_url(self) -> str:
        """Supabase Auth REST endpoint used for email/password sign in."""
        return f"{self.base_url}/auth/v1/token?grant_type=password"

    @property
    def rest_url(self) -> str:
        """Base URL of the Supabase PostgREST API."""
        return f"{self.base_url}/rest/v1"

    def is_configured(self) -> bool:
        return bool(self.base_url and self.supabase_service_role_key)


@lru_cache(maxsize=1)
def get_settings() -> Settings:
    """Cached settings accessor (also used as a FastAPI dependency)."""
    return Settings()


def reset_settings_cache() -> None:
    """Clear the settings cache (used by tests)."""
    get_settings.cache_clear()
