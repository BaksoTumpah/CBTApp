import 'package:flutter/material.dart';
import '../theme.dart';
import '../models.dart';
import '../services/supa.dart';

/// Halaman "Riwayat Ujian" terpisah (diakses lewat menu/drawer), tampilan
/// tabel: Ujian / Mata Pelajaran / Selesai / Status / Nilai / Detail —
/// menyamai tampilan di website CBT yang sudah ada.
class RiwayatUjianScreen extends StatefulWidget {
  final Profil profil;
  const RiwayatUjianScreen({super.key, required this.profil});
  @override
  State<RiwayatUjianScreen> createState() => _RiwayatUjianScreenState();
}

class _RiwayatUjianScreenState extends State<RiwayatUjianScreen> {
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
      final riwayat = await Supa.client
          .from('sesi_ujian')
          .select('id, status, nilai, selesai, jadwal_ujian(nama, lihat_nilai, mata_pelajaran(nama))')
          .eq('siswa_id', widget.profil.id)
          .order('mulai', ascending: false)
          .limit(50);
      if (!mounted) return;
      setState(() {
        _riwayat = List<Map<String, dynamic>>.from(riwayat);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _formatTanggal(String? iso) {
    if (iso == null) return '-';
    try {
      final d = DateTime.parse(iso).toLocal();
      String dua(int n) => n.toString().padLeft(2, '0');
      return '${dua(d.day)}/${dua(d.month)}/${d.year} ${dua(d.hour)}:${dua(d.minute)}';
    } catch (_) {
      return '-';
    }
  }

  void _lihatDetail(Map<String, dynamic> s) {
    final jdw = s['jadwal_ujian'] as Map<String, dynamic>?;
    final bolehLihatNilai = jdw?['lihat_nilai'] != false;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('${jdw?['nama'] ?? 'Ujian'}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Mata Pelajaran: ${(jdw?['mata_pelajaran'] as Map?)?['nama'] ?? '-'}'),
            const SizedBox(height: 6),
            Text('Selesai: ${_formatTanggal(s['selesai'] as String?)}'),
            const SizedBox(height: 6),
            Text('Status: ${_statusTeks(s['status'] as String?)}'),
            const SizedBox(height: 6),
            Text('Nilai: ${!bolehLihatNilai ? 'Disembunyikan' : (s['nilai'] != null ? '${s['nilai']}' : '-')}'),
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Tutup'))],
      ),
    );
  }

  String _statusTeks(String? s) {
    switch (s) {
      case 'selesai':
        return 'Selesai';
      case 'didiskualifikasi':
        return 'Didiskualifikasi';
      default:
        return 'Berlangsung';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        elevation: 0,
        title: const Text('Riwayat Ujian'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _muat,
              child: _riwayat.isEmpty
                  ? ListView(
                      children: const [
                        Padding(
                          padding: EdgeInsets.symmetric(vertical: 60),
                          child: Center(child: Text('Belum ada riwayat ujian.', style: TextStyle(color: AppColors.sub))),
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(14),
                      itemCount: _riwayat.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final s = _riwayat[i];
                        final jdw = s['jadwal_ujian'] as Map<String, dynamic>?;
                        final bolehLihatNilai = jdw?['lihat_nilai'] != false;
                        final nilaiTeks = !bolehLihatNilai ? 'Disembunyikan' : (s['nilai'] != null ? '${s['nilai']}' : '-');
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(child: Text('${jdw?['nama'] ?? '-'}', style: const TextStyle(fontWeight: FontWeight.w700))),
                                    TextButton(onPressed: () => _lihatDetail(s), child: const Text('Detail')),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text('${(jdw?['mata_pelajaran'] as Map?)?['nama'] ?? '-'}', style: const TextStyle(fontSize: 12.5, color: AppColors.sub)),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 14,
                                  runSpacing: 4,
                                  children: [
                                    Text('Selesai: ${_formatTanggal(s['selesai'] as String?)}', style: const TextStyle(fontSize: 12.5)),
                                    Text('Status: ${_statusTeks(s['status'] as String?)}', style: const TextStyle(fontSize: 12.5)),
                                    Text('Nilai: $nilaiTeks', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
