import 'package:flutter/material.dart';
import '../theme.dart';
import '../models.dart';
import '../services/supa.dart';
import 'ganti_password_screen.dart';

const _labelPeran = {
  'siswa': 'Siswa',
  'guru': 'Guru',
  'admin': 'Admin',
  'superadmin': 'Super Admin',
};

class AkunScreen extends StatefulWidget {
  final Profil profil;
  const AkunScreen({super.key, required this.profil});
  @override
  State<AkunScreen> createState() => _AkunScreenState();
}

class _AkunScreenState extends State<AkunScreen> {
  bool _loading = true;
  String? _kelasNama;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    try {
      final r = await Supa.client.from('profil').select('kelas(nama)').eq('id', widget.profil.id).maybeSingle();
      setState(() {
        _kelasNama = (r?['kelas'] as Map<String, dynamic>?)?['nama'] as String?;
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profil;
    return Scaffold(
      appBar: AppBar(title: const Text('Profil Saya')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(children: [
                      CircleAvatar(radius: 34, backgroundColor: AppColors.accent, child: Text(p.nama.isNotEmpty ? p.nama[0].toUpperCase() : '?', style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700))),
                      const SizedBox(height: 14),
                      Text(p.nama, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
                      const SizedBox(height: 4),
                      Text(_labelPeran[p.peran] ?? p.peran, style: const TextStyle(color: AppColors.sub)),
                    ]),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Column(children: [
                    ListTile(title: const Text('NISN / NIP'), subtitle: Text(p.nisnNip)),
                    const Divider(height: 1),
                    if (_kelasNama != null) ...[
                      ListTile(title: const Text('Kelas'), subtitle: Text(_kelasNama!)),
                      const Divider(height: 1),
                    ],
                    ListTile(title: const Text('Peran'), subtitle: Text(_labelPeran[p.peran] ?? p.peran)),
                  ]),
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GantiPasswordScreen())),
                  icon: const Icon(Icons.key_outlined),
                  label: const Text('Ganti Password'),
                ),
              ],
            ),
    );
  }
}
