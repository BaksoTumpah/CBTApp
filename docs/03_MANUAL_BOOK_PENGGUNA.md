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
- **Mata Pelajaran & Kelas**, **Sinkronisasi SIAK**, **Token Ujian**, **Pengaturan Sekolah** (termasuk mode longgar dan urutan soal global: acak atau sesuai urutan).

## Khusus Super Admin
- **Pengguna**: menambah akun baru dan mengganti password akun manapun (siswa/guru/admin). Menu ini tidak tersedia untuk admin biasa.
