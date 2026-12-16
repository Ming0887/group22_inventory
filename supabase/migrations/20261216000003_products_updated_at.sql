-- Migration: 20261216000003_products_updated_at
-- public.products.updated_at existed but nothing ever refreshed it, so the API
-- kept returning the creation timestamp for edited rows. This adds a generic
-- BEFORE UPDATE trigger and backfills nothing (created_at is already correct).
-- Idempotent: safe to re-run.

create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists products_set_updated_at on public.products;
create trigger products_set_updated_at
  before update on public.products
  for each row execute function public.set_updated_at();
