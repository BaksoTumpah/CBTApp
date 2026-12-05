import 'package:flutter/material.dart';
import 'config.dart';
import 'theme.dart';
import 'services/supa.dart';
import 'db/local_db.dart';
import 'models.dart';
import 'screens/login_screen.dart';
import 'screens/siswa_home_screen.dart';
import 'screens/staff/staff_home.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalDb.open();
  await Supa.init();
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
    );
  }
}

/// Cek sesi login yang masih aktif di Supabase (token tersimpan lokal oleh supabase_flutter)
/// sebelum menampilkan layar login.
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
    if (mounted) setState(() => _cek = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_cek) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final p = _profil;
    if (p == null) return const LoginScreen();
    if (p.isSiswa) return SiswaHomeScreen(profil: p);
    return StaffHome(profil: p);
  }
}
