# Panduan Upload ke GitHub & Build Otomatis

## 1. Buat Repository
1. Buat repository baru di GitHub (boleh privat).
2. Upload seluruh isi folder source code dari paket ini ke repository tersebut (semua isi folder `lib/`, `pubspec.yaml`, `.github/`, dan berkas lain di level yang sama).
[GAMBAR: tombol "Add file → Upload files" di halaman repository GitHub]

## 2. Isi Secrets
Dua nilai `SUPABASE_URL` dan `SUPABASE_ANON_KEY` yang didapat dari `docs/01_PANDUAN_SETUP_SUPABASE.md` dipasang di sini:
1. Buka repository → **Settings → Secrets and variables → Actions**.
2. Klik **New repository secret**, tambahkan satu per satu:
   - Nama: `SUPABASE_URL`, Nilai: Project URL dari Supabase.
   - Nama: `SUPABASE_ANON_KEY`, Nilai: publishable/anon key dari Supabase.
3. (Untuk Android) Jika Anda ingin menandatangani APK dengan keystore sendiri, tambahkan juga secret keystore — jika tidak, build tetap berjalan dengan tanda tangan debug bawaan Flutter (cukup untuk dipasang sendiri/dites, belum cocok untuk dipublikasikan di Play Store).
[GAMBAR: halaman Secrets and variables → Actions dengan dua secret terisi]

## 2.1 Keystore Rilis Android (Wajib Jika Ingin Update Tanpa Install Ulang)

Android hanya mengizinkan sebuah APK menimpa (update) APK yang sudah terpasang jika keduanya ditandatangani dengan keystore yang SAMA. Karena itu, keystore ini harus dibuat sendiri oleh sekolah/pembeli, bukan dibuat oleh penjual/pembuat aplikasi.

Alasan keamanannya: keystore adalah kunci rahasia yang membuktikan sebuah APK "asli" dari penerbit yang sama. Jika satu keystore dipakai bersama oleh banyak sekolah (multi-tenant), maka jika keystore itu bocor di satu sekolah saja, APK palsu/berbahaya bisa dibuat dan akan diterima sebagai "update sah" oleh SEMUA sekolah lain yang memakai keystore yang sama. Karena itu setiap sekolah wajib membuat keystore sendiri dan menyimpannya sendiri — tidak dibagikan ke sekolah lain, tidak dikirim ke pembuat aplikasi.

Langkah membuat keystore sendiri (dilakukan satu kali saja, di komputer mana saja yang sudah terpasang Java JDK):

1. Buka Command Prompt/Terminal, jalankan:
   ```
   keytool -genkeypair -v -keystore rilis.jks -alias kunci_rilis -keyalg RSA -keysize 2048 -validity 10950
   ```
2. Akan diminta membuat password keystore dan password key (boleh sama), lalu mengisi data organisasi (nama sekolah, kota, dll — bebas, tidak memengaruhi fungsi aplikasi). Simpan passwordnya di tempat aman: jika hilang, aplikasi yang sudah terpasang di HP siswa TIDAK BISA di-update lagi (harus uninstall lalu install ulang, dan semua data lokal yang belum tersinkron akan hilang).
3. File `rilis.jks` yang dihasilkan diubah ke format teks (base64) agar bisa ditempel sebagai GitHub Secret:
   - Windows (PowerShell): `[Convert]::ToBase64String([IO.File]::ReadAllBytes("rilis.jks")) | Out-File keystore_base64.txt`
   - Linux/Mac: `base64 -w0 rilis.jks > keystore_base64.txt`
4. Di repository GitHub, buka **Settings → Secrets and variables → Actions**, tambahkan 4 secret:
   - `ANDROID_KEYSTORE_BASE64` → isi dari `keystore_base64.txt`
   - `ANDROID_KEYSTORE_PASSWORD` → password keystore yang dibuat di langkah 2
   - `ANDROID_KEY_ALIAS` → `kunci_rilis` (atau alias lain jika diganti di langkah 1)
   - `ANDROID_KEY_PASSWORD` → password key yang dibuat di langkah 2
5. Jalankan build seperti biasa (langkah 3 di bawah). Build berikutnya otomatis memakai keystore ini. APK hasil build ini sekarang bisa dipasang langsung menimpa versi lama tanpa uninstall, selama memakai keystore yang sama terus-menerus di setiap build berikutnya.

Jika keempat secret ini belum diisi, build tetap berjalan normal (pakai tanda tangan debug bawaan Flutter), hanya saja setiap build akan punya tanda tangan berbeda-beda sehingga tidak bisa saling menimpa saat update.

## 3. Jalankan Build
1. Buka tab **Actions** di repository.
2. Pilih satu-satunya workflow yang tersedia (namanya mengikuti nama aplikasi, misalnya "Build CBTSmansa Demo" atau "Build CBT Sekolah"), klik **Run workflow**.
3. Workflow ini membangun 4 platform sekaligus dalam 4 pekerjaan terpisah: `android`, `windows`, `ios`, `macos`. Tunggu sampai semuanya bertanda centang hijau (biasanya 3–7 menit per pekerjaan).
4. Unduh hasil build di bagian **Artifacts** pada halaman run tersebut:
   - Artifact APK → satu file `.apk` untuk Android, sudah mendukung HP 32-bit maupun 64-bit sekaligus.
   - Artifact Windows → file `.exe` beserta berkas pendukungnya.
   - Artifact iOS (unsigned) → file `.ipa` belum ditandatangani Apple.
   - Artifact macOS (unsigned) → file `.dmg` belum ditandatangani Apple.
[GAMBAR: halaman ringkasan run GitHub Actions dengan empat artifact siap diunduh]

Cara memasang masing-masing file hasil build (termasuk cara mengatasi peringatan "aplikasi tidak dikenal" di Windows/macOS, dan cara memasang `.ipa` di iOS tanpa Play Store/App Store) ada di `docs/05_PANDUAN_INSTAL_SEMUA_PERANGKAT.md`.

## 4. Build Otomatis
Setiap kali ada perubahan yang di-push ke branch `main`, keempat pekerjaan build berjalan otomatis — tidak perlu menjalankan manual setiap saat kecuali ingin memicu ulang tanpa mengubah kode (pakai **Run workflow** seperti langkah 3).
