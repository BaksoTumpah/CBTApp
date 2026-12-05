# Panduan Upload ke GitHub & Build Otomatis

## 1. Buat Repository
1. Buat repository baru di GitHub (boleh privat).
2. Upload seluruh isi folder `source_code/` dari paket ini ke repository tersebut.
[GAMBAR: tombol "Add file → Upload files" di halaman repository GitHub]

## 2. Isi Secrets
1. Buka repository → **Settings → Secrets and variables → Actions**.
2. Klik **New repository secret**, tambahkan:
   - `SUPABASE_URL`
   - `SUPABASE_ANON_KEY`
3. (Untuk Android) Jika Anda ingin menandatangani APK dengan keystore sendiri, tambahkan juga secret keystore — jika tidak, build tetap berjalan dengan tanda tangan debug bawaan Flutter.
[GAMBAR: halaman Secrets and variables → Actions dengan dua secret terisi]

## 3. Jalankan Build
1. Buka tab **Actions** di repository.
2. Pilih workflow **Build CBTSmansa Demo**, klik **Run workflow**.
3. Tunggu hingga kedua pekerjaan (`android` dan `windows`) selesai (tanda centang hijau).
4. Unduh hasil build di bagian **Artifacts** pada halaman run tersebut:
   - `CBTSmansa Demo (APK)` → berisi `CBTSmansa Demo.apk`
   - `CBTSmansa Demo (Windows)` → berisi `CBTSmansa Demo.exe` beserta berkas pendukungnya
[GAMBAR: halaman ringkasan run GitHub Actions dengan dua artifact siap diunduh]

## 4. Build Otomatis
Setiap kali ada perubahan yang di-push ke branch `main`, build berjalan otomatis — tidak perlu menjalankan manual setiap saat.
