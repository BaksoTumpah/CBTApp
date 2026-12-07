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

## 3. Jalankan Build
1. Buka tab **Actions** di repository.
2. Pilih satu-satunya workflow yang tersedia (namanya mengikuti nama aplikasi, misalnya "Build CBTSmansa Demo" atau "Build CBT Sekolah"), klik **Run workflow**.
3. Workflow ini membangun 4 platform sekaligus dalam 4 pekerjaan terpisah: `android`, `windows`, `ios`, `macos`. Tunggu sampai semuanya bertanda centang hijau (biasanya 3–7 menit per pekerjaan).
4. Unduh hasil build di bagian **Artifacts** pada halaman run tersebut:
   - Artifact APK → file `.apk` untuk Android.
   - Artifact Windows → file `.exe` beserta berkas pendukungnya.
   - Artifact iOS (unsigned) → file `.ipa` belum ditandatangani Apple.
   - Artifact macOS (unsigned) → file `.dmg` belum ditandatangani Apple.
[GAMBAR: halaman ringkasan run GitHub Actions dengan empat artifact siap diunduh]

Cara memasang masing-masing file hasil build (termasuk cara mengatasi peringatan "aplikasi tidak dikenal" di Windows/macOS, dan cara memasang `.ipa` di iOS tanpa Play Store/App Store) ada di `docs/05_PANDUAN_INSTAL_SEMUA_PERANGKAT.md`.

## 4. Build Otomatis
Setiap kali ada perubahan yang di-push ke branch `main`, keempat pekerjaan build berjalan otomatis — tidak perlu menjalankan manual setiap saat kecuali ingin memicu ulang tanpa mengubah kode (pakai **Run workflow** seperti langkah 3).
