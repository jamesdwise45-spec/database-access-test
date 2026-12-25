-- Supabase-style Postgres: same role names and auth.uid() helper, made-up hotel data.
create role anon; create role authenticated;
create schema auth;
create function auth.uid() returns uuid language sql stable as
  $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
grant usage on schema auth, public to anon, authenticated;

create table hotels (id int primary key, name text, published boolean);
create table rooms (id int primary key, hotel_id int references hotels, name text, public_rate int, private_rate int);
create table research_notes (id int primary key, hotel_id int, note text);
create table subscribers (id int generated always as identity primary key, email text unique);
create table profiles (id uuid primary key, name text, role text default 'member');
create table ai_usage (visitor_id text primary key, used int not null default 0);

insert into hotels values (1,'Harbor House',true),(2,'Unannounced Hotel',false);
insert into rooms values (1,1,'Loft suite',420,295),(2,2,'Garden suite',380,240);
insert into research_notes values (1,1,'Owner may sell in spring');
insert into subscribers(email) values ('guest@example.com');
insert into profiles values ('00000000-0000-0000-0000-00000000000a','Ann','member'),
                            ('00000000-0000-0000-0000-00000000000b','Ben','member');

grant select, insert, update, delete on all tables in schema public to anon, authenticated;

alter table hotels enable row level security;
alter table rooms enable row level security;
alter table subscribers enable row level security;
alter table profiles enable row level security;
alter table ai_usage enable row level security;
-- mistake 1: row security never turned on for research_notes
-- mistake 2: drafts are readable
create policy hotels_read on hotels for select using (true);
-- mistake 3: a row policy can't hide the private_rate column
create policy rooms_read on rooms for select using (true);
-- mistake 4: any signed-in visitor can read the mailing list
create policy subs_add on subscribers for insert with check (true);
create policy subs_read on subscribers for select to authenticated using (true);
-- mistake 5: people can edit their own row, including their role
create policy prof_read on profiles for select using (id = auth.uid());
create policy prof_edit on profiles for update using (id = auth.uid());
-- mistake 6: a view that runs as its owner skips row security
create view hotel_export as select h.name, h.published, r.private_rate from hotels h join rooms r on r.hotel_id = h.id;
grant select on hotel_export to anon, authenticated;
-- mistake 7: the AI limit trusts an ID the visitor sends
create function use_ai(visitor text) returns boolean language plpgsql security definer set search_path = public as $$
declare n int; begin
  insert into ai_usage values (visitor, 1) on conflict (visitor_id) do update set used = ai_usage.used + 1 returning used into n;
  return n <= 3; end $$;
