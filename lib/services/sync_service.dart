import 'dart:async';
import 'dart:math';
import '../config.dart';
import '../db/local_db.dart';
import 'supa.dart';
import 'connectivity_service.dart';

class SyncService {
  final String sesiId;
  final ConnectivityService connectivity;
  Timer? _timer;
  bool _busy = false;
  final _rng = Random();
  final _statusCtrl = StreamController<int>.broadcast();

  /// Jumlah jawaban lokal sesi ini yang belum terkirim ke server. 0 = semua tersimpan di server.
  Stream<int> get statusBelumSync => _statusCtrl.stream;

  SyncService({required this.sesiId, required this.connectivity});

  void start() {
    final jitter = _rng.nextInt(Cfg.syncJitterSec * 2) - Cfg.syncJitterSec;
    final interval = Duration(seconds: Cfg.syncBaseIntervalSec + jitter);
    _timer = Timer.periodic(interval, (_) => flush());
    connectivity.onChange.listen((online) {
      if (online) flush();
    });
    _laporStatus();
  }

  Future<bool> flush() async {
    if (_busy || !connectivity.online) {
      await _laporStatus();
      return false;
    }
    _busy = true;
    try {
      final hasil = await flushSesi(sesiId);
      return hasil;
    } finally {
      _busy = false;
      await _laporStatus();
    }
  }

  Future<void> _laporStatus() async {
    try {
      final sisa = await LocalDb.jumlahBelumSync(sesiId);
      if (!_statusCtrl.isClosed) _statusCtrl.add(sisa);
    } catch (_) {}
  }

  /// Kirim batch jawaban tersimpan lokal untuk satu sesi. Statis supaya bisa dipakai
  /// baik oleh instance ini (sesi yang sedang dibuka) maupun GlobalSyncSweeper (semua
  /// sesi lama yang belum sempat terkirim, termasuk setelah siswa pulang ke rumah).
  static Future<bool> flushSesi(String sesiId, {int limit = Cfg.syncBatchMax}) async {
    try {
      final rows = await LocalDb.jawabanBelumSync(sesiId, limit: limit);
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
    }
  }

  void dispose() {
    _timer?.cancel();
    _statusCtrl.close();
  }
}
