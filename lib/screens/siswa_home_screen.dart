import 'package:flutter/material.dart';
import '../theme.dart';
import '../models.dart';
import '../services/supa.dart';
import '../services/auth_service.dart';
import 'login_screen.dart';
import 'waiting_room_screen.dart';

class SiswaHomeScreen extends StatefulWidget {
  final Profil profil;
  const SiswaHomeScreen({super.key, required this.profil});
  @override
  State<SiswaHomeScreen> createState() => _SiswaHomeScreenState();
}

class _SiswaHomeScreenState extends State<SiswaHomeScreen> {
  List<Map<String, dynamic>> _aktif = [];
  List<Map<String, dynamic>> _segera = [];
  List<Map<String, dynamic>> _riwayat = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() => _loading = true);
    try {
      final sekarang = DateTime.now();
      final now = sekarang.toIso8601String();
      final nanti = sekarang.add(const Duration(hours: 2)).toIso8601String();
      final kelasId = widget.profil.kelas;
      final filterKelas = kelasId != null ? 'kelas_id.is.null,kelas_id.eq.$kelasId' : 'kelas_id.is.null';
      final aktif = await Supa.client
          .from('jadwal_ujian')
          .select('id, nama, durasi_menit, mulai, selesai, mata_pelajaran(nama)')
          .lte('mulai', now)
          .gte('selesai', now)
          .or(filterKelas)
          .order('mulai');
      final susulan = await Supa.client
          .from('jadwal_susulan')
          .select('selesai, jadwal_ujian(id, nama, durasi_menit, mata_pelajaran(nama))')
          .eq('siswa_id', widget.profil.id)
          .lte('mulai', now)
          .gte('selesai', now);
      final segera = await Supa.client
          .from('jadwal_ujian')
          .select('id, nama, mulai, mata_pelajaran(nama)')
          .gt('mulai', now)
          .lte('mulai', nanti)
          .or(filterKelas)
          .order('mulai');
      final riwayat = await Supa.client
          .from('sesi_ujian')
          .select('id, status, nilai, selesai, jadwal_ujian(nama)')
          .eq('siswa_id', widget.profil.id)
          .order('mulai', ascending: false)
          .limit(20);
      final aktifList = List<Map<String, dynamic>>.from(aktif);
      final idSudahAda = aktifList.map((e) => e['id']).toSet();
      for (final s in List<Map<String, dynamic>>.from(susulan)) {
        final j = s['jadwal_ujian'] as Map<String, dynamic>?;
        if (j == null || idSudahAda.contains(j['id'])) continue;
        aktifList.add({...j, 'selesai': s['selesai'], 'susulan': true});
      }
      setState(() {
        _aktif = aktifList;
        _segera = List<Map<String, dynamic>>.from(segera);
        _riwayat = List<Map<String, dynamic>>.from(riwayat);
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<String?> _mintaToken() async {
    final ctrl = TextEditingController();
    if (!mounted) return null;
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Masukkan Token Ujian'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(labelText: 'Kode token dari pengawas'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Lanjut')),
        ],
      ),
    );
  }

  Future<void> _mulaiUjian(String jadwalId) async {
    String? token;
    try {
      final butuh = await Supa.client.rpc('jadwal_butuh_token', params: {'p_jadwal_id': jadwalId});
      if (butuh == true) {
        token = await _mintaToken();
        if (token == null) return;
      }
    } catch (_) {
      // Kalau pengecekan gagal (mis. jaringan sempat putus), tetap lanjut;
      // mulai_sesi_ujian akan menolak sendiri kalau token memang wajib.
    }
    if (!mounted) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => WaitingRoomScreen(profil: widget.profil, jadwalId: jadwalId, token: token),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        elevation: 0,
        title: Text('Halo, ${widget.profil.nama}'),
        actions: [
          IconButton(
            tooltip: 'Keluar',
            onPressed: () async {
              await AuthService.logout();
              if (context.mounted) Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
            },
            icon: const Icon(Icons.logout_outlined),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _muat,
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  if (_segera.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: AppColors.accent.withValues(alpha: 0.08), border: Border.all(color: AppColors.accent.withValues(alpha: 0.3))),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Segera Dimulai', style: TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          for (final j in _segera) Text('${j['nama']} — ${j['mulai']}', style: const TextStyle(fontSize: 12.5)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  Text('Ujian Berlangsung', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  if (_aktif.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Belum ada ujian yang bisa diikuti saat ini.', style: TextStyle(color: AppColors.sub))),
                  ..._aktif.map((j) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Row(children: [
                            Flexible(child: Text('${j['nama']}')),
                            if (j['susulan'] == true) ...[
                              const SizedBox(width: 6),
                              const Chip(label: Text('Susulan', style: TextStyle(fontSize: 11)), visualDensity: VisualDensity.compact, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap),
                            ],
                          ]),
                          subtitle: Text('${j['mata_pelajaran']?['nama'] ?? '-'} · ${j['durasi_menit']} menit'),
                          trailing: ElevatedButton(
                            onPressed: () => _mulaiUjian(j['id'] as String),
                            child: const Text('Mulai'),
                          ),
                        ),
                      )),
                  const SizedBox(height: 20),
                  Text('Riwayat', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  if (_riwayat.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Belum ada riwayat ujian.', style: TextStyle(color: AppColors.sub))),
                  ..._riwayat.map((s) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text('${s['jadwal_ujian']?['nama'] ?? '-'}'),
                          subtitle: Text(s['status'] == 'selesai' ? 'Selesai' : s['status'] == 'didiskualifikasi' ? 'Didiskualifikasi' : 'Berlangsung'),
                          trailing: Text(s['nilai'] != null ? '${s['nilai']}' : '-', style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      )),
                ],
              ),
            ),
    );
  }
}
