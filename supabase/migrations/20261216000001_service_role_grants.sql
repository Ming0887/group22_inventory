-- Migration: 20261216000001_service_role_grants
-- The FastAPI admin backend reads and writes every table through PostgREST with
-- the service_role key. The baseline schema only granted privileges to
-- `authenticated`, so service_role hit "permission denied for table products"
-- (PostgreSQL 42501) even though the key itself was valid.
--
-- service_role bypasses Row Level Security; the grants below are the privileges
-- it still needs. Applied to existing objects and to future ones created in
-- public. Idempotent: safe to re-run.

grant usage on schema public to service_role;

grant select, insert, update, delete
  on all tables in schema public
  to service_role;

grant usage, select
  on all sequences in schema public
  to service_role;

alter default privileges in schema public
  grant select, insert, update, delete on tables to service_role;

alter default privileges in schema public
  grant usage, select on sequences to service_role;

-- PostgREST caches the schema; refresh it so new tables and columns appear
-- immediately instead of after the next scheduled reload.
notify pgrst, 'reload schema';
