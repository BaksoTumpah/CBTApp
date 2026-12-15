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
  List<Map<String, dynamic>> _jadwalList = [];
  String? _jadwalId;
  List<Map<String, dynamic>> _peserta = []; // gabungan siswa + status sesi
  bool _loadingJadwal = true;
  bool _loadingPeserta = false;
  String? _err;
  Timer? _timer;
  String _q = '';
  String? _kelasFilter;

  @override
  void initState() {
    super.initState();
    _muatJadwal();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _muatPeserta(diam: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _muatJadwal() async {
    setState(() => _loadingJadwal = true);
    try {
      final r = await Supa.client.from('jadwal_ujian').select('id, nama, kelas_id, mulai, selesai').order('mulai', ascending: false);
      final list = List<Map<String, dynamic>>.from(r);
      setState(() {
        _jadwalList = list;
        _jadwalId ??= list.isNotEmpty ? list.first['id'] as String : null;
        _loadingJadwal = false;
      });
      if (_jadwalId != null) _muatPeserta();
    } catch (e) {
      setState(() { _err = 'Gagal memuat daftar jadwal.'; _loadingJadwal = false; });
    }
  }

  Future<void> _muatPeserta({bool diam = false}) async {
    if (_jadwalId == null) return;
    if (!diam) setState(() { _loadingPeserta = true; _err = null; });
    try {
      final jadwal = _jadwalList.firstWhere((j) => j['id'] == _jadwalId);
      final kelasId = jadwal['kelas_id'] as String?;
      final siswaQuery = Supa.client.from('profil').select('id, nama, nisn_nip, kelas_id, kelas(nama)').eq('peran', 'siswa');
      final siswaRows = kelasId != null ? await siswaQuery.eq('kelas_id', kelasId) : await siswaQuery;
      final sesiRows = await Supa.client
          .from('sesi_ujian')
          .select('id, siswa_id, status, mulai, selesai, nilai, pelanggaran(count)')
          .eq('jadwal_id', _jadwalId!);
      final sesiBySiswa = {for (final s in List<Map<String, dynamic>>.from(sesiRows)) s['siswa_id'] as String: s};
      final gabungan = List<Map<String, dynamic>>.from(siswaRows).map((s) {
        final sesi = sesiBySiswa[s['id']];
        return {...s, 'sesi': sesi};
      }).toList();
      gabungan.sort((a, b) => '${a['nama']}'.compareTo('${b['nama']}'));
      if (!mounted) return;
      setState(() { _peserta = gabungan; _loadingPeserta = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { if (!diam) _err = 'Gagal memuat peserta.'; _loadingPeserta = false; });
    }
  }

  String _status(Map<String, dynamic>? sesi) {
    if (sesi == null) return 'Belum Mulai';
    switch (sesi['status']) {
      case 'berlangsung': return 'Mengerjakan';
      case 'selesai': return 'Selesai';
      case 'didiskualifikasi': return 'Didiskualifikasi';
      default: return '${sesi['status']}';
    }
  }

  Color _warnaStatus(String status) {
    switch (status) {
      case 'Mengerjakan': return AppColors.accent;
      case 'Selesai': return AppColors.good;
      case 'Didiskualifikasi': return AppColors.bad;
      default: return AppColors.sub;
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
      await Supa.client.from('sesi_ujian').update({'status': 'didiskualifikasi', 'selesai': DateTime.now().toUtc().toIso8601String()}).eq('id', sesiId);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Siswa didiskualifikasi.')));
      _muatPeserta();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
  }

  List<Map<String, dynamic>> get _pesertaTersaring => _peserta.where((p) {
        final kelasNama = (p['kelas'] as Map<String, dynamic>?)?['nama'] as String?;
        final cocokQ = _q.isEmpty ||
            '${p['nama']}'.toLowerCase().contains(_q.toLowerCase()) ||
            '${p['nisn_nip']}'.toLowerCase().contains(_q.toLowerCase());
        final cocokKelas = _kelasFilter == null || kelasNama == _kelasFilter;
        return cocokQ && cocokKelas;
      }).toList();

  @override
  Widget build(BuildContext context) {
    final daftarKelas = _peserta
        .map((p) => (p['kelas'] as Map<String, dynamic>?)?['nama'] as String?)
        .whereType<String>()
        .toSet()
        .toList()
      ..sort();
    final belumMulai = _peserta.where((p) => p['sesi'] == null).length;
    final mengerjakan = _peserta.where((p) => _status(p['sesi'] as Map<String, dynamic>?) == 'Mengerjakan').length;
    final selesai = _peserta.where((p) => ['Selesai', 'Didiskualifikasi'].contains(_status(p['sesi'] as Map<String, dynamic>?))).length;

    return StaffScaffold(
      profil: widget.profil,
      title: 'Monitoring Ujian',
      body: _loadingJadwal
          ? const Center(child: CircularProgressIndicator())
          : _jadwalList.isEmpty
              ? const Center(child: Padding(padding: EdgeInsets.all(32), child: Text('Belum ada jadwal ujian.')))
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                      child: DropdownButtonFormField<String>(
                        value: _jadwalId,
                        decoration: const InputDecoration(labelText: 'Pilih Jadwal Ujian', border: OutlineInputBorder(), isDense: true),
                        items: [for (final j in _jadwalList) DropdownMenuItem(value: j['id'] as String, child: Text('${j['nama']}', overflow: TextOverflow.ellipsis))],
                        onChanged: (v) {
                          setState(() => _jadwalId = v);
                          _muatPeserta();
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                      child: TextField(
                        decoration: const InputDecoration(labelText: 'Cari nama / NISN', prefixIcon: Icon(Icons.search), isDense: true),
                        onChanged: (v) => setState(() => _q = v),
                      ),
                    ),
                    if (daftarKelas.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                        child: DropdownButtonFormField<String?>(
                          value: _kelasFilter,
                          decoration: const InputDecoration(labelText: 'Kelas', isDense: true),
                          items: [
                            const DropdownMenuItem(value: null, child: Text('Semua kelas')),
                            for (final k in daftarKelas) DropdownMenuItem(value: k, child: Text(k)),
                          ],
                          onChanged: (v) => setState(() => _kelasFilter = v),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                      child: Wrap(spacing: 8, runSpacing: 8, children: [
                        _ringkasan('Total Peserta', '${_peserta.length}', AppColors.ink),
                        _ringkasan('Belum Mulai', '$belumMulai', AppColors.sub),
                        _ringkasan('Mengerjakan', '$mengerjakan', AppColors.accent),
                        _ringkasan('Selesai', '$selesai', AppColors.good),
                      ]),
                    ),
                    if (_err != null) Padding(padding: const EdgeInsets.all(12), child: Text(_err!, style: const TextStyle(color: AppColors.bad))),
                    Expanded(
                      child: _loadingPeserta
                          ? const Center(child: CircularProgressIndicator())
                          : RefreshIndicator(
                              onRefresh: _muatPeserta,
                              child: _pesertaTersaring.isEmpty
                                  ? ListView(children: const [Padding(padding: EdgeInsets.all(32), child: Center(child: Text('Tidak ada siswa yang cocok.')))])
                                  : ListView.separated(
                                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                                      itemCount: _pesertaTersaring.length,
                                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                                      itemBuilder: (_, i) {
                                        final p = _pesertaTersaring[i];
                                        final sesi = p['sesi'] as Map<String, dynamic>?;
                                        final status = _status(sesi);
                                        final kelasR = p['kelas'] as Map<String, dynamic>?;
                                        final pelanggaranList = sesi?['pelanggaran'] as List?;
                                        final jumlahPelanggaran = pelanggaranList != null && pelanggaranList.isNotEmpty ? (pelanggaranList.first['count'] ?? 0) : 0;
                                        final mulai = DateTime.tryParse('${sesi?['mulai']}');
                                        return Card(
                                          child: Padding(
                                            padding: const EdgeInsets.all(14),
                                            child: Row(children: [
                                              Expanded(
                                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                                  Text('${p['nama']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                                  Text('NISN/NIP ${p['nisn_nip']} · ${kelasR?['nama'] ?? '-'}', style: Theme.of(context).textTheme.bodySmall),
                                                  if (mulai != null) Text('Mulai ${DateFormat('HH:mm').format(mulai.toLocal())}', style: Theme.of(context).textTheme.bodySmall),
                                                  if (sesi?['nilai'] != null) Text('Nilai: ${sesi!['nilai']}', style: Theme.of(context).textTheme.bodySmall),
                                                ]),
                                              ),
                                              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                                Chip(
                                                  label: Text(status, style: const TextStyle(fontSize: 12)),
                                                  backgroundColor: _warnaStatus(status).withValues(alpha: 0.12),
                                                  labelStyle: TextStyle(color: _warnaStatus(status), fontWeight: FontWeight.w600),
                                                ),
                                                if (status == 'Mengerjakan') ...[
                                                  const SizedBox(height: 4),
                                                  Text('$jumlahPelanggaran pelanggaran', style: TextStyle(fontSize: 11.5, color: jumlahPelanggaran > 0 ? AppColors.warn : AppColors.sub)),
                                                  TextButton(
                                                    style: TextButton.styleFrom(foregroundColor: AppColors.bad, padding: EdgeInsets.zero, minimumSize: const Size(40, 30)),
                                                    onPressed: () => _diskualifikasi(sesi!['id'] as String, '${p['nama']}'),
                                                    child: const Text('Diskualifikasi', style: TextStyle(fontSize: 12.5)),
                                                  ),
                                                ],
                                              ]),
                                            ]),
                                          ),
                                        );
                                      },
                                    ),
                            ),
                    ),
                  ],
                ),
    );
  }

  Widget _ringkasan(String label, String nilai, Color warna) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: AppColors.bg, border: Border.all(color: AppColors.line), borderRadius: BorderRadius.circular(10)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(nilai, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: warna)),
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.sub)),
      ]),
    );
  }
}
