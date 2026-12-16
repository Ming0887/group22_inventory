-- ---------------------------------------------------------------------------
-- Offline write queue: client-generated idempotency key for product inserts
-- ---------------------------------------------------------------------------
-- The Flutter app now writes to SQLite first and replays queued create/update/
-- delete operations once a connection is available. Every queued insert carries
-- a client_ref, so a replay whose first attempt actually reached the server
-- (but whose response was lost) cannot create a duplicate product for that
-- user. NULL keeps the column optional for rows created before this migration.

alter table public.products add column if not exists client_ref text;

create unique index if not exists products_user_client_ref_idx
  on public.products (user_id, client_ref)
  where client_ref is not null;
