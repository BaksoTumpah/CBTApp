#!/usr/bin/env bash
# Membuat Paket_Source_Code_CBT_Sekolah.zip — paket source code siap jual.
# Mengganti kredensial Supabase dengan placeholder, menghapus kredensial demo
# quick-login, dan menyusun 4 folder: source_code, supabase, docs, templates.
set -euo pipefail
cd "$(dirname "$0")"

OUT="paket_jualan_tmp"
ZIP="Paket_Source_Code_CBT_Sekolah.zip"

rm -rf "$OUT" "$ZIP"
mkdir -p "$OUT/source_code" "$OUT/supabase" "$OUT/docs" "$OUT/templates"

echo "==> Menyalin source code..."
rsync -a --exclude 'build' --exclude '.dart_tool' --exclude '*.zip' --exclude "$OUT" \
  lib pubspec.yaml pubspec.lock analysis_options.yaml .gitignore .github \
  "$OUT/source_code/" 2>/dev/null || true

echo "==> Mengganti nama aplikasi ke 'CBT Sekolah' dan menonaktifkan mode demo..."
sed -i "s/defaultValue: 'CBTSmansa Demo'/defaultValue: 'CBT Sekolah'/" "$OUT/source_code/lib/config.dart"
sed -i "s/defaultValue: false)/defaultValue: false)/" "$OUT/source_code/lib/config.dart"
sed -i "s/MASUKKAN_SUPABASE_URL_ANDA/MASUKKAN_SUPABASE_URL_ANDA_DI_SINI/" "$OUT/source_code/lib/config.dart"
sed -i "s/MASUKKAN_SUPABASE_ANON_KEY_ANDA/MASUKKAN_SUPABASE_ANON_KEY_ANDA_DI_SINI/" "$OUT/source_code/lib/config.dart"
sed -i 's/CBTSmansa Demo/CBT Sekolah/g' "$OUT/source_code/.github/workflows/build_release.yml"

echo "==> Menghapus bagian quick-login demo dari layar login..."
python3 - "$OUT/source_code/lib/screens/login_screen.dart" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p, encoding='utf-8').read()
s = re.sub(r'\n\s*if \(Cfg\.isDemo\).*?\n(?=\s*\]\s*\)|\s*\);)', '\n', s, flags=re.S)
open(p, 'w', encoding='utf-8').write(s)
PY

echo "==> Menyalin dokumen Supabase, docs, templates..."
cp supabase/setup_supabase.sql "$OUT/supabase/"
cp docs/*.md "$OUT/docs/"
cp templates/*.csv "$OUT/templates/"

echo "==> Menghapus blok akun demo dari setup_supabase.sql (tidak diperlukan pembeli)..."
sed -i '/BLOK_DEMO_MULAI/,/BLOK_DEMO_SELESAI/d' "$OUT/supabase/setup_supabase.sql"
sed -i "s/superadmin123/GANTI_SETELAH_INSTAL/" "$OUT/supabase/setup_supabase.sql"

cd "$OUT" && zip -rq "../$ZIP" source_code supabase docs templates && cd ..
rm -rf "$OUT"
echo "==> Selesai: $ZIP"
