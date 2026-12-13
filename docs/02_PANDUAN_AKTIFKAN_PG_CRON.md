# Panduan Aktifkan Rotasi Token Otomatis (pg_cron) — Opsional

Panduan ini untuk mengaktifkan fitur **rotasi token ujian otomatis tiap 30 menit**. Ini OPSIONAL: tanpa langkah ini, menu Token Ujian tetap berfungsi normal (buka/tutup/ganti token manual), hanya saja kode tidak berganti sendiri — harus ditekan tombol **Ganti Token** manual kalau mau diganti.

Kalau Anda tidak butuh rotasi otomatis, lewati panduan ini, langsung ke `docs/03_PANDUAN_UPLOAD_GITHUB_DAN_BUILD.md`.

## Kenapa Perlu Ini

Supabase punya ekstensi bawaan bernama **pg_cron** yang bisa menjalankan perintah database terjadwal (mis. "tiap menit, cek apakah token sudah berumur 30 menit, kalau iya buat token baru"). Ekstensi ini sudah disiapkan oleh skrip `setup_supabase.sql`, tapi harus **diaktifkan manual sekali** lewat dashboard Supabase — tidak bisa diaktifkan otomatis lewat skrip SQL biasa.

## Langkah 1 — Aktifkan Ekstensi pg_cron

1. Buka project Supabase Anda, di sidebar kiri cari menu **Database**.
2. Klik sub-menu **Extensions**.
3. Di kotak pencarian, ketik `pg_cron`.
4. Klik toggle di samping `pg_cron` sampai berwarna aktif (hijau/biru, tergantung tema).
5. Kalau muncul dialog konfirmasi, klik **Enable** / **Confirm**.
[GAMBAR: halaman Database → Extensions dengan pg_cron dalam keadaan aktif]

## Langkah 2 — Jalankan Ulang Skrip Database

Setelah ekstensi aktif, skrip `setup_supabase.sql` perlu dijalankan ulang supaya baris penjadwalan tugasnya berhasil dipasang (sebelumnya dilewati karena ekstensinya belum ada):

1. Di sidebar kiri, klik **SQL Editor** → **New query**.
2. Buka lagi berkas `setup_supabase.sql` dari paket Anda, salin semua isinya, tempel ke editor.
3. Klik **Run**. Aman dijalankan ulang kapan saja, tidak akan menduplikat data.

## Langkah 3 — Cek di Aplikasi

1. Login sebagai admin/superadmin di aplikasi, buka menu **Token Ujian**.
2. Buka token (atau kalau sudah aktif, cukup refresh halamannya).
3. Kalau pg_cron sudah aktif dan skrip sudah dijalankan ulang, akan muncul tulisan **"Rotasi otomatis aktif"** di halaman itu.
4. Kalau masih muncul tulisan **"Rotasi otomatis belum aktif (pg_cron belum diaktifkan)"**, ulangi Langkah 1 dan 2, pastikan toggle pg_cron benar-benar aktif lalu skrip SQL dijalankan ulang.

## Cara Kerja Rotasi (Supaya Tidak Bingung)

- Rotasi hanya jalan **selagi token sedang dibuka**. Begitu admin menekan **Tutup Token**, rotasi otomatis berhenti.
- Tiap 30 menit sejak token terakhir dibuat/diganti, sistem otomatis membuat kode baru dan menonaktifkan kode lama.
- **Siswa yang sudah terlanjur masuk ujian dengan kode lama TIDAK terganggu** — mereka tetap bisa mengerjakan dan mengumpulkan ujian seperti biasa walau kode sudah berganti, karena kode hanya dicek sekali saat siswa pertama kali memasukkan token.
- **Siswa yang belum masuk dan baru memasukkan kode lama setelah rotasi akan DITOLAK** ("Token salah/sudah tidak berlaku"), karena kode lama sudah tidak aktif. Siswa itu harus diberi kode terbaru oleh pengawas.
