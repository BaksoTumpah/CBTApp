import 'dart:async';
import 'dart:math';

/// Pola skalabilitas 1: ruang tunggu dengan jitter acak sisi klien (1–120 detik)
/// agar ribuan siswa tidak menembak API/database pada detik yang sama.
class WaitingRoom {
  final _rng = Random();
  late final int totalDetik;
  final _controller = StreamController<int>.broadcast();
  Timer? _timer;
  int _sisa = 0;

  Stream<int> get sisaDetik => _controller.stream;

  WaitingRoom({required int lo, required int hi}) {
    totalDetik = lo + _rng.nextInt(hi - lo + 1);
    _sisa = totalDetik;
  }

  void start(void Function() onDone) {
    _controller.add(_sisa);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      _sisa--;
      _controller.add(_sisa);
      if (_sisa <= 0) {
        t.cancel();
        onDone();
      }
    });
  }

  void dispose() {
    _timer?.cancel();
    _controller.close();
  }
}
