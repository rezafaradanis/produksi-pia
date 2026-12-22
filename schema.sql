-- Skema database Perencana Produksi Pia (Supabase / Postgres)
-- Aman dijalankan sekali pada proyek baru.

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  role text not null default 'leader' check (role in ('dev','admin','leader')),
  approved boolean not null default false,
  area text check (area in ('cooker','mixer','enc','oven','wrap','pack')),
  nik text,
  nama text,
  rejected boolean not null default false,
  created_at timestamptz not null default now()
);
alter table public.profiles enable row level security;
create unique index profiles_nik_key on public.profiles (nik) where nik is not null;

create schema if not exists private;
grant usage on schema private to authenticated;

create function private.is_approved() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles where id = (select auth.uid()) and approved)
$$;
-- dev = admin developer (semua hak). admin = admin produksi (input dan revisi data). leader = isi areanya sendiri.
create function private.is_dev() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles where id = (select auth.uid()) and approved and role = 'dev')
$$;
revoke execute on function private.is_dev() from public, anon;
grant execute on function private.is_dev() to authenticated;
create function private.is_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles where id = (select auth.uid()) and approved and role in ('admin','dev'))
$$;
revoke execute on function private.is_approved() from public, anon;
revoke execute on function private.is_admin() from public, anon;
grant execute on function private.is_approved() to authenticated;
grant execute on function private.is_admin() to authenticated;

-- Pendaftar pertama otomatis menjadi admin dan disetujui. Pendaftar berikutnya menunggu persetujuan admin.
create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
declare first_user boolean; v_nik text; v_nama text;
begin
  select not exists (select 1 from public.profiles) into first_user;
  v_nik := nullif(left(trim(coalesce(new.raw_user_meta_data->>'nik','')), 32), '');
  v_nama := nullif(left(trim(coalesce(new.raw_user_meta_data->>'nama','')), 80), '');
  insert into public.profiles (id, email, role, approved, nik, nama)
  values (new.id, new.email, case when first_user then 'dev' else 'leader' end, first_user, v_nik, v_nama);
  return new;
end $$;
revoke execute on function public.handle_new_user() from public, anon, authenticated;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

create policy "baca profil sendiri atau dev" on public.profiles
  for select to authenticated using (id = (select auth.uid()) or private.is_dev());
create policy "dev ubah profil" on public.profiles
  for update to authenticated using (private.is_dev()) with check (private.is_dev());

-- Area leader: hanya admin yang bisa mengubah profil, jadi leader tidak bisa mengganti area atau perannya sendiri.
create function private.my_area() returns text
language sql stable security definer set search_path = '' as $$
  select area from public.profiles where id = (select auth.uid()) and approved
$$;
revoke execute on function private.my_area() from public, anon;
grant execute on function private.my_area() to authenticated;

-- Rencana harian, diisi admin: varian, target karton, jam kerja dan istirahat.
create table public.day_plan (
  work_date date not null,
  line smallint not null check (line between 1 and 2),
  sku text not null,
  tgt_ctn numeric not null default 0,
  jam_kerja numeric not null default 7 check (jam_kerja > 0 and jam_kerja <= 24),
  jam_istirahat numeric not null default 1 check (jam_istirahat >= 0 and jam_istirahat <= 12),
  updated_by uuid default auth.uid() references auth.users(id) on delete set null,
  updated_at timestamptz not null default now(),
  primary key (work_date, line)
);
alter table public.day_plan enable row level security;
create policy "user disetujui baca rencana" on public.day_plan
  for select to authenticated using (private.is_approved());
create policy "admin tambah rencana" on public.day_plan
  for insert to authenticated with check (private.is_admin());
create policy "admin ubah rencana" on public.day_plan
  for update to authenticated using (private.is_admin()) with check (private.is_admin());
create policy "dev hapus rencana" on public.day_plan
  for delete to authenticated using (private.is_dev());

-- Isian per area per shift per line: absen, mesin jalan (awal shift) dan hasil produksi (akhir shift).
-- Semua user disetujui boleh membaca, tetapi menulis hanya untuk areanya sendiri (admin semua area).
create table public.shift_area (
  work_date date not null,
  shift smallint not null check (shift between 1 and 3),
  line smallint not null check (line between 1 and 2),
  area text not null check (area in ('cooker','mixer','enc','oven','wrap','pack')),
  hadir_l int not null default 0,
  hadir_p int not null default 0,
  mesin numeric not null default 0,
  res jsonb,
  updated_by uuid default auth.uid() references auth.users(id) on delete set null,
  updated_at timestamptz not null default now(),
  primary key (work_date, shift, line, area)
);
alter table public.shift_area enable row level security;
create index shift_area_date_idx on public.shift_area (work_date desc);
create policy "user disetujui baca isian" on public.shift_area
  for select to authenticated using (private.is_approved());
create policy "isi area sendiri atau admin" on public.shift_area
  for insert to authenticated with check (private.is_admin() or (private.is_approved() and area = private.my_area()));
create policy "ubah area sendiri atau admin" on public.shift_area
  for update to authenticated using (private.is_admin() or (private.is_approved() and area = private.my_area()))
  with check (private.is_admin() or (private.is_approved() and area = private.my_area()));
create policy "dev hapus isian" on public.shift_area
  for delete to authenticated using (private.is_dev());

create table public.app_settings (
  id int primary key check (id = 1),
  data jsonb not null,
  updated_by uuid default auth.uid() references auth.users(id) on delete set null,
  updated_at timestamptz not null default now()
);
alter table public.app_settings enable row level security;
create policy "user disetujui baca master" on public.app_settings
  for select to authenticated using (private.is_approved());
create policy "dev tambah master" on public.app_settings
  for insert to authenticated with check (private.is_dev());
create policy "dev ubah master" on public.app_settings
  for update to authenticated using (private.is_dev()) with check (private.is_dev());

-- Stasiun manual dan stok awal (Des 2026)
alter table public.day_plan add column if not exists manual jsonb;   -- {bucket:{tb,mp},pouch:{..},pcsan:{..}} pada baris line 1
alter table public.shift_area add column if not exists extra jsonb;   -- {sa:{pa|ga}} stok awal; {man:{bucket,pouch,pcsan}} orang hadir (area pack, line 1)
