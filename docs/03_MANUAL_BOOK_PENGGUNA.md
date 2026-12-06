# Manual Book Pengguna — CBTSmansa

## Login
Masuk menggunakan **NISN** (siswa) atau **NIP** (guru/admin) beserta password. Bukan email.
[GAMBAR: layar login CBTSmansa]

## Alur Siswa
1. Login, lalu pilih ujian yang sedang berlangsung.
2. Aplikasi menampilkan **ruang tunggu** singkat (beberapa detik hingga dua menit) sebelum soal diunduh — ini normal, bertujuan agar server tidak kelebihan beban saat ribuan siswa masuk bersamaan.
3. Setelah soal terunduh, waktu pengerjaan mulai berjalan. Soal sudah tersimpan di perangkat, sehingga koneksi internet yang tidak stabil tidak menghentikan pengerjaan.
4. Jawaban tersimpan otomatis di perangkat setiap kali diisi, dan disinkronkan ke server secara berkala di latar belakang.
5. Indikator status online/offline ditampilkan di bagian atas layar ujian.
6. Tekan **Selesai Ujian** untuk mengakhiri; seluruh jawaban disinkronkan terakhir kali saat ini.
[GAMBAR: layar ujian dengan indikator status online/offline dan daftar nomor soal]

## Alur Guru/Admin
- **Bank Soal**: membuat dan mengelola kumpulan soal per mata pelajaran.
- **Jadwal**: menjadwalkan ujian, memilih kelas, durasi, dan batas pelanggaran.
- **Monitoring**: memantau siswa yang sedang mengerjakan ujian secara langsung.
- **Nilai**: melihat rekap nilai dan mengoreksi jawaban isian singkat/esai.
- **Rekap Pelanggaran**: melihat rekap per siswa, atau log kejadian satu per satu dengan filter mata pelajaran, jenis pelanggaran, dan rentang tanggal.
[GAMBAR: menu navigasi (drawer) sisi guru/admin]

## Khusus Admin
- **Mata Pelajaran & Kelas**, **Token Ujian**, **Pengaturan Sekolah** (termasuk mode longgar dan urutan soal global: acak atau sesuai urutan).

## Sinkronisasi SIAK
Menu ini membawa data siswa/guru dari sistem SIAK sekolah ke CBTSmansa, tanpa memerlukan login SSO. Tersedia tiga metode, pilih salah satu sesuai kemampuan sistem SIAK sekolah:

1. **Pull REST API Fleksibel** — CBTSmansa yang mengambil data dari alamat API SIAK. Isi URL endpoint, pilih metode autentikasi (Tanpa Auth, API Key Custom Header, Bearer Token, atau Basic Auth), lalu cocokkan nama kolom JSON dari SIAK ke kolom CBTSmansa (nisn_nip, nama, peran, kelas, password). Gunakan **Uji Koneksi** untuk memastikan alamat dan pencocokan kolom benar sebelum menekan **Sinkronkan Sekarang**. Disarankan dilakukan sehari sebelum ujian, bukan saat ujian berlangsung, agar server SIAK sekolah tidak terbebani.
2. **Push Webhook** — SIAK sekolah yang mengirim data ke CBTSmansa. Salin Webhook URL dan Secret Key dari menu ini, lalu minta pihak pengelola SIAK mengatur pengiriman data (payload JSON) ke alamat tersebut sesuai contoh yang tersedia di layar.
3. **Impor Excel/CSV Pintar** — unggah berkas `.csv` hasil ekspor SIAK (lihat `templates/template_siswa.csv`). Cara ini paling sederhana jika SIAK sekolah tidak memiliki API.

**Aturan password otomatis:** jika data dari SIAK tidak menyertakan password, password awal akun otomatis disamakan dengan NISN/NIP (siswa: NISN, guru: NIP). Saat sinkronisasi diulang, password yang sudah pernah diganti sendiri oleh pemiliknya **tidak akan ditimpa**, kecuali admin menekan tombol **Reset Password ke Default (NISN/NIP)** secara sengaja.
[GAMBAR: layar Sinkronisasi SIAK menampilkan tiga tab metode]

## Ujian Susulan
Pada menu Jadwal, guru/admin dapat menekan tombol **Ujian Susulan** di jadwal yang sudah berakhir untuk memberi satu siswa tertentu jendela waktu baru mengerjakan ujian yang sama, tanpa perlu membuat jadwal baru untuk seluruh kelas.

## Statistik Butir Soal & Impor Soal
Pada menu Bank Soal, tombol **Statistik** menampilkan tingkat soal terjawab benar/salah untuk membantu guru menilai soal mana yang perlu direvisi. Tombol **Impor CSV** memasukkan soal langsung dari berkas `.csv` (lihat `templates/template_soal.csv`) ke bank soal yang dipilih.

## Ekspor Rekap Nilai
Pada menu Nilai, tombol unduh di setiap jadwal mengekspor rekap nilai seluruh peserta ujian tersebut ke berkas `.csv`.

## Khusus Super Admin
- **Pengguna**: menambah akun baru dan mengganti password akun manapun (siswa/guru/admin). Menu ini tidak tersedia untuk admin biasa.
