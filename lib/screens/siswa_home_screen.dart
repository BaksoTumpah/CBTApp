import 'package:flutter/material.dart';
import '../theme.dart';
import '../models.dart';
import '../services/supa.dart';
import '../services/auth_service.dart';
import '../db/local_db.dart';
import '../services/sync_service.dart';
import 'login_screen.dart';
import 'konfirmasi_ujian_screen.dart';
import 'akun_screen.dart';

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
  List<Map<String, Object?>> _pendingSync = [];
  bool _loading = true;
  bool _menyinkronkan = false;

  @override
  void initState() {
    super.initState();
    _muat();
    _muatPendingSync();
  }

  Future<void> _muatPendingSync() async {
    try {
      final rows = await LocalDb.daftarPendingSync();
      if (mounted) setState(() => _pendingSync = rows);
    } catch (_) {}
  }

  Future<void> _sinkronkanSekarang() async {
    setState(() => _menyinkronkan = true);
    try {
      for (final p in _pendingSync) {
        await SyncService.flushSesi(p['sesi_id'] as String);
      }
    } finally {
      await _muatPendingSync();
      if (mounted) setState(() => _menyinkronkan = false);
    }
  }

  Future<void> _muat() async {
    setState(() => _loading = true);
    try {
      final sekarang = DateTime.now();
      final now = sekarang.toUtc().toIso8601String();
      final nanti = sekarang.add(const Duration(hours: 2)).toUtc().toIso8601String();
      final kelasId = widget.profil.kelas;
      final filterKelas = kelasId != null ? 'kelas_id.is.null,kelas_id.eq.$kelasId' : 'kelas_id.is.null';
      final aktifRpc = await Supa.client.rpc('jadwal_aktif_siswa');
      final segera = await Supa.client
          .from('jadwal_ujian')
          .select('id, nama, mulai, mata_pelajaran(nama)')
          .eq('tampil_siswa', true)
          .gt('mulai', now)
          .lte('mulai', nanti)
          .or(filterKelas)
          .order('mulai');
      final riwayat = await Supa.client
          .from('sesi_ujian')
          .select('id, status, nilai, selesai, jadwal_ujian(nama, lihat_nilai)')
          .eq('siswa_id', widget.profil.id)
          .order('mulai', ascending: false)
          .limit(20);
      final aktifList = (aktifRpc as List? ?? []).map((e) => {
            'id': e['id'],
            'nama': e['nama'],
            'durasi_menit': e['durasi_menit'],
            'mata_pelajaran': {'nama': e['mapel']},
            'susulan': e['susulan'] == true,
          }).toList();
      setState(() {
        _aktif = List<Map<String, dynamic>>.from(aktifList);
        _segera = List<Map<String, dynamic>>.from(segera);
        _riwayat = List<Map<String, dynamic>>.from(riwayat);
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  void _mulaiUjian(String jadwalId) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => KonfirmasiUjianScreen(profil: widget.profil, jadwalId: jadwalId),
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
            tooltip: 'Profil Saya',
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AkunScreen(profil: widget.profil))),
            icon: const Icon(Icons.account_circle_outlined),
          ),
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
                  if (_pendingSync.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: AppColors.warn.withValues(alpha: 0.1), border: Border.all(color: AppColors.warn.withValues(alpha: 0.4))),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Jawaban Belum Terkirim ke Server', style: TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          const Text(
                            'Jawaban ini tetap aman tersimpan di HP ini dan akan terus dicoba dikirim tiap kali aplikasi dibuka.',
                            style: TextStyle(fontSize: 12, color: AppColors.sub),
                          ),
                          const SizedBox(height: 8),
                          for (final p in _pendingSync)
                            Text(
                              '• ${p['mapel'] ?? p['nama_jadwal'] ?? 'Ujian'} — ${p['jumlah']} jawaban belum terkirim',
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              onPressed: _menyinkronkan ? null : _sinkronkanSekarang,
                              child: _menyinkronkan
                                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                  : const Text('Coba Kirim Sekarang'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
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
                  ..._riwayat.map((s) {
                    final jdw = s['jadwal_ujian'] as Map<String, dynamic>?;
                    final bolehLihatNilai = jdw?['lihat_nilai'] != false;
                    final nilaiTeks = !bolehLihatNilai ? 'Disembunyikan' : (s['nilai'] != null ? '${s['nilai']}' : '-');
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text('${jdw?['nama'] ?? '-'}'),
                        subtitle: Text(s['status'] == 'selesai' ? 'Selesai' : s['status'] == 'didiskualifikasi' ? 'Didiskualifikasi' : 'Berlangsung'),
                        trailing: Text(nilaiTeks, style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    );
                  }),
                ],
              ),
            ),
    );
  }
}
