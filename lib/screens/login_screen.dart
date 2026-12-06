import 'package:flutter/material.dart';
import '../config.dart';
import '../theme.dart';
import '../services/auth_service.dart';
import '../models.dart';
import '../widgets/about_dialog.dart';
import 'siswa_home_screen.dart';
import 'staff/staff_home.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _nisn = TextEditingController();
  final _pass = TextEditingController();
  bool _lihat = false;
  bool _busy = false;
  String? _err;

  Future<void> _masuk(String u, String p) async {
    setState(() {
      _busy = true;
      _err = null;
    });
    final r = await AuthService.login(u, p);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) {
      setState(() => _err = r.pesan);
      return;
    }
    _rute(r.profil!);
  }

  void _rute(Profil p) {
    if (p.isSiswa) {
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => SiswaHomeScreen(profil: p)));
    } else {
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => StaffHome(profil: p)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [IconButton(onPressed: () => tampilkanTentangAplikasi(context), icon: const Icon(Icons.info_outline, color: AppColors.sub))],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 24),
                  Center(
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.line)),
                      alignment: Alignment.center,
                      child: const Icon(Icons.school_outlined, size: 34, color: AppColors.accent),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(Cfg.appName, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text('Masuk dengan NISN/NIP dan password', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 28),
                  TextField(controller: _nisn, decoration: const InputDecoration(labelText: 'NISN / NIP'), keyboardType: TextInputType.text),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _pass,
                    obscureText: !_lihat,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      suffixIcon: IconButton(
                        icon: Icon(_lihat ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                        onPressed: () => setState(() => _lihat = !_lihat),
                      ),
                    ),
                  ),
                  if (_err != null) ...[
                    const SizedBox(height: 10),
                    Text(_err!, style: const TextStyle(color: AppColors.bad, fontSize: 13.5)),
                  ],
                  const SizedBox(height: 18),
                  ElevatedButton(
                    onPressed: _busy ? null : () => _masuk(_nisn.text.trim(), _pass.text),
                    child: _busy
                        ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                        : const Text('Masuk'),
                  ),
                  if (Cfg.isDemo) ...[
                    const SizedBox(height: 28),
                    const Divider(),
                    const SizedBox(height: 8),
                    Text('Akun Uji Coba Cepat', style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
                    const SizedBox(height: 10),
                    OutlinedButton(onPressed: _busy ? null : () => _masuk('demo_superadmin', 'DemoSuperadmin!2026'), child: const Text('Masuk sebagai Demo Super Admin')),
                    const SizedBox(height: 8),
                    OutlinedButton(onPressed: _busy ? null : () => _masuk('demo_guru', 'DemoGuru!2026'), child: const Text('Masuk sebagai Demo Guru')),
                    const SizedBox(height: 8),
                    OutlinedButton(onPressed: _busy ? null : () => _masuk('demo_siswa', 'DemoSiswa!2026'), child: const Text('Masuk sebagai Demo Siswa')),
                  ],
                  const SizedBox(height: 32),
                  Text(
                    'CBT Engine v${Cfg.engineVersion} — Developed by ${Cfg.developerCredit}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.sub, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
