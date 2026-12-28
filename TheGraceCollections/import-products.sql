-- =====================================================================
-- Phase 2: import current categories and products into Supabase
-- Run once in SQL Editor. Safe to re-run: existing rows are skipped.
-- =====================================================================

-- ---------- Categories (position sets the menu order) ----------
insert into public.categories (name, slug, position) values
  ('Air Fryers & Deep Fryers', 'air-fryers-and-deep-fryers', 10),
  ('Baby & Toddler', 'baby-and-toddler', 20),
  ('Beverages', 'beverages', 30),
  ('Books & Stationery', 'books-and-stationery', 40),
  ('Confectionery', 'confectionery', 50),
  ('Fashion', 'fashion', 60),
  ('Fragrance', 'fragrance', 70),
  ('Gadgets', 'gadgets', 80),
  ('Groceries', 'groceries', 90),
  ('Health & Beauty', 'health-and-beauty', 100),
  ('Health & Wellness', 'health-and-wellness', 110),
  ('Home & Living', 'home-and-living', 120),
  ('Homeware', 'homeware', 130),
  ('Pet', 'pet', 140),
  ('Test Cat', 'test-cat', 150),
  ('Other', 'other', 160)
on conflict (name) do nothing;

-- ---------- Products ----------
insert into public.products
  (name, description, price_pence, category_id, image_url, stock, weight_grams, active, created_at)
select '30 Piece Gold & White Cutlery Set', null, 1890, (select id from public.categories where name = 'Test Cat'), '/images/cutlery-gold.jpg', 10, 0, true, now() - interval '3 minutes'
where not exists (select 1 from public.products where name = '30 Piece Gold & White Cutlery Set');

insert into public.products
  (name, description, price_pence, category_id, image_url, stock, weight_grams, active, created_at)
select 'Hellmann''s Real Mayonnaise 750ml', null, 420, null, '/images/mayo.jpg', 0, 0, true, now() - interval '2 minutes'
where not exists (select 1 from public.products where name = 'Hellmann''s Real Mayonnaise 750ml');

insert into public.products
  (name, description, price_pence, category_id, image_url, stock, weight_grams, active, created_at)
select '100ml Mitchum Women Unscented Roll-On Antiperspirant 48Hr Protection 6-12 Pack', 'Pure Fresh Roll On: Mitchum Woman Triple Odour Defence Pure Fresh 48HR Protection
Anti-Perspirant & Deodorant Roll On 100ml, expertly formulated for ultra-powerful 48
hour sweat + odour control, so you can feel your most confident.

Features:
- Triple Odour Defence Technology
- Ultra Powerful 48 Hour Sweat & Odour Control
- Dermatologist Tested
- Alcohol Free', 1990, (select id from public.categories where name = 'Health & Beauty'), '/images/mitchum.jpg', 10, 0, true, now() - interval '1 minutes'
where not exists (select 1 from public.products where name = '100ml Mitchum Women Unscented Roll-On Antiperspirant 48Hr Protection 6-12 Pack');

-- ---------- Check: what was imported ----------
select p.name, c.name as category, p.price_pence, p.stock
from public.products p
left join public.categories c on c.id = p.category_id
order by p.created_at;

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