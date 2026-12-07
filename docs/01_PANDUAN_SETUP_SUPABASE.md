# Panduan Setup Supabase

## 1. Buat Proyek Supabase
1. Masuk ke https://supabase.com, buat akun/organisasi lalu klik **New Project**.
2. Pilih nama proyek, password database, dan region (pilih yang terdekat, misalnya Singapore), lalu klik **Create new project**.
3. Tunggu beberapa menit sampai status proyek berubah menjadi aktif.

## 2. Ambil Project URL dan API Key (dua "secret" yang dibutuhkan)
Aplikasi butuh dua nilai ini untuk bisa terhubung ke database:
- `SUPABASE_URL` — alamat proyek Anda.
- `SUPABASE_ANON_KEY` — kunci publik sisi klien.

Cara mengambilnya:
1. Buka proyek Supabase Anda, klik tombol **Connect** di bagian atas dashboard (atau menu **Project Settings → API Keys** di sidebar kiri bawah).
2. Di jendela/laman tersebut akan tampil:
   - **Project URL**, formatnya `https://xxxxxxxxxxxx.supabase.co`. Salin nilai ini untuk `SUPABASE_URL`.
   - Kunci sisi klien. Dashboard Supabase saat ini menampilkan salah satu dari dua bentuk berikut tergantung kapan proyek dibuat:
     - **publishable key** (bentuk baru, format `sb_publishable_...`), atau
     - **anon / public key** (bentuk lama, berupa teks panjang diawali `eyJ...`).
   - Keduanya sama-sama bisa dipakai untuk `SUPABASE_ANON_KEY`. Salin salah satu yang tersedia di proyek Anda.
[GAMBAR: laman Project Settings → API Keys menampilkan Project URL dan publishable/anon key]

**Peringatan keamanan wajib dibaca:** proyek Supabase juga punya **secret key** (bentuk baru, `sb_secret_...`) atau **service_role key** (bentuk lama). Kunci ini memiliki akses penuh ke database dan melewati seluruh kebijakan keamanan (RLS). **Jangan pernah** menyalin atau memasukkan secret/service_role key ke aplikasi, ke GitHub Secrets, atau ke tempat mana pun selain server backend yang terpercaya. Aplikasi CBT ini hanya membutuhkan publishable/anon key.

## 3. Jalankan Skrip Database
1. Di dashboard Supabase, buka menu **SQL Editor**.
2. Buka berkas `supabase/setup_supabase.sql` dari paket ini, salin seluruh isinya.
3. Tempel ke SQL Editor, klik **Run**.
4. Skrip ini otomatis membuat seluruh tabel, RPC, kebijakan keamanan (RLS), dan akun contoh.
[GAMBAR: SQL Editor Supabase setelah skrip berhasil dijalankan tanpa galat]

## 4. Hubungkan Aplikasi ke Supabase
Dua nilai dari langkah 2 (`SUPABASE_URL` dan `SUPABASE_ANON_KEY`) dipasang sebagai Secrets di GitHub supaya proses build otomatis bisa memakainya. Lihat `docs/02_PANDUAN_UPLOAD_GITHUB_DAN_BUILD.md` untuk langkah lengkapnya.

## 5. Login Awal
Setelah build jadi, login dengan akun bawaan:
- NISN/NIP: `superadmin`
- Password: `superadmin123`

**Segera ganti password akun ini setelah login pertama kali**, karena akun ini memiliki akses penuh ke seluruh data sekolah.

## 6. Catatan Keamanan
- Jangan membagikan publishable/anon key dan Project URL ke pihak yang tidak berwenang; walau kunci ini bukan rahasia mutlak, kombinasikan dengan kebijakan RLS yang sudah dibuat skrip agar data tetap aman.
- Password Supabase dashboard Anda sendiri (bukan akun superadmin aplikasi) adalah kunci utama seluruh data — simpan dengan aman dan aktifkan autentikasi dua faktor.
- Jangan pernah menyimpan secret key/service_role key di kode aplikasi, GitHub Secrets untuk build klien, atau tempat lain yang bisa diakses pengguna biasa.
