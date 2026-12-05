import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';

/// Pola skalabilitas 4: status koneksi untuk indikator Online/Offline dan pemicu sinkron otomatis.
class ConnectivityService {
  final _controller = StreamController<bool>.broadcast();
  Stream<bool> get onChange => _controller.stream;
  bool online = true;
  StreamSubscription? _sub;

  Future<void> start() async {
    final first = await Connectivity().checkConnectivity();
    online = !first.contains(ConnectivityResult.none);
    _sub = Connectivity().onConnectivityChanged.listen((r) {
      final was = online;
      online = !r.contains(ConnectivityResult.none);
      if (online != was) _controller.add(online);
    });
  }

  void dispose() {
    _sub?.cancel();
    _controller.close();
  }
}
