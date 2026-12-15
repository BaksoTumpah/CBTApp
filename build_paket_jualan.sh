#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

OUT="paket_jualan_tmp"
ZIP="Paket_Source_Code_CBT_Sekolah.zip"
D1="01_Source_Code_Siap_Upload_GitHub"
D2="02_Skrip_Supabase"
D3="03_Dokumentasi"
D4="04_Template_CSV"

rm -rf "$OUT" "$ZIP"
mkdir -p "$OUT/$D1" "$OUT/$D2" "$OUT/$D3" "$OUT/$D4"

echo "==> Menyalin source code..."
cp -r lib "$OUT/$D1/lib"
cp -r assets "$OUT/$D1/assets"
cp pubspec.yaml "$OUT/$D1/"
[ -f pubspec.lock ] && cp pubspec.lock "$OUT/$D1/" || true
cp analysis_options.yaml "$OUT/$D1/"
cp .gitignore "$OUT/$D1/"
cp -r .github "$OUT/$D1/.github"
cp -r native_android "$OUT/$D1/native_android"

echo "==> Mengganti nama aplikasi ke 'CBT Sekolah'..."
sed -i "s/static const appName = 'CBTSmansa Demo'/static const appName = 'CBT Sekolah'/" "$OUT/$D1/lib/config.dart"
sed -i "s/MASUKKAN_SUPABASE_URL_ANDA/MASUKKAN_SUPABASE_URL_ANDA_DI_SINI/" "$OUT/$D1/lib/config.dart"
sed -i "s/MASUKKAN_SUPABASE_ANON_KEY_ANDA/MASUKKAN_SUPABASE_ANON_KEY_ANDA_DI_SINI/" "$OUT/$D1/lib/config.dart"

echo "==> Menyesuaikan workflow build ke nama paket jualan..."
WF="$OUT/$D1/.github/workflows/build_release.yml"
sed -i 's/CBTSmansa Demo/CBT-Sekolah/g' "$WF"
sed -i 's/Build CBT-Sekolah/Build CBT Sekolah/' "$WF"

echo "==> Menyalin skrip Supabase, dokumentasi, template CSV..."
cp supabase/setup_supabase.sql "$OUT/$D2/"
cp docs/*.md "$OUT/$D3/"
cp templates/*.csv "$OUT/$D4/"

echo "==> Mengganti label 'SIAK' jadi 'DATA' (hanya paket jualan; versi demo tetap SIAK)..."
grep -rl "SIAK" "$OUT/$D1/lib" "$OUT/$D3" 2>/dev/null | while read -r f; do
  sed -i 's/SIAK/DATA/g' "$f"
done

cd "$OUT" && zip -rq "../$ZIP" "$D1" "$D2" "$D3" "$D4" && cd ..
rm -rf "$OUT"
echo "==> Selesai: $ZIP"
