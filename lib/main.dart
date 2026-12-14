import 'package:flutter/material.dart';
import 'config.dart';
import 'theme.dart';
import 'services/supa.dart';
import 'db/local_db.dart';
import 'models.dart';
import 'screens/login_screen.dart';
import 'screens/siswa_home_screen.dart';
import 'screens/staff/staff_home.dart';
import 'screens/keamanan/perbaikan_screen.dart';
import 'services/keamanan_service.dart';
import 'services/global_sync_sweeper.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalDb.open();
  await Supa.init();
  // Terus coba kirim jawaban ujian yang masih tersimpan lokal (sesi manapun),
  // selama aplikasi ini terbuka — termasuk kalau dibuka lagi di rumah nanti.
  GlobalSyncSweeper.start();
  runApp(const CbtApp());
}

class CbtApp extends StatelessWidget {
  const CbtApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: Cfg.appName,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const _Gerbang(),
      // Android 15+ (SDK 35+) wajibkan layar edge-to-edge: tanpa ini, menu/tombol paling
      // bawah di tiap layar bisa ketutup navbar virtual (gesture bar / tombol 3 bar).
      // Dipasang sekali di sini supaya berlaku ke semua layar, bukan ditambal satu-satu.
      builder: (context, child) => SafeArea(
        top: false,
        left: false,
        right: false,
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}

class _Gerbang extends StatefulWidget {
  const _Gerbang();
  @override
  State<_Gerbang> createState() => _GerbangState();
}

class _GerbangState extends State<_Gerbang> {
  bool _cek = true;
  Profil? _profil;

  @override
  void initState() {
    super.initState();
    _periksa();
  }

  Future<void> _periksa() async {
    try {
      final sesi = Supa.client.auth.currentSession;
      if (sesi != null) {
        final r = await Supa.client.from('profil').select().eq('id', sesi.user.id).maybeSingle();
        if (r != null) _profil = Profil.fromJson(r);
      }
    } catch (_) {
      _profil = null;
    }
    if (_profil != null && _profil!.isSiswa) {
      await KeamananService.aktifkanModeUjian();
    }
    if (mounted) setState(() => _cek = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_cek) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final p = _profil;
    if (p == null) return const LoginScreen();
    if (p.isSiswa) {
      return PerbaikanKeamananScreen(tujuan: () => SiswaHomeScreen(profil: p));
    }
    return StaffHome(profil: p);
  }
}
