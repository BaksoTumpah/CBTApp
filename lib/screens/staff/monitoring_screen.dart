import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../theme.dart';
import '../../models.dart';
import '../../services/supa.dart';
import '../../widgets/staff_scaffold.dart';

class MonitoringScreen extends StatefulWidget {
  final Profil profil;
  const MonitoringScreen({super.key, required this.profil});
  @override
  State<MonitoringScreen> createState() => _MonitoringScreenState();
}

class _MonitoringScreenState extends State<MonitoringScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String? _err;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _muat();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _muat(diam: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _muat({bool diam = false}) async {
    if (!diam) setState(() { _loading = true; _err = null; });
    try {
      final r = await Supa.client
          .from('sesi_ujian')
          .select('id, mulai, profil(nama, nisn_nip, kelas(nama)), jadwal_ujian(nama), pelanggaran(count)')
          .eq('status', 'berlangsung')
          .order('mulai');
      if (!mounted) return;
      setState(() { _rows = List<Map<String, dynamic>>.from(r); _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { if (!diam) _err = 'Gagal memuat data.'; _loading = false; });
    }
  }

  Future<void> _diskualifikasi(String sesiId, String nama) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Diskualifikasi siswa ini?'),
        content: Text('Sesi ujian $nama akan dihentikan paksa dan nilainya langsung dihitung dari jawaban yang sudah masuk. Tindakan ini tidak bisa dibatalkan.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: AppColors.bad), onPressed: () => Navigator.pop(ctx, true), child: const Text('Diskualifikasi')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Supa.client.from('sesi_ujian').update({'status': 'didiskualifikasi', 'selesai': DateTime.now().toIso8601String()}).eq('id', sesiId);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Siswa didiskualifikasi.')));
      _muat();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return StaffScaffold(
      profil: widget.profil,
      title: 'Monitoring Ujian',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _err != null
              ? Center(child: Text(_err!))
              : RefreshIndicator(
                  onRefresh: _muat,
                  child: _rows.isEmpty
                      ? ListView(children: const [Padding(padding: EdgeInsets.all(32), child: Center(child: Text('Tidak ada siswa yang sedang mengerjakan ujian saat ini.')))])
                      : ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: _rows.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final r = _rows[i];
                            final profilR = r['profil'] as Map<String, dynamic>?;
                            final kelasR = profilR?['kelas'] as Map<String, dynamic>?;
                            final jadwalR = r['jadwal_ujian'] as Map<String, dynamic>?;
                            final pelanggaranList = r['pelanggaran'] as List?;
                            final jumlahPelanggaran = pelanggaranList != null && pelanggaranList.isNotEmpty ? (pelanggaranList.first['count'] ?? 0) : 0;
                            final mulai = DateTime.tryParse('${r['mulai']}');
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(children: [
                                  Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text('${profilR?['nama'] ?? '-'}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                      Text('NISN/NIP ${profilR?['nisn_nip'] ?? '-'} · ${kelasR?['nama'] ?? '-'}', style: Theme.of(context).textTheme.bodySmall),
                                      const SizedBox(height: 4),
                                      Text('${jadwalR?['nama'] ?? '-'}', style: Theme.of(context).textTheme.bodySmall),
                                      if (mulai != null) Text('Mulai ${DateFormat('HH:mm').format(mulai.toLocal())}', style: Theme.of(context).textTheme.bodySmall),
                                    ]),
                                  ),
                                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                    Chip(
                                      label: Text('$jumlahPelanggaran Pelanggaran'),
                                      backgroundColor: jumlahPelanggaran > 0 ? const Color(0xFFFEF3C7) : AppColors.bg,
                                      labelStyle: TextStyle(fontSize: 12, color: jumlahPelanggaran > 0 ? AppColors.warn : AppColors.sub),
                                    ),
                                    const SizedBox(height: 6),
                                    TextButton(
                                      style: TextButton.styleFrom(foregroundColor: AppColors.bad),
                                      onPressed: () => _diskualifikasi(r['id'] as String, '${profilR?['nama'] ?? '-'}'),
                                      child: const Text('Diskualifikasi'),
                                    ),
                                  ]),
                                ]),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}
