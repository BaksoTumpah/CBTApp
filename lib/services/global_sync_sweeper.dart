import 'dart:async';
import '../db/local_db.dart';
import 'sync_service.dart';
import 'connectivity_service.dart';

/// Terus coba kirim semua jawaban yang masih tersimpan lokal — dari sesi ujian
/// manapun, bukan cuma yang sedang dibuka — selama aplikasi berjalan. Jalan
/// sekali di root aplikasi, jadi tetap mencoba walau siswa sudah pulang dan
/// baru membuka aplikasi lagi di rumah (asal aplikasinya dibuka ulang dan ada
/// koneksi internet). Mencoba tiap 45 detik dan setiap kali koneksi kembali online.
class GlobalSyncSweeper {
  static Timer? _timer;
  static bool _busy = false;
  static ConnectivityService? _conn;

  static void start() {
    if (_timer != null) return; // sudah berjalan
    _conn = ConnectivityService()..start();
    _timer = Timer.periodic(const Duration(seconds: 45), (_) => _sapu());
    _conn!.onChange.listen((online) {
      if (online) _sapu();
    });
    _sapu();
  }

  static Future<void> _sapu() async {
    if (_busy) return;
    final c = _conn;
    if (c == null || !c.online) return;
    _busy = true;
    try {
      final daftarSesi = await LocalDb.sesiBelumSync();
      for (final sesiId in daftarSesi) {
        await SyncService.flushSesi(sesiId);
      }
    } catch (_) {
      // dicoba lagi siklus berikutnya
    } finally {
      _busy = false;
    }
  }
}
