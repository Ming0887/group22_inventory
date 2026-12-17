-- ---------------------------------------------------------------------------
-- One row per product name
-- ---------------------------------------------------------------------------
-- The inventory used to accept the same name twice: a user could add "Cheese"
-- by hand while a seeded sample row or an earlier device already held it, and
-- the list then showed two entries for the same physical product. The mobile
-- app now refuses a duplicate name in the form, in the ViewModel and in the
-- local SQLite cache; this index is the last line of defence, covering a
-- second device, a direct PostgREST call and two requests racing each other.
--
-- The expression matches `productNameKey` in lib/models/product.dart, so
-- "Cheese", " cheese " and "CHEESE" are the same product everywhere.

-- Step 1: fold existing duplicates into the oldest row of each name so the
-- unique index can be created. Quantities are summed, because a duplicated
-- entry is normally the same physical stock recorded twice.
with ranked as (
  select id,
         user_id,
         lower(btrim(name)) as name_key,
         quantity,
         row_number() over (
           partition by user_id, lower(btrim(name)) order by id
         ) as position
  from public.products
),
totals as (
  select user_id, name_key, sum(quantity) as total_quantity
  from ranked
  group by user_id, name_key
  having count(*) > 1
)
update public.products p
set quantity = t.total_quantity
from ranked r
join totals t on t.user_id = r.user_id and t.name_key = r.name_key
where p.id = r.id
  and r.position = 1;

with ranked as (
  select id,
         row_number() over (
           partition by user_id, lower(btrim(name)) order by id
         ) as position
  from public.products
)
delete from public.products p
using ranked r
where p.id = r.id
  and r.position > 1;

-- Step 2: refuse any future duplicate. `if not exists` keeps the migration
-- re-runnable.
create unique index if not exists products_user_name_unique_idx
  on public.products (user_id, lower(btrim(name)));
