-- =====================================================================
--  SALONE MARKET  -  Supabase backend (PostgreSQL)
--  TECH307 Mobile Commerce Systems - Group Final Project
--  Limkokwing University of Creative Technology, Sierra Leone
--
--  HOW TO USE
--  1. Open your Supabase project > SQL Editor > New query.
--  2. Paste this whole file and click RUN (once).
--  3. Check Table Editor: 10 tables, 5 views, 2 storage buckets appear.
--
--  WHAT IT CREATES
--  - Tables: users, categories, sellers, products, cart_items,
--    wishlist_items, orders, order_items, payments, feedback
--  - Row Level Security (RLS) policies on every table
--  - Storage buckets for product images and profile pictures
--  - Triggers: auto-create user profile, protect roles, timestamps
--  - place_order() function: turns the cart into an order, a payment
--    and a receipt in one safe transaction
--  - Demo data: 5 categories, 4 approved sample shops, 12 products
--    (all fictional)
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. TABLES
-- ---------------------------------------------------------------------

-- 1.1 Users (one row per person who signs up; linked to Supabase Auth)
create table if not exists public.users (
  id            uuid primary key references auth.users (id) on delete cascade,
  email         text unique,
  display_name  text,
  phone_number  text,
  address       text,
  photo_url     text,
  role          text not null default 'customer'
                check (role in ('customer', 'seller', 'admin')),
  created_at    timestamptz not null default now()
);

-- 1.2 Product categories
create table if not exists public.categories (
  id          bigint generated always as identity primary key,
  name        text not null unique,
  icon        text,
  sort_order  int not null default 0
);

-- 1.3 Sellers (shops). user_id is null for shops managed by the
--     Salone Market team on behalf of a trader without a smartphone.
create table if not exists public.sellers (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid unique references public.users (id) on delete cascade,
  shop_name    text not null check (char_length(shop_name) between 2 and 60),
  area         text not null,
  phone        text,
  whatsapp     text,
  logo_url     text,
  description  text,
  women_led    boolean not null default false,
  status       text not null default 'pending'
               check (status in ('pending', 'approved', 'suspended')),
  created_at   timestamptz not null default now()
);

-- 1.4 Products
create table if not exists public.products (
  id           uuid primary key default gen_random_uuid(),
  seller_id    uuid not null references public.sellers (id) on delete cascade,
  category_id  bigint not null references public.categories (id),
  name         text not null check (char_length(name) between 2 and 80),
  description  text check (char_length(description) <= 1000),
  price        numeric(12, 2) not null check (price > 0),
  stock        int not null default 0 check (stock >= 0),
  image_url    text,
  is_featured  boolean not null default false,
  is_active    boolean not null default true,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);
create index if not exists products_category_idx on public.products (category_id);
create index if not exists products_seller_idx   on public.products (seller_id);

-- 1.5 Shopping cart (one row per product per user)
create table if not exists public.cart_items (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.users (id) on delete cascade,
  product_id  uuid not null references public.products (id) on delete cascade,
  quantity    int not null default 1 check (quantity between 1 and 99),
  added_at    timestamptz not null default now(),
  unique (user_id, product_id)
);

-- 1.6 Wishlist (saved items)
create table if not exists public.wishlist_items (
  user_id     uuid not null references public.users (id) on delete cascade,
  product_id  uuid not null references public.products (id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (user_id, product_id)
);

-- 1.7 Orders
create sequence if not exists public.order_number_seq start 1001;
create table if not exists public.orders (
  id                uuid primary key default gen_random_uuid(),
  order_number      text not null unique
                    default ('SM-' || nextval('public.order_number_seq')),
  user_id           uuid not null references public.users (id) on delete cascade,
  status            text not null default 'pending'
                    check (status in ('pending', 'paid', 'processing', 'delivered', 'cancelled')),
  subtotal          numeric(12, 2) not null check (subtotal >= 0),
  delivery_fee      numeric(12, 2) not null default 0 check (delivery_fee >= 0),
  total             numeric(12, 2) not null check (total >= 0),
  delivery_address  text not null,
  phone             text not null,
  created_at        timestamptz not null default now()
);
create index if not exists orders_user_idx on public.orders (user_id);

-- 1.8 Order items (a copy of each product at the moment of purchase)
create table if not exists public.order_items (
  id            uuid primary key default gen_random_uuid(),
  order_id      uuid not null references public.orders (id) on delete cascade,
  product_id    uuid references public.products (id) on delete set null,
  seller_id     uuid references public.sellers (id) on delete set null,
  product_name  text not null,
  unit_price    numeric(12, 2) not null check (unit_price >= 0),
  quantity      int not null check (quantity > 0),
  line_total    numeric(12, 2) generated always as (unit_price * quantity) stored
);
create index if not exists order_items_order_idx  on public.order_items (order_id);
create index if not exists order_items_seller_idx on public.order_items (seller_id);

-- 1.9 Payments and receipts
create sequence if not exists public.receipt_seq start 1;
create table if not exists public.payments (
  id               uuid primary key default gen_random_uuid(),
  order_id         uuid not null unique references public.orders (id) on delete cascade,
  user_id          uuid not null references public.users (id) on delete cascade,
  method           text not null
                   check (method in ('card_test', 'paypal_sandbox', 'mobile_money', 'cash_on_delivery')),
  amount           numeric(12, 2) not null check (amount >= 0),
  status           text not null check (status in ('successful', 'pending', 'failed')),
  transaction_ref  text not null,
  receipt_number   text not null unique,
  paid_at          timestamptz not null default now()
);

-- 1.10 Customer feedback (ratings and comments)
create table if not exists public.feedback (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.users (id) on delete cascade,
  product_id  uuid references public.products (id) on delete cascade,
  order_id    uuid references public.orders (id) on delete set null,
  rating      int not null check (rating between 1 and 5),
  comment     text check (char_length(comment) <= 500),
  created_at  timestamptz not null default now()
);
create index if not exists feedback_product_idx on public.feedback (product_id);


-- ---------------------------------------------------------------------
-- 2. HELPER FUNCTIONS
-- ---------------------------------------------------------------------

-- Is the logged-in user an admin?
create or replace function public.is_admin()
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (select 1 from public.users where id = auth.uid() and role = 'admin');
$$;

-- The seller (shop) id that belongs to the logged-in user, if any
create or replace function public.my_seller_id()
returns uuid
language sql stable security definer set search_path = public
as $$
  select id from public.sellers where user_id = auth.uid();
$$;

-- Is the logged-in user an APPROVED seller?
create or replace function public.is_approved_seller()
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (select 1 from public.sellers where user_id = auth.uid() and status = 'approved');
$$;


-- Does this order belong to the logged-in customer? (used by RLS)
create or replace function public.is_my_order(p_order_id uuid)
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (select 1 from public.orders where id = p_order_id and user_id = auth.uid());
$$;

-- Does this order contain products from the logged-in seller's shop?
create or replace function public.order_has_my_items(p_order_id uuid)
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (select 1 from public.order_items
                 where order_id = p_order_id and seller_id = public.my_seller_id());
$$;


-- ---------------------------------------------------------------------
-- 3. TRIGGERS
-- ---------------------------------------------------------------------

-- 3.1 When someone signs up in Supabase Auth, create their profile row
create or replace function public.handle_new_user()
returns trigger
language plpgsql security definer set search_path = public
as $$
begin
  insert into public.users (id, email, display_name, phone_number)
  values (
    new.id,
    new.email,
    coalesce(new.raw_user_meta_data ->> 'display_name', split_part(new.email, '@', 1)),
    new.raw_user_meta_data ->> 'phone_number'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- 3.2 Stop customers from making themselves admin or seller
create or replace function public.protect_user_role()
returns trigger
language plpgsql security definer set search_path = public
as $$
begin
  if new.role is distinct from old.role
     and auth.uid() is not null            -- SQL editor / dashboard is allowed
     and not public.is_admin() then
    raise exception 'Only an admin can change a user role';
  end if;
  return new;
end;
$$;

drop trigger if exists protect_user_role on public.users;
create trigger protect_user_role
  before update on public.users
  for each row execute function public.protect_user_role();

-- 3.3 Only an admin can approve or suspend a shop
create or replace function public.protect_seller_status()
returns trigger
language plpgsql security definer set search_path = public
as $$
begin
  if tg_op = 'INSERT' then
    if auth.uid() is not null and not public.is_admin() then
      new.status := 'pending';             -- new shops always wait for review
    end if;
  elsif new.status is distinct from old.status
        and auth.uid() is not null and not public.is_admin() then
    raise exception 'Only an admin can change a shop status';
  end if;
  return new;
end;
$$;

drop trigger if exists protect_seller_status on public.sellers;
create trigger protect_seller_status
  before insert or update on public.sellers
  for each row execute function public.protect_seller_status();

-- 3.4 When a shop is approved, give its owner the seller role
create or replace function public.promote_approved_seller()
returns trigger
language plpgsql security definer set search_path = public
as $$
begin
  if new.status = 'approved' and new.user_id is not null then
    update public.users set role = 'seller'
    where id = new.user_id and role = 'customer';
  end if;
  return new;
end;
$$;

drop trigger if exists promote_approved_seller on public.sellers;
create trigger promote_approved_seller
  after insert or update of status on public.sellers
  for each row execute function public.promote_approved_seller();

-- 3.5 Keep products.updated_at current
create or replace function public.touch_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists products_touch on public.products;
create trigger products_touch
  before update on public.products
  for each row execute function public.touch_updated_at();


-- ---------------------------------------------------------------------
-- 4. VIEWS (easy queries for FlutterFlow)
-- ---------------------------------------------------------------------

-- 4.1 Products with shop and category details (only live products)
create or replace view public.product_listings
with (security_invoker = true)
as
select
  p.id,
  p.name,
  p.description,
  p.price,
  p.stock,
  p.image_url,
  p.is_featured,
  p.created_at,
  c.id         as category_id,
  c.name       as category_name,
  s.id         as seller_id,
  s.shop_name,
  s.area,
  s.whatsapp,
  s.phone      as seller_phone,
  (s.status = 'approved') as seller_approved,
  coalesce((select round(avg(f.rating), 1) from public.feedback f where f.product_id = p.id), 0) as avg_rating,
  (select count(*) from public.feedback f where f.product_id = p.id) as review_count
from public.products p
join public.categories c on c.id = p.category_id
join public.sellers s    on s.id = p.seller_id
where p.is_active and s.status = 'approved';

-- 4.2 Receipts (one row per paid order)
create or replace view public.order_receipts
with (security_invoker = true)
as
select
  o.id              as order_id,
  o.order_number,
  o.user_id,
  u.display_name    as customer_name,
  u.email           as customer_email,
  o.delivery_address,
  o.phone,
  o.subtotal,
  o.delivery_fee,
  o.total,
  o.status          as order_status,
  o.created_at      as order_date,
  pay.receipt_number,
  pay.method        as payment_method,
  pay.status        as payment_status,
  pay.transaction_ref,
  pay.paid_at,
  (select count(*) from public.order_items oi where oi.order_id = o.id) as item_lines
from public.orders o
join public.users u     on u.id = o.user_id
left join public.payments pay on pay.order_id = o.id;


-- 4.3 Cart lines with product details (one query for the Cart page)
create or replace view public.cart_details
with (security_invoker = true)
as
select
  ci.id, ci.user_id, ci.product_id, ci.quantity, ci.added_at,
  p.name, p.price, p.image_url, p.stock,
  s.shop_name,
  (p.price * ci.quantity) as line_total
from public.cart_items ci
join public.products p on p.id = ci.product_id
join public.sellers s  on s.id = p.seller_id;

-- 4.4 Cart totals for the logged-in user
create or replace view public.cart_summary
with (security_invoker = true)
as
select
  ci.user_id,
  sum(ci.quantity)                     as item_count,
  sum(p.price * ci.quantity)           as subtotal,
  30::numeric(12, 2)                   as delivery_fee,
  sum(p.price * ci.quantity) + 30      as total
from public.cart_items ci
join public.products p on p.id = ci.product_id
group by ci.user_id;

-- 4.5 Wishlist with product details
create or replace view public.wishlist_details
with (security_invoker = true)
as
select
  w.user_id, w.product_id, w.created_at,
  p.name, p.price, p.image_url, s.shop_name, s.area
from public.wishlist_items w
join public.products p on p.id = w.product_id
join public.sellers s  on s.id = p.seller_id;

-- ---------------------------------------------------------------------
-- 5. CHECKOUT: place_order()
--    Called from FlutterFlow with an API call (see the build guide).
--    Everything happens in ONE transaction: if any step fails,
--    nothing is saved and the customer's cart is kept.
-- ---------------------------------------------------------------------
create or replace function public.place_order(
  p_address text,
  p_phone   text,
  p_method  text default 'card_test'
)
returns json
language plpgsql security definer set search_path = public
as $$
declare
  v_user      uuid := auth.uid();
  v_subtotal  numeric(12, 2);
  v_delivery  numeric(12, 2) := 30;     -- flat delivery fee in Leones
  v_order     public.orders;
  v_receipt   text;
  v_status    text;
  v_short     record;
begin
  if v_user is null then
    raise exception 'Please log in before checking out';
  end if;
  if coalesce(trim(p_address), '') = '' or coalesce(trim(p_phone), '') = '' then
    raise exception 'Delivery address and phone number are required';
  end if;
  if p_method not in ('card_test', 'paypal_sandbox', 'cash_on_delivery') then
    raise exception 'Mobile money is planned for the live launch. Please choose another method';
  end if;
  if not exists (select 1 from public.cart_items where user_id = v_user) then
    raise exception 'Your cart is empty';
  end if;

  -- Lock the products in the cart so two people cannot buy the last item
  perform 1 from public.products p
  join public.cart_items ci on ci.product_id = p.id
  where ci.user_id = v_user
  for update of p;

  -- Check stock and that every product is still on sale
  select p.name, p.stock, ci.quantity into v_short
  from public.cart_items ci
  join public.products p on p.id = ci.product_id
  join public.sellers s  on s.id = p.seller_id
  where ci.user_id = v_user
    and (ci.quantity > p.stock or not p.is_active or s.status <> 'approved')
  limit 1;
  if found then
    raise exception 'Sorry, "%" is not available in that quantity (only % left)', v_short.name, v_short.stock;
  end if;

  select sum(p.price * ci.quantity) into v_subtotal
  from public.cart_items ci
  join public.products p on p.id = ci.product_id
  where ci.user_id = v_user;

  v_status := case when p_method = 'cash_on_delivery' then 'pending' else 'paid' end;

  insert into public.orders (user_id, status, subtotal, delivery_fee, total, delivery_address, phone)
  values (v_user, v_status, v_subtotal, v_delivery, v_subtotal + v_delivery, trim(p_address), trim(p_phone))
  returning * into v_order;

  insert into public.order_items (order_id, product_id, seller_id, product_name, unit_price, quantity)
  select v_order.id, p.id, p.seller_id, p.name, p.price, ci.quantity
  from public.cart_items ci
  join public.products p on p.id = ci.product_id
  where ci.user_id = v_user;

  update public.products p
  set stock = p.stock - ci.quantity
  from public.cart_items ci
  where ci.product_id = p.id and ci.user_id = v_user;

  v_receipt := 'RCPT-' || to_char(now(), 'YYYYMMDD') || '-' || lpad(nextval('public.receipt_seq')::text, 5, '0');

  insert into public.payments (order_id, user_id, method, amount, status, transaction_ref, receipt_number)
  values (
    v_order.id, v_user, p_method, v_order.total,
    case when p_method = 'cash_on_delivery' then 'pending' else 'successful' end,
    'TEST-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 12)),
    v_receipt
  );

  delete from public.cart_items where user_id = v_user;

  return json_build_object(
    'order_id',       v_order.id,
    'order_number',   v_order.order_number,
    'receipt_number', v_receipt,
    'total',          v_order.total,
    'status',         v_status
  );
end;
$$;

revoke all on function public.place_order(text, text, text) from public, anon;
grant execute on function public.place_order(text, text, text) to authenticated;


-- ---------------------------------------------------------------------
-- 6. ROW LEVEL SECURITY (data protection)
--    RLS means the database itself checks every request.
--    A customer can never read another customer's cart, orders,
--    payments or profile, even if someone tampers with the app.
-- ---------------------------------------------------------------------
alter table public.users          enable row level security;
alter table public.categories     enable row level security;
alter table public.sellers        enable row level security;
alter table public.products       enable row level security;
alter table public.cart_items     enable row level security;
alter table public.wishlist_items enable row level security;
alter table public.orders         enable row level security;
alter table public.order_items    enable row level security;
alter table public.payments       enable row level security;
alter table public.feedback       enable row level security;

-- Users: see and edit only your own profile (admins see everyone)
drop policy if exists users_select on public.users;
create policy users_select on public.users for select to authenticated
  using (id = auth.uid() or public.is_admin());
drop policy if exists users_update on public.users;
create policy users_update on public.users for update to authenticated
  using (id = auth.uid() or public.is_admin())
  with check (id = auth.uid() or public.is_admin());

-- Categories: everyone can read; only admins change them
drop policy if exists categories_read on public.categories;
create policy categories_read on public.categories for select to anon, authenticated using (true);
drop policy if exists categories_admin on public.categories;
create policy categories_admin on public.categories for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- Sellers: approved shops are public; owners see their own; admins see all
drop policy if exists sellers_read on public.sellers;
create policy sellers_read on public.sellers for select to anon, authenticated
  using (status = 'approved' or user_id = auth.uid() or public.is_admin());
drop policy if exists sellers_apply on public.sellers;
create policy sellers_apply on public.sellers for insert to authenticated
  with check (user_id = auth.uid());
drop policy if exists sellers_update on public.sellers;
create policy sellers_update on public.sellers for update to authenticated
  using (user_id = auth.uid() or public.is_admin())
  with check (user_id = auth.uid() or public.is_admin());
drop policy if exists sellers_delete on public.sellers;
create policy sellers_delete on public.sellers for delete to authenticated
  using (public.is_admin());

-- Products: live products are public; approved sellers manage their own
drop policy if exists products_read on public.products;
create policy products_read on public.products for select to anon, authenticated
  using (
    (products.is_active and exists (select 1 from public.sellers s where s.id = products.seller_id and s.status = 'approved'))
    or seller_id = public.my_seller_id()
    or public.is_admin()
  );
drop policy if exists products_insert on public.products;
create policy products_insert on public.products for insert to authenticated
  with check ((seller_id = public.my_seller_id() and public.is_approved_seller()) or public.is_admin());
drop policy if exists products_update on public.products;
create policy products_update on public.products for update to authenticated
  using (seller_id = public.my_seller_id() or public.is_admin())
  with check ((seller_id = public.my_seller_id() and public.is_approved_seller()) or public.is_admin());
drop policy if exists products_delete on public.products;
create policy products_delete on public.products for delete to authenticated
  using (seller_id = public.my_seller_id() or public.is_admin());

-- Cart and wishlist: private to each user
drop policy if exists cart_own on public.cart_items;
create policy cart_own on public.cart_items for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists wishlist_own on public.wishlist_items;
create policy wishlist_own on public.wishlist_items for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Orders: customers read their own (created only through place_order);
-- sellers read orders that include their products; admins manage all
drop policy if exists orders_read on public.orders;
create policy orders_read on public.orders for select to authenticated
  using (
    user_id = auth.uid()
    or public.is_admin()
    or public.order_has_my_items(orders.id)
  );
drop policy if exists orders_admin_update on public.orders;
create policy orders_admin_update on public.orders for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

drop policy if exists order_items_read on public.order_items;
create policy order_items_read on public.order_items for select to authenticated
  using (
    seller_id = public.my_seller_id()
    or public.is_admin()
    or public.is_my_order(order_items.order_id)
  );

-- Payments / receipts: only the payer and admins
drop policy if exists payments_read on public.payments;
create policy payments_read on public.payments for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

-- Feedback: anyone can read reviews; you can only write/edit your own
drop policy if exists feedback_read on public.feedback;
create policy feedback_read on public.feedback for select to anon, authenticated using (true);
drop policy if exists feedback_insert on public.feedback;
create policy feedback_insert on public.feedback for insert to authenticated
  with check (user_id = auth.uid());
drop policy if exists feedback_update on public.feedback;
create policy feedback_update on public.feedback for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists feedback_delete on public.feedback;
create policy feedback_delete on public.feedback for delete to authenticated
  using (user_id = auth.uid() or public.is_admin());

grant select on public.product_listings to anon, authenticated;
grant select on public.order_receipts   to authenticated;
grant select on public.cart_details, public.cart_summary, public.wishlist_details to authenticated;


-- ---------------------------------------------------------------------
-- 7. STORAGE (product photos and profile pictures)
--    Files are saved in a folder named after the uploader's user id,
--    so people can only change their own files.
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public)
values ('product-images', 'product-images', true),
       ('avatars', 'avatars', true)
on conflict (id) do nothing;

drop policy if exists "Public can view images" on storage.objects;
create policy "Public can view images" on storage.objects for select
  using (bucket_id in ('product-images', 'avatars'));

drop policy if exists "Users upload to own folder" on storage.objects;
create policy "Users upload to own folder" on storage.objects for insert to authenticated
  with check (bucket_id in ('product-images', 'avatars')
              and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "Users update own files" on storage.objects;
create policy "Users update own files" on storage.objects for update to authenticated
  using (bucket_id in ('product-images', 'avatars')
         and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "Users delete own files" on storage.objects;
create policy "Users delete own files" on storage.objects for delete to authenticated
  using (bucket_id in ('product-images', 'avatars')
         and (storage.foldername(name))[1] = auth.uid()::text);


-- ---------------------------------------------------------------------
-- 8. DEMO DATA (fictional shops and products for testing)
-- ---------------------------------------------------------------------
insert into public.categories (name, icon, sort_order) values
  ('Clothing', 'checkroom', 1),
  ('Shoes', 'directions_walk', 2),
  ('Bags', 'shopping_bag', 3),
  ('Beauty', 'spa', 4),
  ('Accessories', 'watch', 5)
on conflict (name) do nothing;

insert into public.sellers (id, user_id, shop_name, area, phone, whatsapp, description, women_led, status) values
  ('11111111-1111-1111-1111-111111111111', null, 'Mariama Crafts', 'Lumley', '+23276000001', '+23276000001', 'Handmade leather bags from a small workshop.', true,  'approved'),
  ('22222222-2222-2222-2222-222222222222', null, 'Salone Styles',  'Wilberforce', '+23276000002', '+23276000002', 'Gara and Ankara clothing, sewn locally.', true,  'approved'),
  ('33333333-3333-3333-3333-333333333333', null, 'Step Up Shoes',  'Central Freetown', '+23276000003', '+23276000003', 'Everyday shoes and sandals.', false, 'approved'),
  ('44444444-4444-4444-4444-444444444444', null, 'Glow Naturals',  'Aberdeen', '+23276000004', '+23276000004', 'Natural beauty products and accessories.', true,  'approved')
on conflict (id) do nothing;

insert into public.products (seller_id, category_id, name, description, price, stock, is_featured)
select s.id, c.id, x.name, x.description, x.price, x.stock, x.featured
from (values
  ('Mariama Crafts', 'Bags',        'Handwoven Leather Handbag', 'Strong handmade leather handbag. Fits a phone, purse and notebook.', 450, 8,  true),
  ('Mariama Crafts', 'Bags',        'Travel Backpack',           'Spacious backpack with a laptop pocket, ideal for students.',         520, 4,  false),
  ('Salone Styles',  'Clothing',    'Gara Print Dress',          'Hand-dyed gara dress, light and comfortable for Freetown weather.',   380, 5,  true),
  ('Salone Styles',  'Clothing',    'Men''s Ankara Shirt',       'Short-sleeve Ankara shirt in bright colours. Sizes S to XXL.',       250, 12, true),
  ('Salone Styles',  'Clothing',    'Kids Ankara Set',           'Matching top and shorts for children aged 3 to 8.',                   200, 7,  false),
  ('Step Up Shoes',  'Shoes',       'Leather Sandals',           'Comfortable everyday leather sandals with a strong sole.',            300, 10, true),
  ('Step Up Shoes',  'Shoes',       'Canvas Sneakers',           'Lightweight sneakers for school, work and weekends.',                 650, 6,  false),
  ('Glow Naturals',  'Beauty',      'Shea Butter Skin Cream',    'Natural shea butter cream that keeps skin soft.',                     120, 20, true),
  ('Glow Naturals',  'Beauty',      'Lip Gloss Set',             'Set of three long-lasting lip gloss shades.',                         150, 15, false),
  ('Glow Naturals',  'Accessories', 'Beaded Necklace',           'Colourful handmade beaded necklace.',                                 180, 9,  true),
  ('Glow Naturals',  'Accessories', 'Phone Case',                'Shockproof phone case for popular Android phones.',                    90, 30, false),
  ('Mariama Crafts', 'Accessories', 'Leather Wallet',            'Slim handmade wallet with card slots.',                               160, 11, false)
) as x(shop, category, name, description, price, stock, featured)
join public.sellers s    on s.shop_name = x.shop
join public.categories c on c.name = x.category
where not exists (select 1 from public.products p where p.name = x.name);

-- ---------------------------------------------------------------------
-- 9. AFTER YOU CREATE YOUR OWN ACCOUNT IN THE APP
--    Make yourself admin (run in SQL Editor, change the email):
--    update public.users set role = 'admin' where email = 'you@example.com';
-- ---------------------------------------------------------------------
