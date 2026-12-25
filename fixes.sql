alter table research_notes enable row level security;
revoke all on research_notes, ai_usage from anon, authenticated;

drop policy hotels_read on hotels;
create policy hotels_read on hotels for select using (published);
drop policy rooms_read on rooms;
create policy rooms_read on rooms for select using (exists (select 1 from hotels h where h.id = hotel_id and h.published));
revoke all on rooms from anon, authenticated;
grant select (id, hotel_id, name, public_rate) on rooms to anon, authenticated;

drop policy subs_read on subscribers;
revoke select, update, delete on subscribers from anon, authenticated;

revoke update on profiles from anon, authenticated;
grant update (name) on profiles to authenticated;
drop policy prof_edit on profiles;
create policy prof_edit on profiles for update using (id = auth.uid()) with check (id = auth.uid());

revoke all on hotel_export from anon, authenticated;
alter view hotel_export set (security_invoker = true);

-- the limit now counts signed-in accounts, plus one overall cap (a real one would reset daily)
create or replace function use_ai(visitor text) returns boolean language plpgsql security definer set search_path = public as $$
declare n int; total int; who text := auth.uid()::text; begin
  if who is null then return false; end if;
  insert into ai_usage values ('everyone', 1) on conflict (visitor_id) do update set used = ai_usage.used + 1 returning used into total;
  insert into ai_usage values (who, 1) on conflict (visitor_id) do update set used = ai_usage.used + 1 returning used into n;
  return n <= 3 and total <= 200; end $$;
