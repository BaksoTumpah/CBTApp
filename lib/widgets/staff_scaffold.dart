import 'package:flutter/material.dart';
import '../theme.dart';
import '../models.dart';
import '../services/auth_service.dart';
import '../screens/login_screen.dart';
import '../screens/staff/staff_home.dart';
import '../screens/staff/bank_soal_screen.dart';
import '../screens/staff/jadwal_screen.dart';
import '../screens/staff/monitoring_screen.dart';
import '../screens/staff/nilai_screen.dart';
import '../screens/staff/pelanggaran_screen.dart';
import '../screens/staff/mapel_kelas_screen.dart';
import '../screens/staff/siak_screen.dart';
import '../screens/staff/token_screen.dart';
import '../screens/staff/pengaturan_screen.dart';
import '../screens/staff/pengguna_screen.dart';
import '../screens/staff/backup_screen.dart';
import '../screens/ganti_password_screen.dart';
import '../screens/akun_screen.dart';
import 'about_dialog.dart';
import 'app_logo.dart';

class StaffScaffold extends StatelessWidget {
  final Profil profil;
  final String title;
  final Widget body;
  final List<Widget> actions;
  const StaffScaffold({super.key, required this.profil, required this.title, required this.body, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        elevation: 0,
        title: Text(title),
        actions: [
          ...actions,
          IconButton(onPressed: () => tampilkanTentangAplikasi(context), icon: const Icon(Icons.info_outline)),
          TextButton(
            onPressed: () async {
              await AuthService.logout();
              if (context.mounted) Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
            },
            child: const Text('Keluar'),
          ),
        ],
      ),
      drawer: StaffDrawer(profil: profil),
      body: body,
    );
  }
}

class StaffDrawer extends StatelessWidget {
  final Profil profil;
  const StaffDrawer({super.key, required this.profil});

  @override
  Widget build(BuildContext context) {
    final superadmin = profil.isSuperadmin;
    final admin = profil.peran == 'admin' || superadmin;
    Widget item(IconData ic, String label, Widget page) => ListTile(
          leading: Icon(ic, size: 20),
          title: Text(label),
          onTap: () {
            Navigator.pop(context);
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
          },
        );
    return Drawer(
      child: SafeArea(
        child: ListView(
          children: [
            DrawerHeader(
              child: Row(children: [
                const AppLogo(size: 32),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('CBT SMANSA', style: TextStyle(fontWeight: FontWeight.w700)),
                  Text(profil.nama, style: Theme.of(context).textTheme.bodySmall),
                ])),
              ]),
            ),
            item(Icons.dashboard_outlined, 'Dasbor', StaffHome(profil: profil)),
            item(Icons.quiz_outlined, 'Bank Soal', BankSoalScreen(profil: profil)),
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                leading: const Icon(Icons.assignment_outlined, size: 20),
                title: const Text('Ujian'),
                childrenPadding: const EdgeInsets.only(left: 12),
                children: [
                  item(Icons.event_note_outlined, 'Jadwal', JadwalScreen(profil: profil)),
                  item(Icons.visibility_outlined, 'Monitoring', MonitoringScreen(profil: profil)),
                  item(Icons.grading_outlined, 'Nilai', NilaiScreen(profil: profil)),
                  item(Icons.warning_amber_outlined, 'Rekap Pelanggaran', PelanggaranScreen(profil: profil)),
                ],
              ),
            ),
            if (admin) item(Icons.class_outlined, 'Mata Pelajaran & Kelas', MapelKelasScreen(profil: profil)),
            if (admin) item(Icons.sync_outlined, 'Sinkronisasi SIAK', SiakScreen(profil: profil)),
            if (admin) item(Icons.vpn_key_outlined, 'Token Ujian', TokenScreen(profil: profil)),
            if (admin) item(Icons.settings_outlined, 'Pengaturan Ujian', PengaturanScreen(profil: profil)),
            if (admin) item(Icons.backup_outlined, 'Backup Data', BackupScreen(profil: profil)),
            if (admin) item(Icons.manage_accounts_outlined, 'Pengguna', PenggunaScreen(profil: profil)),
            const Divider(),
            item(Icons.account_circle_outlined, 'Profil Saya', AkunScreen(profil: profil)),
            item(Icons.lock_outline, 'Ganti Password', const GantiPasswordScreen()),
            ListTile(
              leading: const Icon(Icons.info_outline, size: 20),
              title: const Text('Tentang Aplikasi'),
              onTap: () {
                Navigator.pop(context);
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (context.mounted) tampilkanTentangAplikasi(context);
                });
              },
            ),
          ],
        ),
      ),
    );
  }
}
