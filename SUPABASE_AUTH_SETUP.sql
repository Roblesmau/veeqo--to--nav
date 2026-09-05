-- ============================================================
-- Supabase Auth Gate Setup — Update RLS to require login
-- ============================================================
-- Run this SQL in your Supabase project's SQL Editor AFTER
-- setting up Auth in the Supabase dashboard (Authentication → Providers).
--
-- This replaces open-access RLS (`using (true)`) with
-- authenticated-only (`using (auth.role() = 'authenticated')`),
-- so the anon key alone can no longer read or modify data.
--
-- BEFORE running this:
-- 1. Supabase dashboard → Authentication → Providers → Email
--    Enable "Email" and "Confirm email" (magic link).
-- 2. Authentication → URL Configuration → set your app domain.

-- ============================================================
-- Update Table RLS Policies
-- ============================================================

-- app_settings: from open to authenticated-only
drop policy if exists "settings: read"   on app_settings;
drop policy if exists "settings: write"  on app_settings;
drop policy if exists "settings: update" on app_settings;

create policy "settings: read"   on app_settings for select using (auth.role() = 'authenticated');
create policy "settings: write"  on app_settings for insert with check (auth.role() = 'authenticated');
create policy "settings: update" on app_settings for update using (auth.role() = 'authenticated');

-- shared_files: from open to authenticated-only
drop policy if exists "files: read"   on shared_files;
drop policy if exists "files: write"  on shared_files;
drop policy if exists "files: update" on shared_files;

create policy "files: read"   on shared_files for select using (auth.role() = 'authenticated');
create policy "files: write"  on shared_files for insert with check (auth.role() = 'authenticated');
create policy "files: update" on shared_files for update using (auth.role() = 'authenticated');

-- activity_log: from open to authenticated-only
drop policy if exists "activity: read"  on activity_log;
drop policy if exists "activity: write" on activity_log;

create policy "activity: read"  on activity_log for select using (auth.role() = 'authenticated');
create policy "activity: write" on activity_log for insert with check (auth.role() = 'authenticated');

-- exported_orders: from open to authenticated-only
drop policy if exists "exported: read"   on exported_orders;
drop policy if exists "exported: write"  on exported_orders;
drop policy if exists "exported: update" on exported_orders;
drop policy if exists "exported: delete" on exported_orders;

create policy "exported: read"   on exported_orders for select using (auth.role() = 'authenticated');
create policy "exported: write"  on exported_orders for insert with check (auth.role() = 'authenticated');
create policy "exported: update" on exported_orders for update using (auth.role() = 'authenticated');
create policy "exported: delete" on exported_orders for delete using (auth.role() = 'authenticated');

-- nav_so_export_history: from open to authenticated-only
drop policy if exists "history: read"   on nav_so_export_history;
drop policy if exists "history: write"  on nav_so_export_history;
drop policy if exists "history: update" on nav_so_export_history;
drop policy if exists "history: delete" on nav_so_export_history;

create policy "history: read"   on nav_so_export_history for select using (auth.role() = 'authenticated');
create policy "history: write"  on nav_so_export_history for insert with check (auth.role() = 'authenticated');
create policy "history: update" on nav_so_export_history for update using (auth.role() = 'authenticated');
create policy "history: delete" on nav_so_export_history for delete using (auth.role() = 'authenticated');

-- ============================================================
-- Update Storage Bucket Policies (if using mau_main_items)
-- ============================================================
-- If you sync mau_main_items via a Supabase function or edge function,
-- the function's SERVICE_ROLE key bypasses RLS, so no policy change needed.
-- The 'files' bucket below is what the app uses to upload Items/Bin files.

drop policy if exists "files: public read"    on storage.objects;
drop policy if exists "files: public insert"  on storage.objects;
drop policy if exists "files: public update"  on storage.objects;

create policy "files: authenticated read"
on storage.objects for select
using (bucket_id = 'files' AND auth.role() = 'authenticated');

create policy "files: authenticated insert"
on storage.objects for insert
with check (bucket_id = 'files' AND auth.role() = 'authenticated');

create policy "files: authenticated update"
on storage.objects for update
using (bucket_id = 'files' AND auth.role() = 'authenticated');

-- ============================================================
-- Grant Permissions (for authenticated role)
-- ============================================================
grant usage on schema public to authenticated;
grant select, insert, update, delete on public.app_settings to authenticated;
grant select, insert, update, delete on public.shared_files to authenticated;
grant select, insert on public.activity_log to authenticated;
grant select, insert, update, delete on public.exported_orders to authenticated;
grant select, insert, update, delete on public.nav_so_export_history to authenticated;

-- Notify PostgREST to reload the schema cache
notify pgrst, 'reload schema';

-- ============================================================
-- Done
-- ============================================================
-- The app now requires authentication. Reload the page and
-- click "Send magic link" to receive a login email. The link
-- brings you back to the app and logs you in automatically.
