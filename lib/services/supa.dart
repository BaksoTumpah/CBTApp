import 'package:supabase_flutter/supabase_flutter.dart';
import '../config.dart';

/// Inisialisasi klien Supabase. Klien selalu bicara lewat REST/Realtime (HTTPS, port 443),
/// yang sudah di-pool oleh infrastruktur Supabase sendiri. Supavisor Transaction Mode (port 6543)
/// relevan untuk koneksi Postgres langsung (migrasi/skrip admin), lihat docs/01.
class Supa {
  static SupabaseClient get client => Supabase.instance.client;

  static Future<void> init() async {
    await Supabase.initialize(
      url: Cfg.supabaseUrl,
      anonKey: Cfg.supabaseAnonKey,
      realtimeClientOptions: const RealtimeClientOptions(eventsPerSecond: 2),
    );
  }
}
