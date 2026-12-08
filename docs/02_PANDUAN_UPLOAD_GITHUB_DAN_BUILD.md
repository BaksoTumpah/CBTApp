# Panduan Upload ke GitHub & Build Otomatis (Dari Nol, Untuk Pemula Total)

Panduan ini mengasumsikan Anda belum pernah memakai GitHub sama sekali. Ikuti urut dari atas, jangan lompat langkah.

## Langkah 1 — Buat Akun GitHub

1. Buka browser, kunjungi `https://github.com`.
2. Klik **Sign up** di pojok kanan atas.
3. Isi email, buat password, buat username, verifikasi (biasanya ada captcha/puzzle sederhana), lalu verifikasi email Anda lewat kode yang dikirim.
4. Setelah berhasil, Anda akan masuk ke halaman utama GitHub (dashboard akun).
[GAMBAR: halaman pendaftaran github.com]

## Langkah 2 — Buat Repository Baru

"Repository" adalah tempat penyimpanan kode aplikasi di GitHub.

1. Di pojok kanan atas halaman GitHub, klik ikon **+** lalu pilih **New repository**.
2. Isi **Repository name**, bebas, misalnya `cbt-sekolah-saya`.
3. Pilih **Private** (supaya kode Anda tidak terlihat orang lain secara publik) — klik lingkaran di samping tulisan **Private**.
4. Jangan centang opsi "Add a README file" atau lainnya, biarkan semua kosong.
5. Klik tombol hijau **Create repository**.
6. Anda akan diarahkan ke halaman repository kosong dengan instruksi di tengah layar — ABAIKAN instruksi itu (tidak perlu pakai perintah `git` lewat terminal), kita akan upload lewat browser saja.
[GAMBAR: halaman "Create a new repository" dengan nama diisi dan opsi Private dipilih]

## Langkah 3 — Upload Seluruh Source Code

1. Masih di halaman repository kosong tadi, cari tulisan link kecil **"uploading an existing file"** di tengah halaman, klik itu. (Kalau tidak ketemu, klik tombol **Add file → Upload files** di pojok kanan atas.)
2. Buka folder paket source code yang Anda terima di komputer. Di dalamnya ada folder `lib`, folder `.github`, folder `supabase`, folder `docs`, dan berkas-berkas lain seperti `pubspec.yaml`.
3. **Pilih SEMUA isi folder tersebut sekaligus** (klik 1 file, tekan Ctrl+A untuk pilih semua di Windows, atau Cmd+A di Mac), lalu **drag/seret** semuanya ke area kotak putus-putus di halaman GitHub tadi. Tunggu sampai semua ter-upload (progress bar di setiap file akan selesai).
   - Catatan: upload harus berupa ISI dari dalam folder paket, bukan folder paket itu sendiri yang dibungkus satu folder lagi. Pastikan setelah upload selesai, folder `lib` dan folder `.github` langsung terlihat di halaman utama repository (bukan tersembunyi di dalam satu folder pembungkus lagi).
4. Scroll ke bawah, di kolom "Commit changes" ketik bebas misalnya `Upload source code awal`, lalu klik tombol hijau **Commit changes**.
5. Tunggu sampai semua file selesai diproses dan halaman kembali menampilkan daftar file repository Anda (folder `lib`, `.github`, dll sudah terlihat).
[GAMBAR: tombol "Add file → Upload files" dan area drag-and-drop di halaman repository GitHub]

## Langkah 4 — Pasang 2 Secret dari Supabase

Dua nilai `SUPABASE_URL` dan `SUPABASE_ANON_KEY` yang sudah Anda catat dari `docs/01_PANDUAN_SETUP_SUPABASE.md` dipasang di sini supaya proses build otomatis bisa memakainya:

1. Di halaman repository Anda, klik tab **Settings** (ada ikon gerigi, di baris menu atas: Code, Issues, Pull requests, ..., Settings — biasanya paling kanan).
2. Di sidebar kiri halaman Settings, cari dan klik **Secrets and variables**, lalu klik sub-menu **Actions**.
3. Pastikan Anda berada di tab **Secrets** (bukan tab **Variables** di sampingnya).
4. Klik tombol hijau **New repository secret**.
5. Isi:
   - **Name**: ketik persis `SUPABASE_URL` (huruf besar semua, pakai garis bawah, tanpa spasi).
   - **Secret**: tempel Project URL dari Supabase (contoh: `https://abcdefghijklmnop.supabase.co`).
   - Klik **Add secret**.
6. Ulangi langkah 4–5 sekali lagi untuk yang kedua:
   - **Name**: `SUPABASE_ANON_KEY`
   - **Secret**: tempel publishable/anon key dari Supabase.
7. Setelah selesai, Anda akan melihat 2 baris secret terdaftar (isinya disembunyikan otomatis oleh GitHub, itu normal — memang tidak bisa dilihat lagi setelah disimpan, hanya bisa diganti/dihapus).
[GAMBAR: halaman Secrets and variables → Actions menampilkan 2 secret bernama SUPABASE_URL dan SUPABASE_ANON_KEY]

Kalau cuma sampai di sini, build tetap akan berhasil dan aplikasi bisa terhubung ke Supabase. Tapi aplikasi belum bisa "update tanpa install ulang" di HP siswa. Untuk itu, lanjutkan ke Langkah 5.

## Langkah 5 — Buat Keystore Sendiri (Supaya Update Aplikasi Tidak Perlu Install Ulang)

### 5.1 Kenapa Langkah Ini Perlu dan Kenapa Harus Anda Sendiri yang Membuatnya

Android hanya mengizinkan sebuah APK baru menimpa (update) APK lama yang sudah terpasang di HP, KALAU keduanya ditandatangani pakai "kunci" digital yang sama persis. Kunci ini disebut **keystore**.

Keystore ini **wajib Anda buat sendiri**, bukan dibuat oleh developer aplikasi (siapa pun itu). Alasannya: keystore itu seperti kunci rumah — siapa pun yang pegang filenya + passwordnya, bisa membuat "APK palsu" yang akan diterima HP sebagai update sah dari aplikasi asli Anda. Kalau developer aplikasi yang membuatkan dan menyimpan keystore ini untuk banyak sekolah sekaligus (satu keystore dipakai bersama), maka kalau keystore itu bocor di satu sekolah saja, SEMUA sekolah lain yang pakai keystore sama ikut berisiko menerima APK palsu sebagai "update". Karena itu: 1 sekolah = 1 keystore unik, dibuat sendiri, disimpan sendiri, tidak dikirim ke siapa pun termasuk developer aplikasi.

### 5.2 Pastikan Java Terpasang di Komputer Anda

Keystore dibuat pakai program bernama `keytool`, yang sudah termasuk dalam Java. Cek dulu apakah Java sudah ada di komputer Anda:

**Di Windows:**
1. Tekan tombol Windows, ketik `cmd`, tekan Enter (ini membuka jendela hitam bernama Command Prompt).
2. Ketik `java -version` lalu tekan Enter.
3. Kalau muncul tulisan seperti `java version "17.0.x"` atau sejenisnya, berarti Java sudah ada — lanjut ke bagian 5.3.
4. Kalau muncul tulisan error "java is not recognized" atau semacamnya, berarti Java belum ada — download dulu di `https://adoptium.net`, pilih versi **LTS** terbaru untuk Windows, instal seperti instal program biasa (klik Next-Next-Finish), lalu tutup dan buka ulang Command Prompt, coba `java -version` lagi.

**Di Mac:**
1. Buka aplikasi **Terminal** (cari lewat Spotlight: tekan Cmd+Space, ketik "Terminal", Enter).
2. Ketik `java -version` lalu tekan Enter.
3. Kalau belum ada, Mac biasanya akan menawarkan untuk menginstalnya otomatis — ikuti saja. Kalau tidak muncul tawaran otomatis, download dari `https://adoptium.net` (pilih versi untuk macOS), instal, lalu coba lagi `java -version`.

### 5.3 Buat File Keystore

1. Di jendela Command Prompt (Windows) atau Terminal (Mac) yang sama, ketik perintah berikut persis, lalu tekan Enter:
   ```
   keytool -genkeypair -v -keystore rilis.jks -alias kunci_rilis -keyalg RSA -keysize 2048 -validity 10950
   ```
2. Anda akan ditanya beberapa hal satu per satu lewat teks, jawab begini:
   - "Enter keystore password:" → ketik password buatan Anda sendiri (minimal 6 karakter), tekan Enter. **Catat password ini di tempat aman, misalnya Notes HP.** Saat mengetik, tidak akan terlihat karakternya di layar — itu normal, tetap ketik saja lalu Enter.
   - "Re-enter new password:" → ketik ulang password yang sama persis, Enter.
   - "What is your first and last name?" → boleh isi nama sekolah Anda, atau kosongkan saja (tekan Enter).
   - Pertanyaan organizational unit, organization, city, state, country code → semua boleh diisi bebas atau dikosongkan (tekan Enter saja kalau mau lewati), tidak memengaruhi fungsi aplikasi.
   - "Is CN=..., OU=..., ... correct?" → ketik `yes` lalu Enter.
   - "Enter key password for <kunci_rilis>" → kalau mau sama dengan password keystore tadi, langsung tekan Enter saja (artinya pakai password yang sama). Kalau mau beda, ketik password baru lalu Enter, lalu ulangi sekali lagi untuk konfirmasi.
3. Setelah selesai, akan muncul tulisan seperti "Storing rilis.jks" tanpa tulisan error. Sebuah file bernama `rilis.jks` sudah terbuat di folder tempat Anda membuka Command Prompt/Terminal tadi (biasanya folder `C:\Users\NamaAnda` di Windows, atau folder rumah `/Users/NamaAnda` di Mac — ketik perintah `dir` di Windows atau `ls` di Mac untuk melihat daftar file di folder itu dan memastikan `rilis.jks` ada).

**PENTING — simpan 2 hal ini baik-baik, jangan sampai hilang:**
- File `rilis.jks` itu sendiri (salin ke tempat backup, misalnya Google Drive pribadi Anda, folder yang tidak dibagikan ke siapa pun).
- Password yang Anda ketik di langkah 2 tadi.

Kalau file atau password ini hilang, aplikasi yang sudah terpasang di HP siswa **tidak bisa lagi di-update dengan cara menimpa** — harus uninstall total dari semua HP siswa lalu install ulang dari awal, dan semua jawaban ujian yang tersimpan offline di HP tapi belum sempat terkirim ke server akan hilang.

### 5.4 Ubah File Keystore Jadi Teks (Base64)

GitHub Secret hanya bisa menyimpan teks, bukan file. Jadi file `rilis.jks` perlu diubah dulu jadi teks panjang:

**Di Windows (Command Prompt tadi), ketik:**
```
certutil -encode rilis.jks keystore_base64.txt
```
Lalu buka file `keystore_base64.txt` yang muncul di folder yang sama pakai Notepad. Isinya ada baris `-----BEGIN CERTIFICATE-----` di awal dan `-----END CERTIFICATE-----` di akhir — **HAPUS kedua baris itu**, sisakan hanya teks panjang di tengahnya saja. Itu yang akan ditempel ke GitHub Secret.

**Di Mac (Terminal tadi), ketik:**
```
base64 -i rilis.jks -o keystore_base64.txt
```
Lalu buka file `keystore_base64.txt` pakai TextEdit. Isinya langsung berupa teks panjang tanpa perlu dihapus apa pun — itu yang ditempel ke GitHub Secret.

### 5.5 Pasang 4 Secret ke GitHub

Kembali ke halaman GitHub Anda (Settings → Secrets and variables → Actions → tab Secrets, sama seperti Langkah 4 di atas). Klik **New repository secret** sebanyak 4 kali, isi satu per satu:

| Name (ketik persis) | Secret (isinya) |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | Seluruh isi teks dari file `keystore_base64.txt` (langkah 5.4) |
| `ANDROID_KEYSTORE_PASSWORD` | Password keystore yang Anda ketik di langkah 5.3 |
| `ANDROID_KEY_ALIAS` | `kunci_rilis` (persis seperti di perintah langkah 5.3, kecuali Anda mengubahnya sendiri) |
| `ANDROID_KEY_PASSWORD` | Password key dari langkah 5.3 (sama dengan ANDROID_KEYSTORE_PASSWORD kalau tadi Anda tekan Enter langsung tanpa bikin password baru) |

Setelah 4 secret ini terisi, SETIAP build APK berikutnya otomatis ditandatangani pakai keystore Anda ini, dan hasilnya bisa dipasang menimpa (update) APK lama di HP siswa tanpa perlu uninstall — selama Anda tidak pernah mengganti/menghapus 4 secret ini di kemudian hari.

**Kalau 4 secret ini belum sempat diisi:** build tetap akan berhasil dan aplikasi tetap bisa dipakai normal, hanya saja setiap kali build ulang, tanda tangannya berbeda-beda sehingga versi baru harus uninstall dulu versi lama sebelum pasang yang baru.

## Langkah 6 — Jalankan Build

1. Buka tab **Actions** di halaman repository GitHub Anda (ada di baris menu atas: Code, Issues, Pull requests, Actions, ...).
2. Kalau ini pertama kali, mungkin ada tombol hijau "I understand my workflows, go ahead and enable them" — klik itu dulu.
3. Di sidebar kiri akan ada satu nama workflow (namanya mengikuti nama aplikasi, misalnya "Build CBT Sekolah"). Klik nama itu.
4. Klik tombol **Run workflow** di sebelah kanan (biasanya ada dropdown kecil, pilih branch `main`, lalu klik tombol hijau **Run workflow** di dalamnya).
5. Halaman akan menampilkan proses build berjalan (lingkaran kuning berputar). Tunggu sampai semua pekerjaan selesai — biasanya 3–10 menit per pekerjaan, total bisa 10–20 menit karena ada 4 pekerjaan berjalan untuk 4 platform berbeda: `android`, `windows`, `ios`, `macos`.
6. Pekerjaan yang berhasil ditandai centang hijau ✓. Kalau ada yang gagal (tanda silang merah ✗), klik nama pekerjaan itu untuk melihat detail errornya, atau kirim screenshot ke pihak yang membantu Anda.
[GAMBAR: halaman Actions menunjukkan 4 pekerjaan build dengan status centang hijau]

## Langkah 7 — Unduh Hasil Build

1. Klik salah satu run build yang sudah selesai (centang hijau) di tab Actions.
2. Scroll ke bagian paling bawah halaman, ada bagian **Artifacts**.
3. Unduh sesuai kebutuhan:
   - **Artifact APK** → satu file `.apk` untuk Android, sudah mendukung HP 32-bit maupun 64-bit sekaligus.
   - **Artifact Windows** → file `.exe` beserta berkas pendukungnya (dalam bentuk zip, perlu diekstrak dulu).
   - **Artifact iOS (unsigned)** → file `.ipa`, belum ditandatangani Apple.
   - **Artifact macOS (unsigned)** → file `.dmg`, belum ditandatangani Apple (hanya muncul kalau pekerjaan macOS tidak dimatikan).
[GAMBAR: halaman ringkasan run GitHub Actions dengan daftar artifact siap diunduh]

Cara memasang masing-masing file hasil build ke perangkat (termasuk cara mengatasi peringatan "aplikasi tidak dikenal" di Windows/macOS, dan cara memasang `.ipa` di iOS tanpa Play Store/App Store) ada lengkap di `docs/05_PANDUAN_INSTAL_SEMUA_PERANGKAT.md`.

## Langkah 8 — Build Otomatis di Masa Depan

Setiap kali ada perubahan kode yang diupload/diubah di branch `main` (misalnya pembaruan dari developer aplikasi), keempat pekerjaan build akan berjalan OTOMATIS tanpa perlu mengulang Langkah 6 — Anda hanya perlu menunggu lalu mengulangi Langkah 7 untuk mengunduh hasilnya. Langkah 6 hanya diperlukan kalau Anda ingin memicu build ulang secara manual tanpa ada perubahan kode apa pun.

## Lampiran — Mematikan Build macOS (Opsional, Hemat Kuota)

GitHub memberi jatah menit gratis terbatas per bulan untuk menjalankan build, dan runner macOS menghabiskan jatah itu 10x lebih cepat dibanding runner biasa. Kalau Anda tidak butuh file `.dmg` (macOS), matikan saja pekerjaan ini supaya jatah menit gratis tidak cepat habis:

1. Settings → Secrets and variables → Actions → pindah ke tab **Variables** (bukan Secrets).
2. Klik **New repository variable**.
3. Name: `SKIP_MACOS`, Value: `true`. Simpan.

Pekerjaan macOS akan otomatis dilewati di setiap build berikutnya. Hapus variable ini kapan saja kalau nanti butuh file `.dmg` lagi.
