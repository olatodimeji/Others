-- =====================================================================
-- The Grace Collections by DG: database setup (Phase 1)
-- Run this once in Supabase: SQL Editor -> New query -> paste -> Run
-- All money is stored in pence (e.g. £18.90 = 1890) to avoid rounding errors.
-- =====================================================================

-- ---------- Helper: keep updated_at current ----------
create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ---------- Categories (menu order = position) ----------
create table public.categories (
  id          uuid primary key default gen_random_uuid(),
  name        text not null unique,
  slug        text not null unique,
  position    integer not null default 0,
  created_at  timestamptz not null default now()
);

-- ---------- Products ----------
create table public.products (
  id            uuid primary key default gen_random_uuid(),
  name          text not null,
  description   text,
  price_pence   integer not null check (price_pence >= 0),
  category_id   uuid references public.categories(id) on delete set null,
  image_url     text,
  stock         integer not null default 0 check (stock >= 0),
  weight_grams  integer not null default 0 check (weight_grams >= 0),
  active        boolean not null default true,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);
create index products_category_idx on public.products (category_id);
create trigger products_set_updated_at
  before update on public.products
  for each row execute function public.set_updated_at();

-- ---------- Customer profiles (one per login) ----------
create table public.profiles (
  id          uuid primary key references auth.users(id) on delete cascade,
  full_name   text,
  phone       text,
  is_admin    boolean not null default false,
  created_at  timestamptz not null default now()
);

-- Create a profile automatically whenever someone signs up
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, full_name)
  values (new.id, new.raw_user_meta_data->>'full_name');
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Is the current user an admin?
create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select is_admin from public.profiles where id = auth.uid()), false);
$$;

-- Customers may edit their own name and phone, but never their admin flag
revoke update on public.profiles from authenticated;
grant update (full_name, phone) on public.profiles to authenticated;

-- ---------- Shipping: zones (by country) and weight-band prices ----------
create table public.shipping_zones (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  countries   text[] not null default '{}',   -- two-letter codes, e.g. {GB} or {FR,DE,IE}
  created_at  timestamptz not null default now()
);

create table public.shipping_rates (
  id                uuid primary key default gen_random_uuid(),
  zone_id           uuid not null references public.shipping_zones(id) on delete cascade,
  min_weight_grams  integer not null default 0 check (min_weight_grams >= 0),
  max_weight_grams  integer not null check (max_weight_grams > min_weight_grams),
  price_pence       integer not null check (price_pence >= 0)
);
create index shipping_rates_zone_idx on public.shipping_rates (zone_id);

-- ---------- Orders ----------
create type public.order_status as enum
  ('pending', 'paid', 'packed', 'shipped', 'delivered', 'cancelled', 'refunded');

create table public.orders (
  id                     uuid primary key default gen_random_uuid(),
  order_number           bigint generated always as identity (start with 1001),
  user_id                uuid references auth.users(id) on delete set null,  -- empty for guest orders
  email                  text not null,
  status                 public.order_status not null default 'pending',
  currency               text not null default 'gbp',
  subtotal_pence         integer not null check (subtotal_pence >= 0),
  shipping_pence         integer not null default 0 check (shipping_pence >= 0),
  total_pence            integer not null check (total_pence >= 0),
  shipping_name          text,
  shipping_address       jsonb,
  stripe_session_id      text unique,
  stripe_payment_intent  text,
  carrier                text,
  tracking_number        text,
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),
  unique (order_number)
);
create index orders_user_idx  on public.orders (user_id);
create index orders_email_idx on public.orders (lower(email));
create trigger orders_set_updated_at
  before update on public.orders
  for each row execute function public.set_updated_at();

-- ---------- Order items (name and price are copied at purchase time) ----------
create table public.order_items (
  id                uuid primary key default gen_random_uuid(),
  order_id          uuid not null references public.orders(id) on delete cascade,
  product_id        uuid references public.products(id) on delete set null,
  product_name      text not null,
  unit_price_pence  integer not null check (unit_price_pence >= 0),
  quantity          integer not null check (quantity > 0),
  line_total_pence  integer generated always as (unit_price_pence * quantity) stored
);
create index order_items_order_idx on public.order_items (order_id);

-- =====================================================================
-- Security rules (Row Level Security)
-- =====================================================================
alter table public.categories     enable row level security;
alter table public.products       enable row level security;
alter table public.profiles       enable row level security;
alter table public.shipping_zones enable row level security;
alter table public.shipping_rates enable row level security;
alter table public.orders         enable row level security;
alter table public.order_items    enable row level security;

-- Categories: everyone can read, admins can change
create policy "Anyone can read categories" on public.categories
  for select to anon, authenticated using (true);
create policy "Admins manage categories" on public.categories
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- Products: public sees active products, admins see and change everything
create policy "Public reads active products" on public.products
  for select to anon, authenticated using (active or public.is_admin());
create policy "Admins manage products" on public.products
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- Profiles: you see and edit your own; admins can see all
create policy "Read own profile or admin" on public.profiles
  for select to authenticated using (id = auth.uid() or public.is_admin());
create policy "Update own profile" on public.profiles
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

-- Shipping: public can read (to show costs), admins change
create policy "Anyone can read shipping zones" on public.shipping_zones
  for select to anon, authenticated using (true);
create policy "Admins manage shipping zones" on public.shipping_zones
  for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy "Anyone can read shipping rates" on public.shipping_rates
  for select to anon, authenticated using (true);
create policy "Admins manage shipping rates" on public.shipping_rates
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- Orders: customers see only their own; admins see and update all.
-- There is deliberately NO insert policy: orders are created only by the
-- secure server functions (which use the secret key), never from the browser.
create policy "Read own orders or admin" on public.orders
  for select to authenticated using (user_id = auth.uid() or public.is_admin());
create policy "Admins update orders" on public.orders
  for update to authenticated using (public.is_admin()) with check (public.is_admin());

create policy "Read own order items or admin" on public.order_items
  for select to authenticated using (
    exists (
      select 1 from public.orders o
      where o.id = order_items.order_id
        and (o.user_id = auth.uid() or public.is_admin())
    )
  );

-- =====================================================================
-- Product photo storage
-- =====================================================================
insert into storage.buckets (id, name, public)
values ('product-images', 'product-images', true)
on conflict (id) do nothing;

create policy "Public can view product images" on storage.objects
  for select using (bucket_id = 'product-images');
create policy "Admins upload product images" on storage.objects
  for insert to authenticated with check (bucket_id = 'product-images' and public.is_admin());
create policy "Admins update product images" on storage.objects
  for update to authenticated using (bucket_id = 'product-images' and public.is_admin());
create policy "Admins delete product images" on storage.objects
  for delete to authenticated using (bucket_id = 'product-images' and public.is_admin());

--public role given basic permission to read the tables

-- Let the website's roles use the public schema
grant usage on schema public to anon, authenticated, service_role;

-- Anyone (visitors) can read the shop catalogue
grant select on public.categories, public.products,
                public.shipping_zones, public.shipping_rates
  to anon, authenticated;

-- Logged-in users: read their own profile and orders (the rules restrict which rows),
-- edit name and phone only
grant select on public.profiles, public.orders, public.order_items to authenticated;
grant update (full_name, phone) on public.profiles to authenticated;

-- Admins (also logged-in users) manage the shop; the rules block everyone else
grant insert, update, delete on public.categories, public.products,
                                public.shipping_zones, public.shipping_rates
  to authenticated;
grant update on public.orders to authenticated;

-- The secure server functions (used later for checkout) need full access
grant all on all tables in schema public to service_role;
grant all on all sequences in schema public to service_role;