-- =====================================================================
--  SALONE MARKET - Roles update (run AFTER salone_market_supabase_schema.sql)
--  Supabase > SQL Editor > New query > paste > Run
--  Adds: seller order-status updates, seller reports, admin stats view,
--        helper to read the logged-in user's role.
-- =====================================================================

-- 1. Who am I? Returns 'customer', 'seller' or 'admin' for the logged-in user
create or replace function public.my_role()
returns text
language sql stable security definer set search_path = public
as $$
  select coalesce((select role from public.users where id = auth.uid()), 'customer');
$$;
grant execute on function public.my_role() to authenticated;

-- 2. Sellers (and admins) can move an order forward: processing -> delivered
create or replace function public.update_order_status(p_order_id uuid, p_status text)
returns text
language plpgsql security definer set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception 'Please log in';
  end if;
  if p_status not in ('processing', 'delivered', 'cancelled') then
    raise exception 'Status must be processing, delivered or cancelled';
  end if;
  if not (public.is_admin() or public.order_has_my_items(p_order_id)) then
    raise exception 'You can only update orders for your own shop';
  end if;
  if p_status = 'cancelled' and not public.is_admin() then
    raise exception 'Only an admin can cancel an order';
  end if;
  update public.orders set status = p_status where id = p_order_id;
  return p_status;
end;
$$;
revoke all on function public.update_order_status(uuid, text) from public, anon;
grant execute on function public.update_order_status(uuid, text) to authenticated;

-- 3. Customers can report a seller; admins review the reports
create table if not exists public.seller_reports (
  id          uuid primary key default gen_random_uuid(),
  seller_id   uuid not null references public.sellers (id) on delete cascade,
  reporter_id uuid not null references public.users (id) on delete cascade,
  reason      text not null check (char_length(reason) between 3 and 500),
  status      text not null default 'open' check (status in ('open', 'resolved')),
  created_at  timestamptz not null default now()
);
alter table public.seller_reports enable row level security;
drop policy if exists reports_insert on public.seller_reports;
create policy reports_insert on public.seller_reports for insert to authenticated
  with check (reporter_id = auth.uid());
drop policy if exists reports_read on public.seller_reports;
create policy reports_read on public.seller_reports for select to authenticated
  using (reporter_id = auth.uid() or public.is_admin());
drop policy if exists reports_admin on public.seller_reports;
create policy reports_admin on public.seller_reports for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- 4. Admin dashboard numbers (only admins get a row back)
create or replace view public.admin_stats
with (security_invoker = true)
as
select
  (select count(*) from public.users)                                   as total_users,
  (select count(*) from public.sellers where status = 'approved')       as approved_sellers,
  (select count(*) from public.sellers where status = 'pending')        as pending_sellers,
  (select count(*) from public.products where is_active)                as live_products,
  (select count(*) from public.orders)                                  as total_orders,
  (select coalesce(sum(total), 0) from public.orders where status in ('paid','processing','delivered')) as sales_value,
  (select count(*) from public.seller_reports where status = 'open')    as open_reports
where public.is_admin();
grant select on public.admin_stats to authenticated;

-- 5. Seller dashboard numbers (one row for the logged-in seller)
create or replace view public.seller_stats
with (security_invoker = true)
as
select
  s.id as seller_id,
  s.shop_name,
  s.status,
  (select count(*) from public.products p where p.seller_id = s.id)                         as product_count,
  (select count(distinct oi.order_id) from public.order_items oi where oi.seller_id = s.id) as order_count,
  (select coalesce(sum(oi.line_total), 0) from public.order_items oi where oi.seller_id = s.id) as sales_value,
  (select coalesce(round(avg(f.rating), 1), 0) from public.feedback f
     join public.products p on p.id = f.product_id where p.seller_id = s.id)                as avg_rating
from public.sellers s
where s.user_id = auth.uid();
grant select on public.seller_stats to authenticated;

-- ---------------------------------------------------------------------
-- 6. TEST ACCOUNTS (do this after creating 3 users in
--    Authentication > Users > Add user, with "Auto Confirm User" ticked)
--    Change the emails if you used different ones, then run:
-- ---------------------------------------------------------------------
-- update public.users set role = 'admin' where email = 'admin@salonemarket.test';
-- insert into public.sellers (user_id, shop_name, area, whatsapp, description, women_led, status)
--   select id, 'Mariama Crafts Online', 'Lumley', '+23276000010', 'Handmade bags', true, 'approved'
--   from public.users where email = 'seller@salonemarket.test'
--   on conflict (user_id) do nothing;
-- (customer@salonemarket.test stays a normal customer)
