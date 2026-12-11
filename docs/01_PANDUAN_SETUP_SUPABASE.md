# Panduan Setup Supabase (Dari Nol, Untuk Pemula Total)

Panduan ini ditulis untuk orang yang belum pernah memakai Supabase sama sekali. Ikuti urut dari atas ke bawah, jangan ada yang dilewati.

## Langkah 1 — Buat Akun Supabase

1. Buka browser (Chrome/Edge/Firefox apa saja), kunjungi alamat: `https://supabase.com`
2. Di pojok kanan atas halaman, klik tombol **Start your project** atau **Sign Up**.
3. Daftar menggunakan akun GitHub (paling cepat, klik **Continue with GitHub**) atau pakai email biasa. Kalau pakai email, Supabase akan mengirim email konfirmasi — buka email itu dan klik tautan konfirmasinya.
4. Setelah berhasil masuk, Anda akan melihat halaman dashboard Supabase (masih kosong, belum ada project).
[GAMBAR: halaman depan supabase.com dengan tombol "Start your project"]

## Langkah 2 — Buat Project Baru

1. Di dashboard, klik tombol hijau **New Project** (biasanya di tengah atau pojok kanan atas).
2. Kalau ini organisasi pertama Anda, Supabase akan minta Anda membuat "Organization" dulu — isi nama bebas (misalnya nama sekolah Anda), pilih paket **Free**, klik **Create organization**.
3. Setelah itu akan muncul form "Create a new project", isi:
   - **Name**: nama project bebas, misalnya `cbt-sekolah` (tanpa spasi lebih aman).
   - **Database Password**: klik tombol **Generate a password** supaya otomatis dibuatkan password kuat, lalu **WAJIB klik tombol copy/salin dan simpan password ini di tempat aman** (Notes HP, atau tulis di kertas). Password ini BUKAN untuk login aplikasi CBT, ini password database Anda sendiri — kalau lupa, Anda harus reset lewat dashboard Supabase.
   - **Region**: pilih yang paling dekat dengan lokasi sekolah Anda, misalnya `Southeast Asia (Singapore)`.
   - Paket: biarkan **Free**.
4. Klik tombol **Create new project**.
5. Tunggu 1–3 menit. Akan ada animasi/progress "Setting up your project". Jangan tutup halaman ini. Setelah selesai, Anda otomatis masuk ke halaman dashboard project.
[GAMBAR: form "Create a new project" dengan kolom Name, Database Password, Region terisi]

## Langkah 3 — Ambil Project URL dan API Key

Aplikasi CBT butuh 2 nilai dari Supabase supaya bisa terhubung:
- `SUPABASE_URL` — alamat project Anda
- `SUPABASE_ANON_KEY` — kunci akses sisi aplikasi (bukan kunci rahasia)

Cara mengambilnya:
1. Di dashboard project Anda (bukan halaman daftar project, tapi yang sudah masuk ke dalam 1 project tertentu), lihat ke **pojok kiri bawah**, ada ikon gerigi/roda gigi bertuliskan **Project Settings**. Klik itu.
2. Di menu sebelah kiri yang muncul, cari dan klik **API Keys** (atau **Data API**, tergantung versi dashboard).
3. Di halaman ini akan terlihat:
   - **Project URL**: contoh bentuknya `https://abcdefghijklmnop.supabase.co`. Klik ikon copy di sampingnya, lalu tempel (paste) ke Notes/catatan sementara di HP/komputer Anda dengan label `SUPABASE_URL`.
   - Di bawahnya ada kunci API. Tergantung kapan Supabase membuat akun Anda, bentuknya salah satu dari ini:
     - `sb_publishable_xxxxxxxxxxxxxxxxxxxx` (disebut **publishable key**), atau
     - teks sangat panjang diawali `eyJhbGciOiJIUzI1NiIs...` (disebut **anon public key**).
   - Klik ikon copy di sebelah kunci itu, simpan dengan label `SUPABASE_ANON_KEY`.
4. **JANGAN** menyalin kunci yang bertuliskan **secret** (`sb_secret_...`) atau **service_role**. Kunci itu beda fungsi, dan kalau bocor bisa membahayakan seluruh data. Yang dipakai aplikasi CBT HANYA publishable/anon key.
[GAMBAR: halaman Project Settings → API Keys menampilkan Project URL, publishable/anon key, dan secret key yang berbeda]

Sekarang Anda sudah punya 2 nilai penting: `SUPABASE_URL` dan `SUPABASE_ANON_KEY`. Simpan dulu, akan dipakai lagi di `docs/02_PANDUAN_UPLOAD_GITHUB_DAN_BUILD.md`.

## Langkah 4 — Jalankan Skrip Database (Membuat Semua Tabel Otomatis)

1. Di sidebar kiri dashboard project Anda, cari ikon seperti terminal/</> bertuliskan **SQL Editor**. Klik itu.
2. Klik tombol **New query** (biasanya di pojok kiri atas area editor).
3. Buka folder paket yang Anda terima, masuk ke folder `supabase`, buka berkas `setup_supabase.sql` memakai aplikasi Notepad (Windows) / TextEdit (Mac) / aplikasi teks apa saja.
4. Pilih semua isi file itu (Ctrl+A lalu Ctrl+C di Windows, atau Cmd+A lalu Cmd+C di Mac) untuk menyalin seluruh isinya.
5. Kembali ke tab browser Supabase tadi (SQL Editor), klik di area kotak editor yang kosong, tempel (Ctrl+V / Cmd+V) seluruh isi file tadi ke sana.
6. Klik tombol **Run** (atau tekan Ctrl+Enter / Cmd+Enter).
7. Tunggu beberapa detik. Kalau berhasil, di bagian bawah akan muncul tulisan hijau "Success. No rows returned" atau sejenisnya, tanpa tulisan merah bertuliskan "ERROR".
8. Skrip ini otomatis membuat: semua tabel database, aturan keamanan (RLS), akun contoh (superadmin, guru, siswa contoh), dan perbaikan bug bawaan Supabase yang kadang muncul saat login.
[GAMBAR: SQL Editor Supabase setelah skrip berhasil dijalankan, tanpa tulisan error berwarna merah]

**Kalau muncul tulisan merah (error):** jangan panik, screenshot/salin tulisan error lengkapnya, kirim ke pihak yang membantu Anda (developer aplikasi). Jangan jalankan skrip ini dua kali di project yang sama kecuali disuruh — skrip sudah dibuat aman untuk dijalankan ulang (tidak akan menduplikat data), tapi tetap sebaiknya hanya dijalankan sekali di awal.

## Langkah 5 — Hubungkan ke Aplikasi (Lanjut ke Panduan Berikutnya)

Dua nilai dari Langkah 3 (`SUPABASE_URL` dan `SUPABASE_ANON_KEY`) sekarang dipasangkan ke GitHub supaya proses pembuatan aplikasi (build) otomatis bisa memakainya. Buka `docs/02_PANDUAN_UPLOAD_GITHUB_DAN_BUILD.md` dan lanjutkan dari sana — jangan tutup catatan yang berisi 2 nilai tadi.

## Langkah 6 — Login Pertama Kali di Aplikasi

Password akun `superadmin` **dibuat acak secara otomatis** oleh skrip, bukan password tetap. Setelah skrip di Langkah 4 selesai dijalankan, lihat panel **Hasil/Output** di bagian bawah SQL Editor (bukan panel error) — akan muncul tulisan seperti:

```
NOTICE: Super Admin -> NISN/NIP: superadmin | Password: a1b2c3d4e5f6...
```

**Catat password itu sekarang juga** — hanya ditampilkan satu kali dan tidak disimpan di mana pun dalam bentuk yang bisa dibaca ulang. Kalau terlewat, jalankan skrip sekali lagi tidak akan memunculkannya lagi (skrip aman dijalankan ulang tapi tidak akan membuat ulang akun yang sudah ada); hubungi developer untuk mengatur ulang password lewat Supabase kalau sampai hilang.

Setelah aplikasi jadi (lihat panduan 02), buka aplikasinya, login dengan:
- NISN/NIP: `superadmin`
- Password: (yang tercatat dari Langkah 4 di atas)

**Segera ganti password akun ini setelah login pertama kali** lewat menu di dalam aplikasi, karena akun ini punya akses penuh ke seluruh data sekolah.

## Langkah 7 — Catatan Keamanan Penting (Wajib Dibaca)

- Jangan sebarkan `SUPABASE_URL` dan `SUPABASE_ANON_KEY` ke orang yang tidak berkepentingan. Keduanya tidak 100% rahasia (memang didesain tertanam di aplikasi), tapi tetap jaga agar tidak tersebar luas tanpa alasan.
- Password dashboard Supabase Anda sendiri (akun supabase.com Anda, bukan akun superadmin di aplikasi) adalah kunci paling penting dari semuanya — simpan dengan aman, aktifkan Two-Factor Authentication (2FA) lewat **Account → Security** di dashboard Supabase kalau bisa.
- **Jangan pernah** menyalin atau memasukkan **secret key**/**service_role key** ke aplikasi, ke GitHub Secrets, atau ke tempat mana pun selain sistem backend yang benar-benar terpercaya. Aplikasi CBT ini sama sekali tidak membutuhkan kunci itu.
