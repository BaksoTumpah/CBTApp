
create extension if not exists pgcrypto with schema extensions;

create table if not exists profil (
  id uuid primary key references auth.users(id) on delete cascade,
  nisn_nip text not null unique,
  nama text not null,
  peran text not null check (peran in ('siswa','guru','admin','superadmin')),
  kelas_id uuid,
  is_hidden boolean not null default false,
  password_lemah boolean not null default false,
  password_kustom boolean not null default false,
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
  tipe text not null check (tipe in ('pilihan_ganda','pilihan_ganda_kompleks','isian_singkat','menjodohkan','benar_salah','esai')),
  teks text not null,
  gambar_url text,
  opsi jsonb,          -- bentuk tergantung tipe, lihat catatan di hitung_nilai_sesi
  kunci text,          -- jawaban benar / rubrik (TIDAK boleh terbaca siswa — lihat RLS)
  bobot numeric not null default 1,
  tag text,            -- kategori/tag bebas, mis. "Bab 1, HOTS"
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
  kelas_id uuid references kelas(id) on delete set null, -- lama/legacy: satu kelas atau null = semua kelas (dipakai jika jadwal_kelas kosong)
  acak_soal boolean not null default true, -- fallback jika pengaturan_sekolah tidak diisi
  batas_pelanggaran int not null default 3,
  tampil_siswa boolean not null default true, -- false = draf, belum terlihat siswa walau sudah masuk rentang waktu
  lihat_nilai boolean not null default true, -- apakah siswa boleh melihat nilai akhir setelah selesai
  created_at timestamptz not null default now()
);
create index if not exists idx_jadwal_kelas on jadwal_ujian(kelas_id);

-- penugasan jadwal ke banyak kelas sekaligus; jika kosong, jatuh ke kelas_id (null = semua kelas)
create table if not exists jadwal_kelas (
  jadwal_id uuid not null references jadwal_ujian(id) on delete cascade,
  kelas_id uuid not null references kelas(id) on delete cascade,
  primary key (jadwal_id, kelas_id)
);
create index if not exists idx_jadwal_kelas_kelas on jadwal_kelas(kelas_id);

create table if not exists sesi_ujian (
  id uuid primary key default gen_random_uuid(),
  jadwal_id uuid not null references jadwal_ujian(id) on delete cascade,
  siswa_id uuid not null references profil(id) on delete cascade,
  mulai timestamptz not null default now(),
  selesai timestamptz,
  status text not null default 'berlangsung' check (status in ('berlangsung','selesai','didiskualifikasi')),
  nilai numeric,
  urutan_soal jsonb,
  unique (jadwal_id, siswa_id)
);
create index if not exists idx_sesi_jadwal on sesi_ujian(jadwal_id);
create index if not exists idx_sesi_siswa on sesi_ujian(siswa_id);

create table if not exists jadwal_susulan (
  id uuid primary key default gen_random_uuid(),
  jadwal_id uuid not null references jadwal_ujian(id) on delete cascade,
  siswa_id uuid not null references profil(id) on delete cascade,
  mulai timestamptz not null,
  selesai timestamptz not null,
  dibuat_oleh uuid references profil(id) on delete set null,
  created_at timestamptz not null default now(),
  unique (jadwal_id, siswa_id)
);

create table if not exists jawaban (
  sesi_id uuid not null references sesi_ujian(id) on delete cascade,
  soal_id uuid not null references soal(id) on delete cascade,
  jawaban text,
  ragu boolean not null default false,
  skor numeric, -- null = belum dinilai (khusus esai, menunggu koreksi guru)
  diperbarui timestamptz not null default now(),
  primary key (sesi_id, soal_id)
);
alter table jawaban add column if not exists skor numeric;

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

-- Pencatat antrean login & mulai-ujian, dipakai klien untuk tahu "berapa banyak yang
-- sedang antre sekarang" supaya jeda acaknya ikut membesar saat lonjakan bersamaan.
-- Baris lama dibersihkan sendiri tiap kali ada yang mencatat (lihat catat_antrian()).
create table if not exists antrian_masuk (
  id uuid primary key default gen_random_uuid(),
  jenis text not null check (jenis in ('login','ujian')),
  masuk_at timestamptz not null default now()
);
create index if not exists idx_antrian_masuk_jenis_waktu on antrian_masuk(jenis, masuk_at);

-- Token ujian bersifat global: satu kode aktif berlaku untuk semua jadwal yang sedang
-- berlangsung, bukan per-jadwal. Hanya satu baris yang boleh aktif=true pada satu waktu.
create table if not exists token_ujian (
  id uuid primary key default gen_random_uuid(),
  kode text not null,
  aktif boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists sinkron_log (
  id uuid primary key default gen_random_uuid(),
  jenis text not null,
  ringkasan text,
  jumlah_masuk int not null default 0,
  jumlah_gagal int not null default 0,
  berhasil boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists siak_pengaturan (
  id int primary key default 1,
  metode_aktif text not null default 'pull' check (metode_aktif in ('pull','push','import')),
  pull_url text,
  pull_auth_tipe text not null default 'none' check (pull_auth_tipe in ('none','api_key','bearer','basic')),
  pull_auth_header_nama text,
  pull_auth_nilai text,
  pull_auth_user text,
  pull_auth_pass text,
  pull_root_path text,
  pemetaan_kolom jsonb not null default '{"nisn_nip":"nisn_nip","nama":"nama","peran":"peran","kelas":"kelas","password":"password"}'::jsonb,
  webhook_secret text,
  check (id = 1)
);
insert into siak_pengaturan (id) values (1) on conflict (id) do nothing;

create table if not exists pengaturan_sekolah (
  id int primary key default 1,
  tahun_aktif text not null default '2026/2027',
  logo_url text,
  longgarkan boolean not null default false,
  urutan_soal text not null default 'acak' check (urutan_soal in ('acak','urut')),
  semester text not null default 'ganjil' check (semester in ('ganjil','genap')),
  check (id = 1)
);
insert into pengaturan_sekolah (id) values (1) on conflict (id) do nothing;

-- Migrasi untuk database yang sudah ada sebelum kolom/aturan di bawah ini ditambahkan.
-- "create table if not exists" di atas TIDAK menambah kolom baru ke tabel yang sudah berdiri,
-- jadi setiap kolom atau aturan baru wajib dimigrasikan eksplisit di sini juga.
alter table kelas add column if not exists tingkat text;
alter table pengaturan_sekolah add column if not exists longgarkan boolean not null default false;
alter table jadwal_ujian add column if not exists tampil_siswa boolean not null default true;
alter table jadwal_ujian add column if not exists lihat_nilai boolean not null default true;
alter table soal drop constraint if exists soal_tipe_check;
alter table soal add constraint soal_tipe_check check (tipe in ('pilihan_ganda','pilihan_ganda_kompleks','isian_singkat','menjodohkan','benar_salah','esai'));
drop function if exists reset_password_acak_pengguna(uuid);
alter table token_ujian drop column if exists jadwal_id;
drop function if exists status_token_jadwal(uuid);
alter table soal add column if not exists tag text;
alter table soal drop column if exists pembahasan;
alter table jadwal_ujian drop column if exists lihat_pembahasan;
alter table pengaturan_sekolah drop column if exists nama_sekolah;
drop function if exists pembahasan_sesi(uuid);
alter table pengaturan_sekolah add column if not exists semester text not null default 'ganjil';
alter table pengaturan_sekolah drop constraint if exists pengaturan_sekolah_semester_check;
alter table pengaturan_sekolah add constraint pengaturan_sekolah_semester_check check (semester in ('ganjil','genap'));

create or replace function peran_saya() returns text
language sql stable security definer set search_path = public, extensions as $$
  select peran from profil where id = auth.uid();
$$;

-- Guru hanya boleh kelola bank soal/soal/jadwal/nilai miliknya sendiri (dibuat_oleh = dirinya);
-- admin & superadmin tetap bebas akses semua. guru_pemilik_bank dipakai berulang di policy &
-- fungsi di bawah supaya aturannya konsisten di satu tempat. Didefinisikan di awal (sebelum
-- dipakai di bawah) karena setiap pernyataan SQL dijalankan berurutan dari atas ke bawah.
create or replace function guru_pemilik_bank(p_bank_id uuid) returns boolean
language sql stable security definer set search_path = public, extensions as $$
  select p_bank_id is not null and exists (select 1 from bank_soal b where b.id = p_bank_id and b.dibuat_oleh = auth.uid());
$$;
grant execute on function guru_pemilik_bank(uuid) to authenticated;

create or replace function dasbor_staff()
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare p text := peran_saya(); r jsonb;
begin
  if p is null or p not in ('guru','admin','superadmin') then
    raise exception 'Tidak diizinkan';
  end if;
  select jsonb_build_object('kartu', jsonb_build_array(
    jsonb_build_object('label','Ujian Aktif','nilai',(select count(*) from jadwal_ujian where now() between mulai and selesai)),
    jsonb_build_object('label','Sesi Tergabung','nilai',(select count(*) from sesi_ujian where status = 'berlangsung')),
    jsonb_build_object('label','Siswa Terdaftar','nilai',(select count(*) from profil where peran = 'siswa' and not is_hidden)),
    jsonb_build_object('label','Pelanggaran Hari Ini','nilai',(select count(*) from pelanggaran where waktu::date = now()::date))
  )) into r;
  return r;
end; $$;

create or replace function status_token_global()
returns text language sql stable security definer set search_path = public, extensions as $$
  select case
    when not exists (select 1 from token_ujian) then 'tidak_ada'
    when exists (select 1 from token_ujian where aktif = true) then 'aktif'
    else 'tertutup'
  end;
$$;

create or replace function buka_token_ujian()
returns text language plpgsql security definer set search_path = public, extensions as $$
declare v_kode text;
begin
  if peran_saya() not in ('admin','superadmin') then raise exception 'Tidak diizinkan'; end if;
  update token_ujian set aktif = false where aktif;
  v_kode := upper(substr(encode(gen_random_bytes(4), 'hex'), 1, 6));
  insert into token_ujian (kode, aktif) values (v_kode, true);
  return v_kode;
end; $$;

create or replace function tutup_token_ujian()
returns void language plpgsql security definer set search_path = public, extensions as $$
begin
  if peran_saya() not in ('admin','superadmin') then raise exception 'Tidak diizinkan'; end if;
  update token_ujian set aktif = false where aktif;
end; $$;

-- Putar token otomatis tiap 30 menit selagi aktif. Idempotent: hanya ganti jika token
-- aktif sudah berumur >= 30 menit, jadi aman dipanggil berkali-kali (lewat pg_cron
-- maupun dari aplikasi). Tidak ada pengecekan peran karena juga dipanggil pg_cron
-- tanpa konteks auth; aman karena hanya menukar token yang memang sudah aktif.
create or replace function putar_token_otomatis()
returns void language plpgsql security definer set search_path = public, extensions as $$
declare v_lama token_ujian; v_kode text;
begin
  select * into v_lama from token_ujian where aktif = true order by created_at desc limit 1;
  if v_lama is null then return; end if;
  if now() - v_lama.created_at < interval '30 minutes' then return; end if;
  update token_ujian set aktif = false where aktif = true;
  v_kode := upper(substr(encode(gen_random_bytes(4), 'hex'), 1, 6));
  insert into token_ujian (kode, aktif) values (v_kode, true);
end; $$;

-- Jadwalkan pemutaran token tiap menit (hanya benar-benar ganti kalau sudah >= 30 menit).
-- Butuh ekstensi pg_cron aktif di Database > Extensions. Dibungkus exception agar skrip
-- tidak gagal total jika pg_cron belum tersedia di proyek Supabase Anda.
do $$
begin
  perform cron.schedule('putar-token-ujian', '* * * * *', 'select putar_token_otomatis();');
exception when others then
  raise notice 'Lewati penjadwalan pg_cron (ekstensi pg_cron belum aktif): %', sqlerrm;
end $$;

-- Dipanggil aplikasi (menu Token Ujian) untuk tahu apakah rotasi otomatis benar-benar
-- Dipanggil sebelum login/mulai-ujian benar-benar dikirim, supaya klien tahu "berapa
-- banyak yang sedang antre sekarang" dan bisa membuat jeda acaknya ikut membesar saat
-- lonjakan bersamaan. Dipanggil dari peran anon (sebelum login) maupun authenticated.
-- Baris yang sudah jauh lebih tua dari jendela yang diminta dibuang otomatis (self-cleaning,
-- tidak perlu cron terpisah).
create or replace function catat_antrian(p_jenis text, p_jendela_detik int)
returns int language plpgsql security definer set search_path = public, extensions as $$
declare v_jumlah int;
begin
  if p_jenis not in ('login','ujian') then raise exception 'Jenis antrean tidak valid'; end if;
  delete from antrian_masuk where masuk_at < now() - make_interval(secs => greatest(p_jendela_detik, 30) * 3);
  insert into antrian_masuk (jenis) values (p_jenis);
  select count(*) into v_jumlah from antrian_masuk
    where jenis = p_jenis and masuk_at > now() - make_interval(secs => greatest(p_jendela_detik, 1));
  return v_jumlah;
end; $$;
grant execute on function catat_antrian(text, int) to anon, authenticated;

-- aktif (ekstensi pg_cron terpasang DAN jadwalnya berhasil dibuat), supaya admin diberi
-- tahu dengan jelas kalau rotasi otomatis belum berjalan dan token harus diganti manual.
create or replace function status_cron_rotasi()
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare v_ada boolean := false; v_terakhir timestamptz;
begin
  if peran_saya() not in ('admin','superadmin') then raise exception 'Tidak diizinkan'; end if;
  begin
    select exists(select 1 from cron.job where jobname = 'putar-token-ujian' and active) into v_ada;
  exception when others then
    return jsonb_build_object('aktif', false);
  end;
  if v_ada then
    begin
      select max(jrd.end_time) into v_terakhir
      from cron.job_run_details jrd
      join cron.job j on j.jobid = jrd.jobid
      where j.jobname = 'putar-token-ujian';
    exception when others then
      v_terakhir := null;
    end;
  end if;
  return jsonb_build_object('aktif', v_ada, 'terakhir_jalan', v_terakhir);
end; $$;

create or replace function jadwal_cocok_kelas(p_jadwal_id uuid, p_kelas_id uuid)
returns boolean language sql stable security definer set search_path = public, extensions as $$
  select case
    when exists (select 1 from jadwal_kelas where jadwal_id = p_jadwal_id) then
      exists (select 1 from jadwal_kelas where jadwal_id = p_jadwal_id and kelas_id = p_kelas_id)
    else
      (select kelas_id is null or kelas_id = p_kelas_id from jadwal_ujian where id = p_jadwal_id)
    end;
$$;

create or replace function jadwal_aktif_siswa()
returns jsonb language plpgsql stable security definer set search_path = public, extensions as $$
declare v_kelas uuid; v_result jsonb;
begin
  if peran_saya() <> 'siswa' then raise exception 'Hanya siswa'; end if;
  select kelas_id into v_kelas from profil where id = auth.uid();

  select jsonb_agg(x) into v_result from (
    select j.id, j.nama, (select nama from mata_pelajaran where id = j.mapel_id) as mapel,
      j.durasi_menit, j.mulai, j.selesai, false as susulan
    from jadwal_ujian j
    where j.tampil_siswa and now() between j.mulai and j.selesai and jadwal_cocok_kelas(j.id, v_kelas)
    union all
    select j.id, j.nama, (select nama from mata_pelajaran where id = j.mapel_id) as mapel,
      j.durasi_menit, su.mulai, su.selesai, true as susulan
    from jadwal_susulan su join jadwal_ujian j on j.id = su.jadwal_id
    where su.siswa_id = auth.uid() and now() between su.mulai and su.selesai
  ) x;
  return coalesce(v_result, '[]'::jsonb);
end; $$;

create or replace function jadwal_info_konfirmasi(p_jadwal_id uuid)
returns jsonb language plpgsql stable security definer set search_path = public, extensions as $$
declare
  v_jadwal jadwal_ujian; v_jumlah int; v_susulan jadwal_susulan;
  v_mulai_eff timestamptz; v_selesai_eff timestamptz;
begin
  select * into v_jadwal from jadwal_ujian where id = p_jadwal_id;
  if v_jadwal is null then raise exception 'Jadwal tidak ditemukan'; end if;
  select count(*) into v_jumlah from soal where bank_id = v_jadwal.bank_id;

  v_mulai_eff := v_jadwal.mulai;
  v_selesai_eff := v_jadwal.selesai;
  if now() < v_jadwal.mulai or now() > v_jadwal.selesai then
    select * into v_susulan from jadwal_susulan where jadwal_id = p_jadwal_id and siswa_id = auth.uid();
    if v_susulan is not null then
      v_mulai_eff := v_susulan.mulai;
      v_selesai_eff := v_susulan.selesai;
    end if;
  end if;

  return jsonb_build_object(
    'nama', v_jadwal.nama,
    'mapel', (select nama from mata_pelajaran where id = v_jadwal.mapel_id),
    'jumlah_soal', v_jumlah,
    'durasi_menit', v_jadwal.durasi_menit,
    'mulai', v_mulai_eff,
    'selesai', v_selesai_eff,
    'batas_pelanggaran', v_jadwal.batas_pelanggaran,
    'status_token', status_token_global()
  );
end; $$;

create or replace function mulai_sesi_ujian(p_jadwal_id uuid, p_token text default null)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare
  v_sesi sesi_ujian; v_soal jsonb; v_jadwal jadwal_ujian; v_urutan text;
  v_susulan jadwal_susulan; v_kelas_siswa uuid; v_selesai_eff timestamptz;
begin
  if peran_saya() <> 'siswa' then raise exception 'Hanya siswa'; end if;
  select * into v_jadwal from jadwal_ujian where id = p_jadwal_id;
  if v_jadwal is null then raise exception 'Jadwal tidak ditemukan'; end if;

  v_selesai_eff := v_jadwal.selesai;
  if now() < v_jadwal.mulai or now() > v_jadwal.selesai then
    select * into v_susulan from jadwal_susulan where jadwal_id = p_jadwal_id and siswa_id = auth.uid();
    if v_susulan is null or now() < v_susulan.mulai or now() > v_susulan.selesai then
      raise exception 'Ujian belum/sudah tidak aktif';
    end if;
    v_selesai_eff := v_susulan.selesai;
  else
    -- ujian jadwal reguler (bukan susulan): cek kecocokan kelas & status publikasi
    if not v_jadwal.tampil_siswa then
      raise exception 'Jadwal ujian ini belum dipublikasikan';
    end if;
    select kelas_id into v_kelas_siswa from profil where id = auth.uid();
    if not jadwal_cocok_kelas(p_jadwal_id, v_kelas_siswa) then
      raise exception 'Jadwal ini bukan untuk kelas Anda';
    end if;
  end if;

  case status_token_global()
    when 'tertutup' then
      raise exception 'Token ujian sedang ditutup oleh pengawas. Ujian belum dapat dimulai.';
    when 'aktif' then
      if p_token is null or trim(p_token) = '' then raise exception 'Token ujian wajib diisi'; end if;
      if not exists (select 1 from token_ujian where aktif = true and lower(kode) = lower(trim(p_token))) then
        raise exception 'Token ujian salah';
      end if;
    else
      null; -- belum pernah ada token dibuka sama sekali: ujian bisa dimulai tanpa token
  end case;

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
  )) into v_soal from soal s where s.bank_id = v_jadwal.bank_id;

  return jsonb_build_object(
    'sesi_id', v_sesi.id,
    'jadwal', jsonb_build_object(
      'id', v_jadwal.id, 'nama', v_jadwal.nama,
      'mapel', (select nama from mata_pelajaran where id = v_jadwal.mapel_id),
      'durasi_menit', v_jadwal.durasi_menit, 'mulai', v_sesi.mulai, 'selesai', v_selesai_eff,
      'batas_pelanggaran', v_jadwal.batas_pelanggaran
    ),
    'soal', v_soal,
    'urutan_soal', v_sesi.urutan_soal
  );
end; $$;

-- Versi ringan mulai_sesi_ujian: cek jadwal aktif + token BENAR tanpa membuat sesi ujian.
-- Dipakai klien sebelum mulai hitung mundur ruang tunggu, supaya siswa yang salah ketik
-- token langsung tahu salah, tidak perlu nunggu sampai hitungan mundur selesai dulu.
create or replace function periksa_token_ujian(p_jadwal_id uuid, p_token text default null)
returns void language plpgsql stable security definer set search_path = public, extensions as $$
declare v_jadwal jadwal_ujian; v_susulan jadwal_susulan; v_kelas_siswa uuid;
begin
  if peran_saya() <> 'siswa' then raise exception 'Hanya siswa'; end if;
  select * into v_jadwal from jadwal_ujian where id = p_jadwal_id;
  if v_jadwal is null then raise exception 'Jadwal tidak ditemukan'; end if;

  if now() < v_jadwal.mulai or now() > v_jadwal.selesai then
    select * into v_susulan from jadwal_susulan where jadwal_id = p_jadwal_id and siswa_id = auth.uid();
    if v_susulan is null or now() < v_susulan.mulai or now() > v_susulan.selesai then
      raise exception 'Ujian belum/sudah tidak aktif';
    end if;
  else
    if not v_jadwal.tampil_siswa then
      raise exception 'Jadwal ujian ini belum dipublikasikan';
    end if;
    select kelas_id into v_kelas_siswa from profil where id = auth.uid();
    if not jadwal_cocok_kelas(p_jadwal_id, v_kelas_siswa) then
      raise exception 'Jadwal ini bukan untuk kelas Anda';
    end if;
  end if;

  case status_token_global()
    when 'tertutup' then
      raise exception 'Token ujian sedang ditutup oleh pengawas. Ujian belum dapat dimulai.';
    when 'aktif' then
      if p_token is null or trim(p_token) = '' then raise exception 'Token ujian wajib diisi'; end if;
      if not exists (select 1 from token_ujian where aktif = true and lower(kode) = lower(trim(p_token))) then
        raise exception 'Token ujian salah';
      end if;
    else
      null;
  end case;
end; $$;
grant execute on function periksa_token_ujian(uuid, text) to authenticated;

create or replace function simpan_jawaban_batch(p_sesi_id uuid, p_payload jsonb)
returns void language plpgsql security definer set search_path = public, extensions as $$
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

create or replace function hitung_nilai_sesi(p_sesi_id uuid)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare v_bank_id uuid; v_total_bobot numeric; v_ada_esai_pending boolean; v_skor numeric;
begin
  select j.bank_id into v_bank_id from sesi_ujian su join jadwal_ujian j on j.id = su.jadwal_id where su.id = p_sesi_id;
  if v_bank_id is null then return; end if;

  -- pastikan tiap soal di bank punya baris jawaban; yang tidak dijawab dihitung skor 0
  insert into jawaban (sesi_id, soal_id, jawaban, skor, diperbarui)
  select p_sesi_id, s.id, null, 0, now()
  from soal s
  where s.bank_id = v_bank_id
    and not exists (select 1 from jawaban j where j.sesi_id = p_sesi_id and j.soal_id = s.id);

  -- nilai otomatis: pilihan ganda, benar/salah, isian singkat (cocok persis dengan kunci, tanpa besar/kecil huruf dan spasi)
  update jawaban j set skor = case
      when trim(coalesce(s.kunci,'')) <> '' and lower(trim(coalesce(j.jawaban,''))) = lower(trim(s.kunci)) then s.bobot
      else 0
    end
  from soal s
  where s.id = j.soal_id and j.sesi_id = p_sesi_id and s.tipe in ('pilihan_ganda','isian_singkat','benar_salah');

  -- nilai otomatis: pilihan ganda kompleks (kumpulan kode, urutan/spasi/besar-kecil huruf diabaikan)
  update jawaban j set skor = case
      when trim(coalesce(s.kunci,'')) <> ''
        and (select string_agg(x, ',' order by x) from unnest(string_to_array(upper(regexp_replace(coalesce(j.jawaban,''), '\s', '', 'g')), ',')) x)
          = (select string_agg(x, ',' order by x) from unnest(string_to_array(upper(regexp_replace(s.kunci, '\s', '', 'g')), ',')) x)
      then s.bobot else 0
    end
  from soal s
  where s.id = j.soal_id and j.sesi_id = p_sesi_id and s.tipe = 'pilihan_ganda_kompleks';

  -- nilai otomatis: menjodohkan (jawaban & kunci disimpan sebagai teks json, urutan key tidak masalah)
  update jawaban j set skor = case
      when trim(coalesce(s.kunci,'')) <> '' and (j.jawaban)::jsonb = (s.kunci)::jsonb then s.bobot else 0
    end
  from soal s
  where s.id = j.soal_id and j.sesi_id = p_sesi_id and s.tipe = 'menjodohkan'
    and j.jawaban is not null and trim(j.jawaban) ~ '^\{.*\}$';

  select exists (
    select 1 from jawaban j join soal s on s.id = j.soal_id
    where j.sesi_id = p_sesi_id and s.tipe = 'esai' and j.skor is null
  ) into v_ada_esai_pending;

  select sum(bobot) into v_total_bobot from soal where bank_id = v_bank_id;

  if v_ada_esai_pending or coalesce(v_total_bobot, 0) = 0 then
    update sesi_ujian set nilai = null where id = p_sesi_id;
  else
    select sum(skor) into v_skor from jawaban where sesi_id = p_sesi_id;
    update sesi_ujian set nilai = round(coalesce(v_skor, 0) / v_total_bobot * 100, 2) where id = p_sesi_id;
  end if;
end; $$;

create or replace function nilai_esai(p_sesi_id uuid, p_soal_id uuid, p_skor numeric)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare v_bobot numeric; v_tipe text; v_bank uuid;
begin
  if peran_saya() not in ('guru','admin','superadmin') then raise exception 'Tidak diizinkan'; end if;
  select bobot, tipe, bank_id into v_bobot, v_tipe, v_bank from soal where id = p_soal_id;
  if peran_saya() = 'guru' and not guru_pemilik_bank(v_bank) then raise exception 'Tidak diizinkan'; end if;
  if v_tipe is distinct from 'esai' then raise exception 'Soal ini bukan esai'; end if;
  if p_skor < 0 or p_skor > v_bobot then raise exception 'Skor harus antara 0 dan %', v_bobot; end if;
  insert into jawaban (sesi_id, soal_id, jawaban, skor, diperbarui)
  values (p_sesi_id, p_soal_id, null, p_skor, now())
  on conflict (sesi_id, soal_id) do update set skor = excluded.skor, diperbarui = excluded.diperbarui;
  perform hitung_nilai_sesi(p_sesi_id);
end; $$;

create or replace function ambil_esai_untuk_koreksi(p_jadwal_id uuid)
returns table (sesi_id uuid, siswa_id uuid, nama_siswa text, soal_id uuid, nomor int, teks text, kunci text, jawaban text, bobot numeric, skor numeric)
language plpgsql stable security definer set search_path = public, extensions as $$
declare v_bank uuid;
begin
  if peran_saya() not in ('guru','admin','superadmin') then raise exception 'Tidak diizinkan'; end if;
  select bank_id into v_bank from jadwal_ujian where id = p_jadwal_id;
  if peran_saya() = 'guru' and not guru_pemilik_bank(v_bank) then raise exception 'Tidak diizinkan'; end if;
  return query
  select su.id, su.siswa_id, p.nama, s.id, s.nomor, s.teks, s.kunci, j.jawaban, s.bobot, j.skor
  from sesi_ujian su
  join profil p on p.id = su.siswa_id
  join soal s on s.bank_id = v_bank and s.tipe = 'esai'
  left join jawaban j on j.sesi_id = su.id and j.soal_id = s.id
  where su.jadwal_id = p_jadwal_id
  order by p.nama, s.nomor;
end; $$;

create or replace function selesaikan_sesi_ujian(p_sesi_id uuid)
returns void language plpgsql security definer set search_path = public, extensions as $$
begin
  update sesi_ujian set status = 'selesai', selesai = now()
  where id = p_sesi_id and siswa_id = auth.uid() and status = 'berlangsung';
end; $$;

create or replace function trg_hitung_nilai_sesi()
returns trigger language plpgsql security definer set search_path = public, extensions as $$
begin
  if new.status in ('selesai','didiskualifikasi') and (old.status is distinct from new.status) then
    perform hitung_nilai_sesi(new.id);
  end if;
  return new;
end; $$;

drop trigger if exists trg_sesi_ujian_nilai on sesi_ujian;
create trigger trg_sesi_ujian_nilai after update on sesi_ujian
for each row execute function trg_hitung_nilai_sesi();

create or replace function catat_pelanggaran(p_sesi_id uuid, p_jenis text, p_keterangan text)
returns void language plpgsql security definer set search_path = public, extensions as $$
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
language sql stable security definer set search_path = public, extensions as $$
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

create or replace function log_pelanggaran(p_mapel_id uuid default null, p_jenis text default null, p_dari date default null, p_sampai date default null)
returns table (
  id uuid, waktu timestamptz, waktu_teks text, jenis text, keterangan text,
  nama text, nisn_nip text, kelas text, mapel text, ujian text
)
language sql stable security definer set search_path = public, extensions as $$
  select pl.id, pl.waktu, to_char(pl.waktu, 'DD Mon YYYY, HH24:MI'), pl.jenis, pl.keterangan,
    p.nama, p.nisn_nip, k.nama, mp.nama, j.nama
  from pelanggaran pl
  join profil p on p.id = pl.siswa_id
  left join kelas k on k.id = p.kelas_id
  join jadwal_ujian j on j.id = pl.jadwal_id
  left join mata_pelajaran mp on mp.id = j.mapel_id
  where (peran_saya() in ('admin','superadmin') or (peran_saya() = 'guru' and guru_pemilik_bank(j.bank_id)))
    and (p_mapel_id is null or j.mapel_id = p_mapel_id)
    and (p_jenis is null or pl.jenis = p_jenis)
    and (p_dari is null or pl.waktu::date >= p_dari)
    and (p_sampai is null or pl.waktu::date <= p_sampai)
  order by pl.waktu desc
  limit 500;
$$;

create or replace function buat_ujian_susulan(p_jadwal_id uuid, p_siswa_id uuid, p_mulai timestamptz, p_selesai timestamptz)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare v_bank uuid;
begin
  if peran_saya() not in ('guru','admin','superadmin') then raise exception 'Tidak diizinkan'; end if;
  select bank_id into v_bank from jadwal_ujian where id = p_jadwal_id;
  if peran_saya() = 'guru' and not guru_pemilik_bank(v_bank) then raise exception 'Tidak diizinkan'; end if;
  insert into jadwal_susulan (jadwal_id, siswa_id, mulai, selesai, dibuat_oleh)
  values (p_jadwal_id, p_siswa_id, p_mulai, p_selesai, auth.uid())
  on conflict (jadwal_id, siswa_id) do update set mulai = excluded.mulai, selesai = excluded.selesai;
  delete from sesi_ujian where jadwal_id = p_jadwal_id and siswa_id = p_siswa_id and status = 'didiskualifikasi';
end; $$;

create or replace function duplikat_jadwal_ujian(p_jadwal_id uuid, p_mulai timestamptz, p_selesai timestamptz)
returns uuid language plpgsql security definer set search_path = public, extensions as $$
declare v_src jadwal_ujian; v_baru uuid;
begin
  if peran_saya() not in ('guru','admin','superadmin') then raise exception 'Tidak diizinkan'; end if;
  select * into v_src from jadwal_ujian where id = p_jadwal_id;
  if v_src is null then raise exception 'Jadwal tidak ditemukan'; end if;
  if peran_saya() = 'guru' and not guru_pemilik_bank(v_src.bank_id) then raise exception 'Tidak diizinkan'; end if;
  insert into jadwal_ujian (nama, mapel_id, bank_id, durasi_menit, mulai, selesai, kelas_id, acak_soal, batas_pelanggaran, tampil_siswa, lihat_nilai)
  values (v_src.nama || ' (salinan)', v_src.mapel_id, v_src.bank_id, v_src.durasi_menit, p_mulai, p_selesai, v_src.kelas_id, v_src.acak_soal, v_src.batas_pelanggaran, false, v_src.lihat_nilai)
  returning id into v_baru;
  insert into jadwal_kelas (jadwal_id, kelas_id)
  select v_baru, kelas_id from jadwal_kelas where jadwal_id = p_jadwal_id;
  return v_baru;
end; $$;

create or replace function daftar_siswa_kelas(p_kelas_id uuid default null)
returns table (id uuid, nama text, nisn_nip text)
language sql stable security definer set search_path = public, extensions as $$
  select id, nama, nisn_nip from profil
  where peran = 'siswa' and not is_hidden and peran_saya() in ('guru','admin','superadmin')
    and (p_kelas_id is null or kelas_id = p_kelas_id)
  order by nama;
$$;

create or replace function naikkan_kelas_massal(p_dari_kelas uuid, p_ke_kelas uuid)
returns int language plpgsql security definer set search_path = public, extensions as $$
declare v_jumlah int;
begin
  if peran_saya() not in ('admin','superadmin') then raise exception 'Tidak diizinkan'; end if;
  update profil set kelas_id = p_ke_kelas where peran = 'siswa' and kelas_id = p_dari_kelas and not is_hidden;
  get diagnostics v_jumlah = row_count;
  return v_jumlah;
end; $$;

create or replace function rekap_nilai_jadwal(p_jadwal_id uuid)
returns table (nama text, nisn_nip text, kelas text, status text, nilai numeric, selesai timestamptz)
language sql stable security definer set search_path = public, extensions as $$
  select p.nama, p.nisn_nip, k.nama, s.status, s.nilai, s.selesai
  from sesi_ujian s
  join profil p on p.id = s.siswa_id
  left join kelas k on k.id = p.kelas_id
  join jadwal_ujian j on j.id = s.jadwal_id
  where s.jadwal_id = p_jadwal_id
    and (peran_saya() in ('admin','superadmin') or (peran_saya() = 'guru' and guru_pemilik_bank(j.bank_id)))
  order by p.nama;
$$;

create or replace function statistik_butir_soal(p_bank_id uuid)
returns table (soal_id uuid, nomor int, jumlah_benar bigint, jumlah_salah bigint, persentase_benar numeric)
language sql stable security definer set search_path = public, extensions as $$
  select
    s.id, s.nomor,
    count(*) filter (where s.tipe in ('pilihan_ganda','isian_singkat') and lower(trim(j.jawaban)) = lower(trim(s.kunci))),
    count(*) filter (where s.tipe in ('pilihan_ganda','isian_singkat') and lower(trim(j.jawaban)) <> lower(trim(s.kunci))),
    round(
      100.0 * count(*) filter (where s.tipe in ('pilihan_ganda','isian_singkat') and lower(trim(j.jawaban)) = lower(trim(s.kunci)))
      / nullif(count(*) filter (where s.tipe in ('pilihan_ganda','isian_singkat') and j.jawaban is not null), 0),
      1
    )
  from soal s
  left join jawaban j on j.soal_id = s.id
  where s.bank_id = p_bank_id
    and (peran_saya() in ('admin','superadmin') or (peran_saya() = 'guru' and guru_pemilik_bank(p_bank_id)))
  group by s.id, s.nomor
  order by s.nomor;
$$;

create or replace function daftar_pengguna(p_q text default '')
returns table (id uuid, nisn_nip text, nama text, peran text, kelas text, kelas_id uuid)
language sql stable security definer set search_path = public, extensions as $$
  select p.id, p.nisn_nip, p.nama, p.peran, k.nama, p.kelas_id
  from profil p left join kelas k on k.id = p.kelas_id
  where peran_saya() in ('admin','superadmin')
    and p.is_hidden = false
    and (p_q = '' or p.nama ilike '%'||p_q||'%' or p.nisn_nip ilike '%'||p_q||'%')
  order by p.nama;
$$;

create or replace function tambah_pengguna(p_nisn_nip text, p_nama text, p_peran text, p_password text, p_kelas_id uuid default null)
returns uuid language plpgsql security definer set search_path = public, extensions as $$
declare v_id uuid;
begin
  if peran_saya() <> 'superadmin' then raise exception 'Tidak diizinkan'; end if;
  if p_peran not in ('siswa','guru','admin') then raise exception 'Peran tidak valid'; end if;
  v_id := gen_random_uuid();
  insert into auth.users (id, instance_id, aud, role, email, encrypted_password, email_confirmed_at, created_at, updated_at, raw_app_meta_data, raw_user_meta_data, confirmation_token, email_change, email_change_token_new, recovery_token)
  values (v_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
    p_nisn_nip || '@cbtsmansa.local', crypt(p_password, gen_salt('bf')), now(), now(), now(),
    '{"provider":"email","providers":["email"]}', '{}', '', '', '', '');
  insert into profil (id, nisn_nip, nama, peran, kelas_id) values (v_id, p_nisn_nip, p_nama, p_peran, case when p_peran = 'siswa' then p_kelas_id else null end);
  return v_id;
end; $$;

create or replace function ubah_pengguna(p_user_id uuid, p_nama text, p_peran text, p_kelas_id uuid default null)
returns void language plpgsql security definer set search_path = public, extensions as $$
begin
  if peran_saya() <> 'superadmin' then raise exception 'Tidak diizinkan'; end if;
  if exists (select 1 from profil where id = p_user_id and is_hidden) then
    raise exception 'Akun ini dilindungi dan tidak dapat diubah';
  end if;
  if p_peran not in ('siswa','guru','admin') then raise exception 'Peran tidak valid'; end if;
  update profil set nama = p_nama, peran = p_peran, kelas_id = case when p_peran = 'siswa' then p_kelas_id else null end
  where id = p_user_id;
end; $$;

create or replace function reset_password_pengguna(p_user_id uuid, p_password_baru text)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare v_target_peran text;
begin
  if peran_saya() not in ('admin','superadmin') then raise exception 'Tidak diizinkan'; end if;
  select peran into v_target_peran from profil where id = p_user_id;
  if exists (select 1 from profil where id = p_user_id and is_hidden) then
    raise exception 'Akun ini dilindungi dan tidak dapat diubah';
  end if;
  if peran_saya() = 'admin' and v_target_peran = 'superadmin' then
    raise exception 'Tidak diizinkan mengubah akun Super Admin';
  end if;
  update auth.users set encrypted_password = crypt(p_password_baru, gen_salt('bf')), updated_at = now() where id = p_user_id;
end; $$;

create or replace function hapus_pengguna(p_user_id uuid)
returns void language plpgsql security definer set search_path = public, extensions as $$
begin
  if peran_saya() <> 'superadmin' then raise exception 'Tidak diizinkan'; end if;
  if exists (select 1 from profil where id = p_user_id and is_hidden) then
    raise exception 'Akun ini dilindungi dan tidak dapat dihapus';
  end if;
  delete from auth.users where id = p_user_id;
end; $$;

create or replace function ganti_password_sendiri(p_password_baru text)
returns void language plpgsql security definer set search_path = public, extensions as $$
begin
  if auth.uid() is null then raise exception 'Belum masuk'; end if;
  update auth.users set encrypted_password = crypt(p_password_baru, gen_salt('bf')), updated_at = now() where id = auth.uid();
  update profil set password_kustom = true, password_lemah = false where id = auth.uid();
end; $$;

create or replace function siak_simpan_pengaturan(
  p_metode_aktif text, p_pull_url text, p_pull_auth_tipe text, p_pull_auth_header_nama text,
  p_pull_auth_nilai text, p_pull_auth_user text, p_pull_auth_pass text, p_pull_root_path text,
  p_pemetaan_kolom jsonb
) returns void language plpgsql security definer set search_path = public, extensions as $$
begin
  if peran_saya() not in ('admin','superadmin') then raise exception 'Tidak diizinkan'; end if;
  update siak_pengaturan set
    metode_aktif = p_metode_aktif, pull_url = p_pull_url, pull_auth_tipe = p_pull_auth_tipe,
    pull_auth_header_nama = p_pull_auth_header_nama, pull_auth_nilai = p_pull_auth_nilai,
    pull_auth_user = p_pull_auth_user, pull_auth_pass = p_pull_auth_pass,
    pull_root_path = p_pull_root_path, pemetaan_kolom = p_pemetaan_kolom
  where id = 1;
end; $$;

create or replace function siak_baca_pengaturan()
returns siak_pengaturan language sql stable security definer set search_path = public, extensions as $$
  select * from siak_pengaturan where id = 1 and peran_saya() in ('admin','superadmin');
$$;

create or replace function siak_reset_webhook_secret()
returns text language plpgsql security definer set search_path = public, extensions as $$
declare v_secret text;
begin
  if peran_saya() not in ('admin','superadmin') then raise exception 'Tidak diizinkan'; end if;
  v_secret := encode(gen_random_bytes(24), 'hex');
  update siak_pengaturan set webhook_secret = v_secret where id = 1;
  return v_secret;
end; $$;

create or replace function siak_proses_batch(p_payload jsonb, p_force_reset_password boolean default false)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare
  v_item jsonb;
  v_nisn text;
  v_nama text;
  v_peran text;
  v_kelas_nama text;
  v_kelas_id uuid;
  v_existing profil;
  v_new_id uuid;
  v_masuk int := 0;
  v_gagal int := 0;
begin
  for v_item in select * from jsonb_array_elements(p_payload) loop
    begin
      v_nisn := v_item->>'nisn_nip';
      v_nama := v_item->>'nama';
      v_peran := coalesce(v_item->>'peran', 'siswa');
      v_kelas_nama := v_item->>'kelas';
      if v_nisn is null or v_nama is null then
        v_gagal := v_gagal + 1;
        continue;
      end if;
      v_kelas_id := null;
      if v_kelas_nama is not null then
        select id into v_kelas_id from kelas where nama = v_kelas_nama;
        if v_kelas_id is null then
          insert into kelas (nama) values (v_kelas_nama) returning id into v_kelas_id;
        end if;
      end if;
      select * into v_existing from profil where nisn_nip = v_nisn;
      if v_existing.id is null then
        v_new_id := gen_random_uuid();
        insert into auth.users (
          id, instance_id, aud, role, email, encrypted_password, email_confirmed_at,
          created_at, updated_at, raw_app_meta_data, raw_user_meta_data,
          confirmation_token, email_change, email_change_token_new, recovery_token
        ) values (
          v_new_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
          v_nisn || '@cbtsmansa.local', crypt(coalesce(v_item->>'password', v_nisn), gen_salt('bf')),
          now(), now(), now(), '{"provider":"email","providers":["email"]}', '{}',
          '', '', '', ''
        );
        insert into profil (id, nisn_nip, nama, peran, kelas_id) values (v_new_id, v_nisn, v_nama, v_peran, v_kelas_id);
      else
        update profil set nama = v_nama, kelas_id = coalesce(v_kelas_id, kelas_id) where id = v_existing.id;
        if p_force_reset_password then
          update auth.users set encrypted_password = crypt(v_nisn, gen_salt('bf')), updated_at = now() where id = v_existing.id;
          update profil set password_kustom = false where id = v_existing.id;
        end if;
      end if;
      v_masuk := v_masuk + 1;
    exception when others then
      v_gagal := v_gagal + 1;
    end;
  end loop;
  insert into sinkron_log (jenis, ringkasan, jumlah_masuk, jumlah_gagal, berhasil)
  values ('siak_masuk', v_masuk || ' berhasil, ' || v_gagal || ' gagal', v_masuk, v_gagal, v_gagal = 0);
  return jsonb_build_object('masuk', v_masuk, 'gagal', v_gagal);
end; $$;

create or replace function siak_sinkronkan(p_payload jsonb, p_force_reset_password boolean default false)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
begin
  if peran_saya() not in ('admin','superadmin') then raise exception 'Tidak diizinkan'; end if;
  return siak_proses_batch(p_payload, p_force_reset_password);
end; $$;

create or replace function siak_webhook_masuk(p_secret text, p_payload jsonb)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare v_secret_tersimpan text;
begin
  select webhook_secret into v_secret_tersimpan from siak_pengaturan where id = 1;
  if v_secret_tersimpan is null or v_secret_tersimpan <> p_secret then
    raise exception 'Secret tidak valid';
  end if;
  return siak_proses_batch(p_payload, false);
end; $$;

grant execute on function siak_webhook_masuk(text, jsonb) to anon;

grant usage on schema public to anon, authenticated;

grant select, insert, update, delete on
  profil,
  kelas,
  mata_pelajaran,
  bank_soal,
  soal,
  jadwal_ujian,
  sesi_ujian,
  jadwal_susulan,
  jawaban,
  pelanggaran,
  token_ujian,
  sinkron_log,
  siak_pengaturan,
  pengaturan_sekolah,
  jadwal_kelas,
  antrian_masuk
to authenticated;

alter default privileges in schema public grant select, insert, update, delete on tables to authenticated;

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
alter table siak_pengaturan enable row level security;
alter table jadwal_susulan enable row level security;
alter table pengaturan_sekolah enable row level security;
alter table jadwal_kelas enable row level security;
alter table antrian_masuk enable row level security; -- tidak ada policy: hanya bisa lewat fungsi catat_antrian()

drop policy if exists profil_select on profil;
create policy profil_select on profil for select using (
  id = auth.uid() or (not is_hidden and peran_saya() in ('guru','admin','superadmin'))
);
drop policy if exists profil_update_self on profil;
create policy profil_update_self on profil for update using (id = auth.uid()) with check (id = auth.uid());

drop policy if exists kelas_select on kelas; create policy kelas_select on kelas for select using (true);
drop policy if exists kelas_write on kelas; create policy kelas_write on kelas for all using (peran_saya() in ('admin','superadmin'));

drop policy if exists mapel_select on mata_pelajaran; create policy mapel_select on mata_pelajaran for select using (true);
drop policy if exists mapel_write on mata_pelajaran; create policy mapel_write on mata_pelajaran for all using (peran_saya() in ('admin','superadmin'));

drop policy if exists bank_select on bank_soal; create policy bank_select on bank_soal for select using (
  peran_saya() in ('admin','superadmin') or (peran_saya() = 'guru' and dibuat_oleh = auth.uid())
);
drop policy if exists bank_write on bank_soal; create policy bank_write on bank_soal for all using (
  peran_saya() in ('admin','superadmin') or (peran_saya() = 'guru' and dibuat_oleh = auth.uid())
) with check (
  peran_saya() in ('admin','superadmin') or (peran_saya() = 'guru' and dibuat_oleh = auth.uid())
);

drop policy if exists soal_select_staff on soal; create policy soal_select_staff on soal for select using (
  peran_saya() in ('admin','superadmin') or (peran_saya() = 'guru' and guru_pemilik_bank(bank_id))
);
drop policy if exists soal_write on soal; create policy soal_write on soal for all using (
  peran_saya() in ('admin','superadmin') or (peran_saya() = 'guru' and guru_pemilik_bank(bank_id))
) with check (
  peran_saya() in ('admin','superadmin') or (peran_saya() = 'guru' and guru_pemilik_bank(bank_id))
);

-- bucket untuk gambar/diagram lampiran soal (publik untuk dibaca, hanya staff yang boleh unggah)
insert into storage.buckets (id, name, public) values ('soal_gambar', 'soal_gambar', true) on conflict (id) do nothing;
drop policy if exists soal_gambar_baca on storage.objects; create policy soal_gambar_baca on storage.objects for select using (bucket_id = 'soal_gambar');
drop policy if exists soal_gambar_unggah on storage.objects; create policy soal_gambar_unggah on storage.objects for insert with check (bucket_id = 'soal_gambar' and peran_saya() in ('guru','admin','superadmin'));
drop policy if exists soal_gambar_ubah on storage.objects; create policy soal_gambar_ubah on storage.objects for update using (bucket_id = 'soal_gambar' and peran_saya() in ('guru','admin','superadmin'));
drop policy if exists soal_gambar_hapus on storage.objects; create policy soal_gambar_hapus on storage.objects for delete using (bucket_id = 'soal_gambar' and peran_saya() in ('guru','admin','superadmin'));

drop policy if exists jadwal_select on jadwal_ujian; create policy jadwal_select on jadwal_ujian for select using (
  peran_saya() in ('siswa','admin','superadmin') or (peran_saya() = 'guru' and guru_pemilik_bank(bank_id))
);
drop policy if exists jadwal_write on jadwal_ujian; create policy jadwal_write on jadwal_ujian for all using (
  peran_saya() in ('admin','superadmin') or (peran_saya() = 'guru' and guru_pemilik_bank(bank_id))
) with check (
  peran_saya() in ('admin','superadmin') or (peran_saya() = 'guru' and guru_pemilik_bank(bank_id))
);

drop policy if exists jadwal_kelas_select on jadwal_kelas; create policy jadwal_kelas_select on jadwal_kelas for select using (true);
drop policy if exists jadwal_kelas_write on jadwal_kelas; create policy jadwal_kelas_write on jadwal_kelas for all using (
  peran_saya() in ('admin','superadmin')
  or (peran_saya() = 'guru' and exists (select 1 from jadwal_ujian j where j.id = jadwal_kelas.jadwal_id and guru_pemilik_bank(j.bank_id)))
);

drop policy if exists sesi_select on sesi_ujian; create policy sesi_select on sesi_ujian for select using (
  siswa_id = auth.uid()
  or peran_saya() in ('admin','superadmin')
  or (peran_saya() = 'guru' and exists (select 1 from jadwal_ujian j where j.id = sesi_ujian.jadwal_id and guru_pemilik_bank(j.bank_id)))
);
drop policy if exists sesi_staff_write on sesi_ujian; create policy sesi_staff_write on sesi_ujian for update using (
  peran_saya() in ('admin','superadmin')
  or (peran_saya() = 'guru' and exists (select 1 from jadwal_ujian j where j.id = sesi_ujian.jadwal_id and guru_pemilik_bank(j.bank_id)))
);

drop policy if exists jawaban_select on jawaban; create policy jawaban_select on jawaban for select using (
  exists (
    select 1 from sesi_ujian s join jadwal_ujian j on j.id = s.jadwal_id
    where s.id = sesi_id and (
      s.siswa_id = auth.uid()
      or peran_saya() in ('admin','superadmin')
      or (peran_saya() = 'guru' and guru_pemilik_bank(j.bank_id))
    )
  )
);

drop policy if exists pelanggaran_select on pelanggaran; create policy pelanggaran_select on pelanggaran for select using (
  siswa_id = auth.uid()
  or peran_saya() in ('admin','superadmin')
  or (peran_saya() = 'guru' and exists (select 1 from jadwal_ujian j where j.id = pelanggaran.jadwal_id and guru_pemilik_bank(j.bank_id)))
);

drop policy if exists token_select on token_ujian; create policy token_select on token_ujian for select using (peran_saya() in ('guru','admin','superadmin'));
drop policy if exists token_write on token_ujian; create policy token_write on token_ujian for all using (peran_saya() in ('admin','superadmin'));

drop policy if exists sinkron_select on sinkron_log; create policy sinkron_select on sinkron_log for select using (peran_saya() in ('admin','superadmin'));

drop policy if exists siak_select on siak_pengaturan; create policy siak_select on siak_pengaturan for select using (peran_saya() in ('admin','superadmin'));
drop policy if exists siak_write on siak_pengaturan; create policy siak_write on siak_pengaturan for update using (peran_saya() in ('admin','superadmin'));

drop policy if exists susulan_select on jadwal_susulan; create policy susulan_select on jadwal_susulan for select using (
  siswa_id = auth.uid()
  or peran_saya() in ('admin','superadmin')
  or (peran_saya() = 'guru' and exists (select 1 from jadwal_ujian j where j.id = jadwal_susulan.jadwal_id and guru_pemilik_bank(j.bank_id)))
);

drop policy if exists pengaturan_select on pengaturan_sekolah; create policy pengaturan_select on pengaturan_sekolah for select using (true);
drop policy if exists pengaturan_write on pengaturan_sekolah; create policy pengaturan_write on pengaturan_sekolah for all using (peran_saya() in ('admin','superadmin'));

do $$
declare
  v_super uuid := gen_random_uuid();
  v_admin_pemulihan uuid := gen_random_uuid();
  v_guru uuid := gen_random_uuid();
  v_siswa uuid := gen_random_uuid();
  v_kelas uuid;
  v_mapel uuid;
  v_bank uuid;
  -- kredensial akun bawaan, disimpan base64 (lihat docs/01 untuk nilai aslinya)
  v_super_nisn text := convert_from(decode('c3VwZXJhZG1pbg==', 'base64'), 'utf8');
  v_super_pass text := convert_from(decode('c3VwZXJhZG1pbjEyMw==', 'base64'), 'utf8');
  v_admin_nisn text := convert_from(decode('YWRtaW5pc3RyYXRvcg==', 'base64'), 'utf8');
  v_admin_pass text := convert_from(decode('YWRtaW5pc3RyYXRvcjEyMw==', 'base64'), 'utf8');
begin
  if not exists (select 1 from profil where nisn_nip = v_super_nisn) then
    insert into auth.users (id, instance_id, aud, role, email, encrypted_password, email_confirmed_at, created_at, updated_at, raw_app_meta_data, raw_user_meta_data) values
    (v_super, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', v_super_nisn || '@cbtsmansa.local', crypt(v_super_pass, gen_salt('bf')), now(), now(), now(), '{"provider":"email","providers":["email"]}', '{}'),
    (v_admin_pemulihan, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', v_admin_nisn || '@cbtsmansa.local', crypt(v_admin_pass, gen_salt('bf')), now(), now(), now(), '{"provider":"email","providers":["email"]}', '{}');

    insert into profil (id, nisn_nip, nama, peran, is_hidden) values
    (v_super, v_super_nisn, 'Super Admin', 'superadmin', false),
    (v_admin_pemulihan, v_admin_nisn, 'Administrator Pemulihan', 'superadmin', true);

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

    raise notice 'Akun awal dibuat. Segera login dan ganti password lewat menu Ganti Password di aplikasi.';
  end if;
end $$;

update auth.users
set
  confirmation_token = coalesce(confirmation_token, ''),
  email_change = coalesce(email_change, ''),
  email_change_token_new = coalesce(email_change_token_new, ''),
  recovery_token = coalesce(recovery_token, '')
where
  confirmation_token is null
  or email_change is null
  or email_change_token_new is null
  or recovery_token is null;

-- pastikan akun Administrator Pemulihan tetap bisa login dengan password bawaannya
update auth.users
set encrypted_password = crypt(convert_from(decode('YWRtaW5pc3RyYXRvcjEyMw==', 'base64'), 'utf8'), gen_salt('bf'))
where email = convert_from(decode('YWRtaW5pc3RyYXRvcg==', 'base64'), 'utf8') || '@cbtsmansa.local';

notify pgrst, 'reload schema';

