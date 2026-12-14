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

  // Jeda ruang tunggu sebelum mulai ujian: makin banyak siswa yang masih antre
  // (dalam jendela ujianAntrianJendelaDetik), makin dekat ke waitingRoomMaxSec;
  // makin sedikit, makin dekat ke waitingRoomMinSec. Lihat lib/services/antrian.dart.
  static const waitingRoomMinSec = 1;
  static const waitingRoomMaxSec = 120; // 2 menit
  static const ujianAntrianJendelaDetik = 150;
  static const ujianAntrianRujukan = 100; // jumlah antre yang sudah dianggap "penuh"

  // Jeda acak sebelum proses login benar-benar dikirim ke server: makin banyak siswa
  // yang masih antre login (dalam jendela loginAntrianJendelaDetik), makin dekat ke
  // loginQueueMaxMs; makin sedikit, makin dekat ke loginQueueMinMs.
  static const loginQueueMinMs = 300;
  static const loginQueueMaxMs = 60000; // 1 menit
  static const loginAntrianJendelaDetik = 90;
  static const loginAntrianRujukan = 80; // jumlah antre yang sudah dianggap "penuh"

  static const syncBaseIntervalSec = 150;
  static const syncJitterSec = 40;

  static const syncBatchMax = 200;

  static const engineVersion = '1.0';
  static const developerCredit = '..........';

  static const expectedCertSha256 = String.fromEnvironment('EXPECTED_CERT_SHA256', defaultValue: '');
}
