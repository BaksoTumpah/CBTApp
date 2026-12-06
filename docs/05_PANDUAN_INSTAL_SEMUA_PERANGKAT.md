# Panduan Instalasi di Semua Perangkat

Setiap kali ada pembaruan, empat berkas instalasi dibuat otomatis lewat GitHub Actions: `.apk` (Android), `.exe` (Windows), `.ipa` (iOS), dan `.dmg` (macOS). Unduh dari tab **Actions → Artifacts** pada repository, sesuai panduan di `docs/02_PANDUAN_UPLOAD_GITHUB_DAN_BUILD.md`.

## Android (.apk)
1. Salin berkas `.apk` ke HP, atau unduh langsung lewat browser HP.
2. Ketuk berkas tersebut. Jika muncul peringatan "sumber tidak dikenal", aktifkan izin instal dari sumber tersebut melalui pengaturan yang muncul.
3. Ikuti proses instalasi sampai selesai.
[GAMBAR: dialog izin instal aplikasi dari sumber tidak dikenal di Android]

## Windows (.exe)
1. Jalankan berkas `.exe` hasil build.
2. Windows SmartScreen kemungkinan menampilkan peringatan "Windows protected your PC" karena aplikasi belum memiliki sertifikat penandatanganan berbayar. Klik **More info**, lalu klik **Run anyway**.
3. Lanjutkan proses sampai aplikasi terbuka.
[GAMBAR: layar Windows SmartScreen dengan tombol "Run anyway" terlihat setelah "More info" diklik]

## macOS (.dmg)
1. Buka berkas `.dmg`, lalu seret ikon aplikasi ke folder Applications.
2. Aplikasi ini belum melalui proses notarisasi Apple, sehingga Gatekeeper akan menolak membukanya dengan cara biasa.
3. Buka folder Applications, **klik kanan** pada aplikasi lalu pilih **Open**, kemudian klik **Open** sekali lagi pada dialog konfirmasi. Langkah klik kanan ini hanya diperlukan sekali.
[GAMBAR: menu klik kanan macOS menampilkan opsi "Open" pada ikon aplikasi]

## iOS (.ipa, tanpa tanda tangan Apple)
Berkas `.ipa` hasil build ini **tidak ditandatangani** (unsigned) karena proses build tidak menggunakan akun Apple Developer berbayar. Ada dua cara memasangnya:

**Cara A — TestFlight (disarankan untuk penyebaran resmi ke banyak pengguna):**
1. Pihak sekolah perlu mendaftar Apple Developer Program (berbayar per tahun).
2. Unggah `.ipa` ke App Store Connect, lalu buat tautan publik TestFlight dan bagikan ke pengguna.
[GAMBAR: halaman App Store Connect bagian TestFlight dengan tautan publik]

**Cara B — Sideloadly / AltStore (untuk uji coba tanpa akun Developer berbayar):**
1. Instal Sideloadly atau AltStore di komputer (Windows/macOS).
2. Hubungkan iPhone/iPad via kabel USB.
3. Masukkan berkas `.ipa`, masuk dengan Apple ID pribadi (gratis), lalu proses instalasi.
4. Aplikasi hasil sideload hanya berlaku 7 hari (Apple ID gratis) dan perlu dipasang ulang secara berkala, atau berlaku 1 tahun dengan Apple Developer Program berbayar.
[GAMBAR: antarmuka Sideloadly menunjukkan proses instalasi berkas .ipa ke perangkat iOS]
