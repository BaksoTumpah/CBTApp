import 'dart:async';
import 'dart:math';
import '../config.dart';
import '../db/local_db.dart';
import 'supa.dart';
import 'connectivity_service.dart';

/// Pola skalabilitas 3 & 4: kirim jawaban secara batch terkompresi berkala (dengan offset acak
/// agar tidak menumpuk di detik yang sama), dan otomatis menyinkronkan ulang saat koneksi kembali.
class SyncService {
  final String sesiId;
  final ConnectivityService connectivity;
  Timer? _timer;
  bool _busy = false;
  final _rng = Random();

  SyncService({required this.sesiId, required this.connectivity});

  void start() {
    final jitter = _rng.nextInt(Cfg.syncJitterSec * 2) - Cfg.syncJitterSec;
    final interval = Duration(seconds: Cfg.syncBaseIntervalSec + jitter);
    _timer = Timer.periodic(interval, (_) => flush());
    connectivity.onChange.listen((online) {
      if (online) flush();
    });
  }

  /// Dipanggil juga saat tombol "Selesai Ujian" ditekan, untuk memastikan jawaban terkirim.
  Future<bool> flush() async {
    if (_busy || !connectivity.online) return false;
    _busy = true;
    try {
      final rows = await LocalDb.jawabanBelumSync(sesiId, limit: Cfg.syncBatchMax);
      if (rows.isEmpty) return true;
      final payload = rows
          .map((r) => {
                'soal_id': r['soal_id'],
                'jawaban': r['jawaban'],
                'ragu': r['ragu'] == 1,
                'updated_at': r['updated_at'],
              })
          .toList();
      await Supa.client.rpc('simpan_jawaban_batch', params: {
        'p_sesi_id': sesiId,
        'p_payload': payload,
      });
      await LocalDb.tandaiSynced(sesiId, rows.map((r) => r['soal_id'] as String).toList());
      return true;
    } catch (_) {
      return false; // tetap tersimpan lokal, dicoba lagi pada siklus berikutnya / saat online kembali
    } finally {
      _busy = false;
    }
  }

  void dispose() => _timer?.cancel();
}
