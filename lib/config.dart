// Copyright (c) 2026 .......... . Licensed for single-institution use.

class Cfg {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'MASUKKAN_SUPABASE_URL_ANDA',
  );

  static const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'MASUKKAN_SUPABASE_ANON_KEY_ANDA',
  );

  static const appName = String.fromEnvironment('APP_NAME', defaultValue: 'CBTSmansa Demo');

  // Nama sekolah yang tampil di layar login, terpisah dari nama aplikasi di atas.
  static const namaSekolah = String.fromEnvironment('NAMA_SEKOLAH', defaultValue: 'SMA Negeri 1 Negara');

  static const authEmailDomain = 'cbtsmansa.local';

  static const waitingRoomMinSec = 1;
  static const waitingRoomMaxSec = 120;

  // Jeda acak sebelum proses login benar-benar dikirim ke server, agar saat banyak
  // siswa menekan tombol Masuk di waktu yang sama, permintaan tidak serentak semua.
  // Rentang ini cukup untuk sekolah dengan ribuan siswa aktif bersamaan; perbesar
  // loginQueueMaxMs kalau sekolah jauh lebih besar dari itu.
  static const loginQueueMinMs = 300;
  static const loginQueueMaxMs = 8000;

  static const syncBaseIntervalSec = 150;
  static const syncJitterSec = 40;

  static const syncBatchMax = 200;

  static const engineVersion = '1.0';
  static const developerCredit = '..........';

  static const expectedCertSha256 = String.fromEnvironment('EXPECTED_CERT_SHA256', defaultValue: '');
}
