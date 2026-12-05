# Panduan Setup Supabase — CBTSmansa

## 1. Buat Proyek Supabase
1. Masuk ke https://supabase.com, buat organisasi lalu "New Project".
2. Catat **Project URL** dan **anon public key** (Settings → API) — dua nilai ini dipakai di langkah 3.
[GAMBAR: halaman Settings → API Supabase menampilkan Project URL dan anon key]

## 2. Jalankan Skrip Database
1. Buka menu **SQL Editor** di dashboard Supabase.
2. Buka berkas `supabase/setup_supabase.sql` dari paket ini, salin seluruh isinya.
3. Tempel ke SQL Editor, klik **Run**.
4. Skrip ini otomatis membuat seluruh tabel, RPC, kebijakan keamanan (RLS), dan akun contoh.
[GAMBAR: SQL Editor Supabase setelah skrip berhasil dijalankan tanpa galat]

## 3. Hubungkan Aplikasi ke Supabase
Saat build lewat GitHub Actions, isi dua rahasia (Secrets) berikut di repo:
- `SUPABASE_URL` — Project URL dari langkah 1.
- `SUPABASE_ANON_KEY` — anon public key dari langkah 1.

Lihat `docs/02_PANDUAN_UPLOAD_GITHUB_DAN_BUILD.md` untuk cara mengisi Secrets.

## 4. Login Awal
Setelah build jadi, login dengan akun bawaan:
- NISN/NIP: `superadmin`
- Password: `superadmin123`

**Segera ganti password akun ini setelah login pertama kali**, karena akun ini memiliki akses penuh ke seluruh data sekolah.

## 5. Catatan Keamanan
- Jangan membagikan anon key dan Project URL ke pihak yang tidak berwenang; walau anon key bukan rahasia mutlak, kombinasikan dengan kebijakan RLS yang sudah dibuat skrip agar data tetap aman.
- Password Supabase dashboard Anda sendiri (bukan akun superadmin aplikasi) adalah kunci utama seluruh data — simpan dengan aman dan aktifkan autentikasi dua faktor.
