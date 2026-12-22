-- Skema database Perencana Produksi Pia (Supabase / Postgres)
-- Aman dijalankan sekali pada proyek baru.

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  role text not null default 'leader' check (role in ('admin','leader')),
  approved boolean not null default false,
  created_at timestamptz not null default now()
);
alter table public.profiles enable row level security;

create schema if not exists private;
grant usage on schema private to authenticated;

create function private.is_approved() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles where id = (select auth.uid()) and approved)
$$;
create function private.is_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles where id = (select auth.uid()) and approved and role = 'admin')
$$;
revoke execute on function private.is_approved() from public, anon;
revoke execute on function private.is_admin() from public, anon;
grant execute on function private.is_approved() to authenticated;
grant execute on function private.is_admin() to authenticated;

-- Pendaftar pertama otomatis menjadi admin dan disetujui. Pendaftar berikutnya menunggu persetujuan admin.
create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
declare first_user boolean;
begin
  select not exists (select 1 from public.profiles) into first_user;
  insert into public.profiles (id, email, role, approved)
  values (new.id, new.email, case when first_user then 'admin' else 'leader' end, first_user);
  return new;
end $$;
revoke execute on function public.handle_new_user() from public, anon, authenticated;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

create policy "baca profil sendiri atau admin" on public.profiles
  for select to authenticated using (id = (select auth.uid()) or private.is_admin());
create policy "admin ubah profil" on public.profiles
  for update to authenticated using (private.is_admin()) with check (private.is_admin());

create table public.history (
  id uuid primary key default gen_random_uuid(),
  work_date date not null,
  shift smallint not null check (shift between 1 and 3),
  line smallint not null check (line between 1 and 2),
  sku text not null,
  st jsonb not null,
  created_by uuid default auth.uid() references auth.users(id) on delete set null,
  updated_at timestamptz not null default now(),
  unique (work_date, shift, line)
);
alter table public.history enable row level security;
create index history_date_idx on public.history (work_date desc);

create policy "user disetujui baca histori" on public.history
  for select to authenticated using (private.is_approved());
create policy "user disetujui tambah histori" on public.history
  for insert to authenticated with check (private.is_approved());
create policy "user disetujui ubah histori" on public.history
  for update to authenticated using (private.is_approved()) with check (private.is_approved());
create policy "admin hapus histori" on public.history
  for delete to authenticated using (private.is_admin());

create table public.app_settings (
  id int primary key check (id = 1),
  data jsonb not null,
  updated_by uuid default auth.uid() references auth.users(id) on delete set null,
  updated_at timestamptz not null default now()
);
alter table public.app_settings enable row level security;
create policy "user disetujui baca master" on public.app_settings
  for select to authenticated using (private.is_approved());
create policy "admin tambah master" on public.app_settings
  for insert to authenticated with check (private.is_admin());
create policy "admin ubah master" on public.app_settings
  for update to authenticated using (private.is_admin()) with check (private.is_admin());
