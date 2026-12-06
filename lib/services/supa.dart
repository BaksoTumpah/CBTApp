import 'package:supabase_flutter/supabase_flutter.dart';
import '../config.dart';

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
