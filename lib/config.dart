/// Konfigurasi terpusat. Diisi lewat --dart-define saat build (lihat .github/workflows/build_release.yml).
/// Paket jual (build_paket_jualan.sh) mereset nilai default di sini menjadi placeholder.
class Cfg {
  /// Supabase project URL, mis. https://xxxxx.supabase.co
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'MASUKKAN_SUPABASE_URL_ANDA',
  );

  /// Supabase anon/public key (bukan service_role key — anon key aman dipakai di klien karena dibatasi RLS).
  static const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'MASUKKAN_SUPABASE_ANON_KEY_ANDA',
  );

  /// Nama aplikasi yang tampil di UI (judul login, dsb). Diganti paket jual menjadi "CBT Sekolah".
  static const appName = String.fromEnvironment('APP_NAME', defaultValue: 'CBTSmansa Demo');

  /// true hanya pada build demo: memunculkan tombol "Akun Uji Coba Cepat" di layar login.
  static const isDemo = bool.fromEnvironment('IS_DEMO', defaultValue: false);

  /// Domain sintetis untuk memetakan NISN/NIP ke email Supabase Auth (Supabase Auth mensyaratkan email).
  static const authEmailDomain = 'cbtsmansa.local';

  /// Pola skalabilitas 1: rentang jitter ruang tunggu (detik).
  static const waitingRoomMinSec = 1;
  static const waitingRoomMaxSec = 120;

  /// Pola skalabilitas 3: interval dasar sinkronisasi batch jawaban + rentang offset acak (detik), supaya tidak menumpuk.
  static const syncBaseIntervalSec = 150;
  static const syncJitterSec = 40;

  /// Batas ukuran satu payload sinkronisasi (jumlah baris jawaban per batch).
  static const syncBatchMax = 200;
}
