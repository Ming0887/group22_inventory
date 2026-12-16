"""Seed one administrator account for the SmartStock admin console.

Requires 20261216000002_profiles_hardening.sql to be applied first
(profiles.email / active / token_version must exist).

Run:  server\\.venv\\Scripts\\python.exe seed_admin.py
Prints the email and the generated password once. Nothing is written to disk.
"""

from __future__ import annotations

import asyncio
import secrets
import string
import sys

from app.config import get_settings
from app.supabase_client import SupabaseClient, SupabaseError, close_http_client

EMAIL = "admin@smartstock.app"
DISPLAY_NAME = "SmartStock Admin"
COLUMNS = "id,email,display_name,role,active,token_version"
PASSWORD_ALPHABET = string.ascii_letters + string.digits + "!@#$%^&*-_=+"


def make_password(length: int = 18) -> str:
    while True:
        candidate = "".join(secrets.choice(PASSWORD_ALPHABET) for _ in range(length))
        if (
            any(c.islower() for c in candidate)
            and any(c.isupper() for c in candidate)
            and any(c.isdigit() for c in candidate)
            and any(not c.isalnum() for c in candidate)
        ):
            return candidate


async def main() -> int:
    settings = get_settings()
    if not settings.supabase_url or not settings.supabase_service_role_key:
        print("SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY missing in server/.env")
        return 1

    db = SupabaseClient(settings)
    password = make_password()
    created = False

    try:
        rows = await db.select(
            "profiles",
            {"select": COLUMNS, "email": f"eq.{EMAIL}", "limit": "1"},
        )
    except SupabaseError as exc:
        print(f"profiles lookup failed ({exc.status_code}): {exc.detail}")
        print("Apply output/apply_pending_migrations.sql in the Supabase SQL editor first.")
        await close_http_client()
        return 1

    if rows:
        user_id = rows[0]["id"]
        print(f"Account already exists: {EMAIL} ({user_id}) -- password unchanged.")
    else:
        try:
            user = await db.create_auth_user(EMAIL, password, DISPLAY_NAME)
        except SupabaseError as exc:
            print(f"create auth user failed ({exc.status_code}): {exc.detail}")
            await close_http_client()
            return 1
        user_id = user["id"]
        created = True
        print(f"Created auth user {EMAIL} ({user_id})")

    profile_rows = await db.select(
        "profiles", {"select": COLUMNS, "id": f"eq.{user_id}", "limit": "1"}
    )
    if profile_rows:
        await db.update(
            "profiles",
            {"id": f"eq.{user_id}"},
            {
                "role": "admin",
                "active": True,
                "email": EMAIL,
                "display_name": profile_rows[0].get("display_name") or DISPLAY_NAME,
            },
        )
        print("Promoted existing profile to admin.")
    else:
        await db.insert(
            "profiles",
            {
                "id": user_id,
                "display_name": DISPLAY_NAME,
                "role": "admin",
                "email": EMAIL,
                "active": True,
                "token_version": 0,
            },
        )
        print("Inserted profile row as admin.")

    final = await db.select(
        "profiles", {"select": COLUMNS, "id": f"eq.{user_id}", "limit": "1"}
    )
    if final:
        row = final[0]
        print(
            f"profile: id={row.get('id')} role={row.get('role')} "
            f"active={row.get('active')} tv={row.get('token_version')}"
        )

    if created:
        print("\n--- credentials (shown once) ---")
        print(f"email:    {EMAIL}")
        print(f"password: {password}")
        print("--------------------------------")

    await close_http_client()
    return 0


if __name__ == "__main__":
    sys.exit(asyncio.run(main()))
