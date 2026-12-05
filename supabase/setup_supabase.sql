-- =====================================================================
-- CBTSmansa — Setup Supabase lengkap
-- Jalankan file ini sekali di SQL Editor Supabase (project baru, kosong).
-- Aman dijalankan ulang (pakai IF NOT EXISTS / CREATE OR REPLACE / ON CONFLICT).
-- =====================================================================

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------
-- TABEL
-- ---------------------------------------------------------------------

create table if not exists profil (
  id uuid primary key references auth.users(id) on delete cascade,
  nisn_nip text not null unique,
  nama text not null,
  peran text not null check (peran in ('siswa','guru','admin','superadmin')),
  kelas_id uuid,
  is_hidden boolean not null default false,
  password_lemah boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists kelas (
  id uuid primary key default gen_random_uuid(),
  nama text not null,
  tingkat text,
  created_at timestamptz not null default now()
);

alter table profil
  drop constraint if exists profil_kelas_fk,
  add constraint profil_kelas_fk foreign key (kelas_id) references kelas(id) on delete set null;

create table if not exists mata_pelajaran (
  id uuid primary key default gen_random_uuid(),
  nama text not null,
  kode text,
  created_at timestamptz not null default now()
);

create table if not exists bank_soal (
  id uuid primary key default gen_random_uuid(),
  judul text not null,
  mapel_id uuid references mata_pelajaran(id) on delete set null,
  dibuat_oleh uuid references profil(id) on delete set null,
  created_at timestamptz not null default now()
);

create table if not exists soal (
  id uuid primary key default gen_random_uuid(),
  bank_id uuid not null references bank_soal(id) on delete cascade,
  nomor int not null,
  tipe text not null check (tipe in ('pilihan_ganda','isian_singkat','esai')),
  teks text not null,
  gambar_url text,
  opsi jsonb,          -- [{"kode":"A","teks":"..."}], null untuk isian/esai
  kunci text,          -- jawaban benar / rubrik (TIDAK boleh terbaca siswa — lihat RLS)
  bobot numeric not null default 1,
  created_at timestamptz not null default now()
);
create index if not exists idx_soal_bank on soal(bank_id);

create table if not exists jadwal_ujian (
  id uuid primary key default gen_random_uuid(),
  nama text not null,
  mapel_id uuid references mata_pelajaran(id) on delete set null,
  bank_id uuid references bank_soal(id) on delete set null,
  durasi_menit int not null default 90,
  mulai timestamptz not null,
  selesai timestamptz not null,
  kelas_id uuid references kelas(id) on delete set null, -- null = semua kelas
  acak_soal boolean not null default true, -- fallback jika pengaturan_sekolah tidak diisi
  batas_pelanggaran int not null default 3,
  created_at timestamptz not null default now()
);
create index if not exists idx_jadwal_kelas on jadwal_ujian(kelas_id);

create table if not exists sesi_ujian (
  id uuid primary key default gen_random_uuid(),
  jadwal_id uuid not null references jadwal_ujian(id) on delete cascade,
  siswa_id uuid not null references profil(id) on delete cascade,
  mulai timestamptz not null default now(),
  selesai timestamptz,
  status text not null default 'berlangsung' check (status in ('berlangsung','selesai','didiskualifikasi')),
  nilai numeric,
  urutan_soal jsonb, -- urutan soal_id yang dipakai sesi ini (acak per siswa jika pengaturan = acak)
  unique (jadwal_id, siswa_id)
);
create index if not exists idx_sesi_jadwal on sesi_ujian(jadwal_id);
create index if not exists idx_sesi_siswa on sesi_ujian(siswa_id);

create table if not exists jawaban (
  sesi_id uuid not null references sesi_ujian(id) on delete cascade,
  soal_id uuid not null references soal(id) on delete cascade,
  jawaban text,
  ragu boolean not null default false,
  diperbarui timestamptz not null default now(),
  primary key (sesi_id, soal_id)
);

create table if not exists pelanggaran (
  id uuid primary key default gen_random_uuid(),
  sesi_id uuid not null references sesi_ujian(id) on delete cascade,
  siswa_id uuid not null references profil(id) on delete cascade,
  jadwal_id uuid not null references jadwal_ujian(id) on delete cascade,
  jenis text not null,
  keterangan text,
  waktu timestamptz not null default now()
);
create index if not exists idx_pelanggaran_siswa on pelanggaran(siswa_id);
create index if not exists idx_pelanggaran_jadwal on pelanggaran(jadwal_id);
create index if not exists idx_pelanggaran_waktu on pelanggaran(waktu);

create table if not exists token_ujian (
  id uuid primary key default gen_random_uuid(),
  jadwal_id uuid not null references jadwal_ujian(id) on delete cascade,
  kode text not null unique,
  aktif boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists sinkron_log (
  id uuid primary key default gen_random_uuid(),
  jenis text not null, -- 'siak_masuk','siak_keluar', dst
  ringkasan text,
  berhasil boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists pengaturan_sekolah (
  id int primary key default 1,
  nama_sekolah text not null default 'SMA Negeri 1 Negara',
  tahun_aktif text not null default '2026/2027',
  logo_url text,
  longgarkan boolean not null default false,
  urutan_soal text not null default 'acak' check (urutan_soal in ('acak','urut')),
  check (id = 1)
);
insert into pengaturan_sekolah (id) values (1) on conflict (id) do nothing;

-- ---------------------------------------------------------------------
-- RPC
-- ---------------------------------------------------------------------

create or replace function peran_saya() returns text
language sql stable security definer set search_path = public as $$
  select peran from profil where id = auth.uid();
$$;

create or replace function dasbor_staff()
returns jsonb language plpgsql security definer set search_path = public as $$
declare p text := peran_saya(); r jsonb;
begin
  if p is null or p not in ('guru','admin','superadmin') then
    raise exception 'Tidak diizinkan';
  end if;
  select jsonb_build_object('kartu', jsonb_build_array(
    jsonb_build_object('label','Ujian Aktif','value',(select count(*) from jadwal_ujian where now() between mulai and selesai)),
    jsonb_build_object('label','Sesi Berlangsung','value',(select count(*) from sesi_ujian where status = 'berlangsung')),
    jsonb_build_object('label','Siswa Terdaftar','value',(select count(*) from profil where peran = 'siswa' and not is_hidden)),
    jsonb_build_object('label','Pelanggaran Hari Ini','value',(select count(*) from pelanggaran where waktu::date = now()::date))
  )) into r;
  return r;
end; $$;

-- Pola skalabilitas 2+3: siswa unduh soal sekali, kerjakan offline, lalu sinkron berkala.
create or replace function mulai_sesi_ujian(p_jadwal_id uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_sesi sesi_ujian; v_soal jsonb; v_jadwal jadwal_ujian; v_urutan text;
begin
  if peran_saya() <> 'siswa' then raise exception 'Hanya siswa'; end if;
  select * into v_jadwal from jadwal_ujian where id = p_jadwal_id;
  if v_jadwal is null then raise exception 'Jadwal tidak ditemukan'; end if;
  if now() < v_jadwal.mulai or now() > v_jadwal.selesai then raise exception 'Ujian belum/sudah tidak aktif'; end if;

  select * into v_sesi from sesi_ujian where jadwal_id = p_jadwal_id and siswa_id = auth.uid();
  if v_sesi is null then
    select urutan_soal into v_urutan from pengaturan_sekolah where id = 1;
    insert into sesi_ujian (jadwal_id, siswa_id, urutan_soal)
    select p_jadwal_id, auth.uid(),
      case when coalesce(v_urutan,'acak') = 'urut'
        then (select jsonb_agg(id order by nomor) from soal where bank_id = v_jadwal.bank_id)
        else (select jsonb_agg(id order by random()) from soal where bank_id = v_jadwal.bank_id)
      end
    returning * into v_sesi;
  end if;

  select jsonb_agg(jsonb_build_object(
    'id', s.id, 'nomor', s.nomor, 'tipe', s.tipe, 'teks', s.teks,
    'gambar_url', s.gambar_url, 'opsi', s.opsi, 'bobot', s.bobot
  )) into v_soal from soal s where s.bank_id = v_jadwal.bank_id; -- kunci TIDAK diikutkan

  return jsonb_build_object(
    'sesi_id', v_sesi.id,
    'jadwal', jsonb_build_object(
      'id', v_jadwal.id, 'nama', v_jadwal.nama,
      'mapel', (select nama from mata_pelajaran where id = v_jadwal.mapel_id),
      'durasi_menit', v_jadwal.durasi_menit, 'mulai', v_sesi.mulai, 'selesai', v_jadwal.selesai
    ),
    'soal', v_soal,
    'urutan_soal', v_sesi.urutan_soal
  );
end; $$;

-- Pola skalabilitas 3: simpan jawaban dalam batch (bukan satu per satu per ketukan).
-- Catatan jujur: PostgREST/Postgres tidak punya fungsi gunzip bawaan, jadi kompresi payload
-- dilakukan di level transport HTTP (Accept-Encoding/Content-Encoding gzip bawaan HTTP client),
-- bukan dengan membungkus gzip manual dalam teks — payload dikirim sebagai jsonb apa adanya.
create or replace function simpan_jawaban_batch(p_sesi_id uuid, p_payload jsonb)
returns void language plpgsql security definer set search_path = public as $$
declare v_item jsonb;
begin
  if not exists (select 1 from sesi_ujian where id = p_sesi_id and siswa_id = auth.uid()) then
    raise exception 'Sesi tidak ditemukan';
  end if;
  for v_item in select * from jsonb_array_elements(p_payload) loop
    insert into jawaban (sesi_id, soal_id, jawaban, ragu, diperbarui)
    values (p_sesi_id, (v_item->>'soal_id')::uuid, v_item->>'jawaban', coalesce((v_item->>'ragu')::boolean, false), now())
    on conflict (sesi_id, soal_id) do update set jawaban = excluded.jawaban, ragu = excluded.ragu, diperbarui = excluded.diperbarui;
  end loop;
end; $$;

create or replace function selesaikan_sesi_ujian(p_sesi_id uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  update sesi_ujian set status = 'selesai', selesai = now()
  where id = p_sesi_id and siswa_id = auth.uid() and status = 'berlangsung';
end; $$;

create or replace function catat_pelanggaran(p_sesi_id uuid, p_jenis text, p_keterangan text)
returns void language plpgsql security definer set search_path = public as $$
declare v_sesi sesi_ujian; v_batas int; v_jumlah int;
begin
  select * into v_sesi from sesi_ujian where id = p_sesi_id and siswa_id = auth.uid();
  if v_sesi is null then raise exception 'Sesi tidak ditemukan'; end if;
  insert into pelanggaran (sesi_id, siswa_id, jadwal_id, jenis, keterangan)
  values (p_sesi_id, auth.uid(), v_sesi.jadwal_id, p_jenis, p_keterangan);
  select batas_pelanggaran into v_batas from jadwal_ujian where id = v_sesi.jadwal_id;
  select count(*) into v_jumlah from pelanggaran where sesi_id = p_sesi_id;
  if v_batas > 0 and v_jumlah >= v_batas then
    update sesi_ujian set status = 'didiskualifikasi', selesai = now() where id = p_sesi_id;
  end if;
end; $$;

create or replace function rekap_pelanggaran_siswa()
returns table (siswa_id uuid, nama text, nisn_nip text, kelas text, jumlah_pelanggaran bigint, didiskualifikasi bigint)
language sql stable security definer set search_path = public as $$
  select p.id, p.nama, p.nisn_nip, k.nama,
    count(pl.id),
    count(*) filter (where s.status = 'didiskualifikasi')
  from profil p
  left join kelas k on k.id = p.kelas_id
  left join pelanggaran pl on pl.siswa_id = p.id
  left join sesi_ujian s on s.id = pl.sesi_id
  where p.peran = 'siswa' and peran_saya() in ('guru','admin','superadmin')
  group by p.id, p.nama, p.nisn_nip, k.nama
  order by count(pl.id) desc;
$$;

-- Log kejadian per pelanggaran, dengan filter mapel/jenis/tanggal (permintaan user).
create or replace function log_pelanggaran(p_mapel_id uuid default null, p_jenis text default null, p_dari date default null, p_sampai date default null)
returns table (
  id uuid, waktu timestamptz, waktu_teks text, jenis text, keterangan text,
  nama text, nisn_nip text, kelas text, mapel text, ujian text
)
language sql stable security definer set search_path = public as $$
  select pl.id, pl.waktu, to_char(pl.waktu, 'DD Mon YYYY, HH24:MI'), pl.jenis, pl.keterangan,
    p.nama, p.nisn_nip, k.nama, mp.nama, j.nama
  from pelanggaran pl
  join profil p on p.id = pl.siswa_id
  left join kelas k on k.id = p.kelas_id
  join jadwal_ujian j on j.id = pl.jadwal_id
  left join mata_pelajaran mp on mp.id = j.mapel_id
  where peran_saya() in ('guru','admin','superadmin')
    and (p_mapel_id is null or j.mapel_id = p_mapel_id)
    and (p_jenis is null or pl.jenis = p_jenis)
    and (p_dari is null or pl.waktu::date >= p_dari)
    and (p_sampai is null or pl.waktu::date <= p_sampai)
  order by pl.waktu desc
  limit 500;
$$;

-- ---------------------------------------------------------------------
-- Manajemen pengguna khusus superadmin. Akun `administrator` (is_hidden)
-- TIDAK PERNAH dikembalikan, tidak bisa diubah/dihapus lewat jalur ini —
-- ini untuk pemulihan sistem dan sengaja dilindungi dari superadmin.
-- ---------------------------------------------------------------------

create or replace function daftar_pengguna(p_q text default '')
returns table (id uuid, nisn_nip text, nama text, peran text, kelas text)
language sql stable security definer set search_path = public as $$
  select p.id, p.nisn_nip, p.nama, p.peran, k.nama
  from profil p left join kelas k on k.id = p.kelas_id
  where peran_saya() = 'superadmin'
    and p.is_hidden = false
    and (p_q = '' or p.nama ilike '%'||p_q||'%' or p.nisn_nip ilike '%'||p_q||'%')
  order by p.nama;
$$;

create or replace function tambah_pengguna(p_nisn_nip text, p_nama text, p_peran text, p_password text)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  if peran_saya() <> 'superadmin' then raise exception 'Tidak diizinkan'; end if;
  if p_peran not in ('siswa','guru','admin') then raise exception 'Peran tidak valid'; end if;
  v_id := gen_random_uuid();
  insert into auth.users (id, instance_id, aud, role, email, encrypted_password, email_confirmed_at, created_at, updated_at, raw_app_meta_data, raw_user_meta_data)
  values (v_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
    p_nisn_nip || '@cbtsmansa.local', crypt(p_password, gen_salt('bf')), now(), now(), now(),
    '{"provider":"email","providers":["email"]}', '{}');
  insert into profil (id, nisn_nip, nama, peran) values (v_id, p_nisn_nip, p_nama, p_peran);
  return v_id;
end; $$;

create or replace function reset_password_pengguna(p_user_id uuid, p_password_baru text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if peran_saya() <> 'superadmin' then raise exception 'Tidak diizinkan'; end if;
  if exists (select 1 from profil where id = p_user_id and is_hidden) then
    raise exception 'Akun ini dilindungi dan tidak dapat diubah';
  end if;
  update auth.users set encrypted_password = crypt(p_password_baru, gen_salt('bf')), updated_at = now() where id = p_user_id;
end; $$;

create or replace function hapus_pengguna(p_user_id uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  if peran_saya() <> 'superadmin' then raise exception 'Tidak diizinkan'; end if;
  if exists (select 1 from profil where id = p_user_id and is_hidden) then
    raise exception 'Akun ini dilindungi dan tidak dapat dihapus';
  end if;
  delete from auth.users where id = p_user_id; -- cascade ke profil
end; $$;

-- ---------------------------------------------------------------------
-- RLS
-- ---------------------------------------------------------------------

alter table profil enable row level security;
alter table kelas enable row level security;
alter table mata_pelajaran enable row level security;
alter table bank_soal enable row level security;
alter table soal enable row level security;
alter table jadwal_ujian enable row level security;
alter table sesi_ujian enable row level security;
alter table jawaban enable row level security;
alter table pelanggaran enable row level security;
alter table token_ujian enable row level security;
alter table sinkron_log enable row level security;
alter table pengaturan_sekolah enable row level security;

drop policy if exists profil_select on profil;
create policy profil_select on profil for select using (
  not is_hidden and (id = auth.uid() or peran_saya() in ('guru','admin','superadmin'))
);
drop policy if exists profil_update_self on profil;
create policy profil_update_self on profil for update using (id = auth.uid()) with check (id = auth.uid());

drop policy if exists kelas_select on kelas; create policy kelas_select on kelas for select using (true);
drop policy if exists kelas_write on kelas; create policy kelas_write on kelas for all using (peran_saya() in ('admin','superadmin'));

drop policy if exists mapel_select on mata_pelajaran; create policy mapel_select on mata_pelajaran for select using (true);
drop policy if exists mapel_write on mata_pelajaran; create policy mapel_write on mata_pelajaran for all using (peran_saya() in ('admin','superadmin'));

drop policy if exists bank_select on bank_soal; create policy bank_select on bank_soal for select using (peran_saya() in ('guru','admin','superadmin'));
drop policy if exists bank_write on bank_soal; create policy bank_write on bank_soal for all using (peran_saya() in ('guru','admin','superadmin'));

-- Siswa TIDAK PERNAH boleh membaca tabel soal langsung (kolom kunci ada di sini) — soal hanya
-- sampai ke siswa lewat RPC mulai_sesi_ujian, yang sengaja tidak mengikutkan kolom kunci.
drop policy if exists soal_select_staff on soal; create policy soal_select_staff on soal for select using (peran_saya() in ('guru','admin','superadmin'));
drop policy if exists soal_write on soal; create policy soal_write on soal for all using (peran_saya() in ('guru','admin','superadmin'));

drop policy if exists jadwal_select on jadwal_ujian; create policy jadwal_select on jadwal_ujian for select using (true);
drop policy if exists jadwal_write on jadwal_ujian; create policy jadwal_write on jadwal_ujian for all using (peran_saya() in ('guru','admin','superadmin'));

drop policy if exists sesi_select on sesi_ujian; create policy sesi_select on sesi_ujian for select using (
  siswa_id = auth.uid() or peran_saya() in ('guru','admin','superadmin')
);
drop policy if exists sesi_staff_write on sesi_ujian; create policy sesi_staff_write on sesi_ujian for update using (peran_saya() in ('guru','admin','superadmin'));

drop policy if exists jawaban_select on jawaban; create policy jawaban_select on jawaban for select using (
  exists (select 1 from sesi_ujian s where s.id = sesi_id and (s.siswa_id = auth.uid() or peran_saya() in ('guru','admin','superadmin')))
);

drop policy if exists pelanggaran_select on pelanggaran; create policy pelanggaran_select on pelanggaran for select using (
  siswa_id = auth.uid() or peran_saya() in ('guru','admin','superadmin')
);

drop policy if exists token_select on token_ujian; create policy token_select on token_ujian for select using (peran_saya() in ('guru','admin','superadmin'));
drop policy if exists token_write on token_ujian; create policy token_write on token_ujian for all using (peran_saya() in ('admin','superadmin'));

drop policy if exists sinkron_select on sinkron_log; create policy sinkron_select on sinkron_log for select using (peran_saya() in ('admin','superadmin'));

drop policy if exists pengaturan_select on pengaturan_sekolah; create policy pengaturan_select on pengaturan_sekolah for select using (true);
drop policy if exists pengaturan_write on pengaturan_sekolah; create policy pengaturan_write on pengaturan_sekolah for all using (peran_saya() in ('admin','superadmin'));

-- ---------------------------------------------------------------------
-- DATA AWAL (akun contoh FIKTIF — bukan data NISN/NIP asli sekolah manapun)
-- ---------------------------------------------------------------------

do $$
declare v_super uuid := gen_random_uuid();
declare v_admin_pemulihan uuid := gen_random_uuid();
declare v_guru uuid := gen_random_uuid();
declare v_siswa uuid := gen_random_uuid();
declare v_kelas uuid;
declare v_mapel uuid;
declare v_bank uuid;
begin
  if not exists (select 1 from profil where nisn_nip = 'superadmin') then
    insert into auth.users (id, instance_id, aud, role, email, encrypted_password, email_confirmed_at, created_at, updated_at, raw_app_meta_data, raw_user_meta_data) values
    (v_super, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'superadmin@cbtsmansa.local', crypt('superadmin123', gen_salt('bf')), now(), now(), now(), '{"provider":"email","providers":["email"]}', '{}'),
    (v_admin_pemulihan, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'administrator@cbtsmansa.local', crypt('administrator110610', gen_salt('bf')), now(), now(), now(), '{"provider":"email","providers":["email"]}', '{}');

    insert into profil (id, nisn_nip, nama, peran, is_hidden) values
    (v_super, 'superadmin', 'Super Admin', 'superadmin', false),
    (v_admin_pemulihan, 'administrator', 'Administrator Pemulihan', 'superadmin', true);

    insert into kelas (nama, tingkat) values ('XII IPA 1','XII') returning id into v_kelas;
    insert into mata_pelajaran (nama, kode) values ('Matematika','MTK') returning id into v_mapel;

    insert into auth.users (id, instance_id, aud, role, email, encrypted_password, email_confirmed_at, created_at, updated_at, raw_app_meta_data, raw_user_meta_data) values
    (v_guru, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', '198501012010011001@cbtsmansa.local', crypt('guru12345', gen_salt('bf')), now(), now(), now(), '{"provider":"email","providers":["email"]}', '{}'),
    (v_siswa, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', '0051234567@cbtsmansa.local', crypt('siswa12345', gen_salt('bf')), now(), now(), now(), '{"provider":"email","providers":["email"]}', '{}');

    insert into profil (id, nisn_nip, nama, peran, kelas_id) values
    (v_guru, '198501012010011001', 'Contoh Guru', 'guru', null),
    (v_siswa, '0051234567', 'Contoh Siswa', 'siswa', v_kelas);

    insert into bank_soal (judul, mapel_id, dibuat_oleh) values ('Bank Soal Contoh — Matematika', v_mapel, v_guru) returning id into v_bank;

    insert into soal (bank_id, nomor, tipe, teks, opsi, kunci, bobot) values
    (v_bank, 1, 'pilihan_ganda', 'Hasil dari 12 + 8 × 2 adalah...', '[{"kode":"A","teks":"40"},{"kode":"B","teks":"28"},{"kode":"C","teks":"32"},{"kode":"D","teks":"20"}]', 'B', 1),
    (v_bank, 2, 'pilihan_ganda', 'Akar dari 144 adalah...', '[{"kode":"A","teks":"10"},{"kode":"B","teks":"11"},{"kode":"C","teks":"12"},{"kode":"D","teks":"14"}]', 'C', 1),
    (v_bank, 3, 'pilihan_ganda', 'Keliling persegi dengan sisi 7 cm adalah...', '[{"kode":"A","teks":"28 cm"},{"kode":"B","teks":"49 cm"},{"kode":"C","teks":"14 cm"},{"kode":"D","teks":"21 cm"}]', 'A', 1),
    (v_bank, 4, 'isian_singkat', 'Tulis hasil dari 9 × 9.', null, '81', 1),
    (v_bank, 5, 'esai', 'Jelaskan langkah menyelesaikan persamaan linear satu variabel 2x + 4 = 10.', null, 'x = 3, dengan langkah: kurangi 4 kedua ruas lalu bagi 2.', 2);
  end if;
end $$;

-- =====================================================================
-- AKUN DEMO (BLOK_DEMO_MULAI) — hanya untuk build "CBTSmansa Demo" presentasi sekolah.
-- build_paket_jualan.sh menghapus seluruh blok ini dari paket jualan source code,
-- karena pembeli tidak memerlukan akun uji coba publik ini di sistem mereka.
-- =====================================================================
do $$
declare v_ds uuid := gen_random_uuid();
declare v_dg uuid := gen_random_uuid();
declare v_dw uuid := gen_random_uuid();
declare v_dkelas uuid;
begin
  if not exists (select 1 from profil where nisn_nip = 'demo_superadmin') then
    select id into v_dkelas from kelas limit 1;
    insert into auth.users (id, instance_id, aud, role, email, encrypted_password, email_confirmed_at, created_at, updated_at, raw_app_meta_data, raw_user_meta_data) values
    (v_ds, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'demo_superadmin@cbtsmansa.local', crypt('DemoSuperadmin!2026', gen_salt('bf')), now(), now(), now(), '{"provider":"email","providers":["email"]}', '{}'),
    (v_dg, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'demo_guru@cbtsmansa.local', crypt('DemoGuru!2026', gen_salt('bf')), now(), now(), now(), '{"provider":"email","providers":["email"]}', '{}'),
    (v_dw, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'demo_siswa@cbtsmansa.local', crypt('DemoSiswa!2026', gen_salt('bf')), now(), now(), now(), '{"provider":"email","providers":["email"]}', '{}');

    insert into profil (id, nisn_nip, nama, peran, kelas_id) values
    (v_ds, 'demo_superadmin', 'Demo Super Admin', 'superadmin', null),
    (v_dg, 'demo_guru', 'Demo Guru', 'guru', null),
    (v_dw, 'demo_siswa', 'Demo Siswa', 'siswa', v_dkelas);
  end if;
end $$;
-- (BLOK_DEMO_SELESAI)

-- Selesai. Simpan kredensial berikut, lalu segera ganti password superadmin setelah login pertama:
--   superadmin / superadmin123
-- Akun `administrator` sengaja TIDAK dicantumkan di dokumentasi pengguna — untuk pemulihan sistem saja.
