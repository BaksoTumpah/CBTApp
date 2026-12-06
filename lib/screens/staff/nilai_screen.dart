import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../theme.dart';
import '../../models.dart';
import '../../services/supa.dart';
import '../../widgets/staff_scaffold.dart';

class NilaiScreen extends StatefulWidget {
  final Profil profil;
  const NilaiScreen({super.key, required this.profil});
  @override
  State<NilaiScreen> createState() => _NilaiScreenState();
}

class _NilaiScreenState extends State<NilaiScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String? _err;
  bool _eksporBerjalan = false;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() { _loading = true; _err = null; });
    try {
      final r = await Supa.client.from('jadwal_ujian').select('id, nama, mulai, selesai').order('mulai', ascending: false);
      setState(() { _rows = List<Map<String, dynamic>>.from(r); _loading = false; });
    } catch (e) {
      setState(() { _err = 'Gagal memuat data.'; _loading = false; });
    }
  }

  Future<void> _eksporCsv(String jadwalId, String namaJadwal) async {
    setState(() => _eksporBerjalan = true);
    try {
      final data = await Supa.client.rpc('rekap_nilai_jadwal', params: {'p_jadwal_id': jadwalId});
      final rows = List<Map<String, dynamic>>.from(data);
      final buf = StringBuffer('nama,nisn_nip,kelas,status,nilai,selesai\n');
      for (final r in rows) {
        buf.writeln('${r['nama']},${r['nisn_nip']},${r['kelas'] ?? ''},${r['status']},${r['nilai'] ?? ''},${r['selesai'] ?? ''}');
      }
      final path = await FilePicker.platform.saveFile(
        fileName: 'Rekap Nilai - $namaJadwal.csv',
        bytes: Uint8List.fromList(utf8.encode(buf.toString())),
      );
      if (mounted && path != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Rekap nilai disimpan: $path')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ekspor gagal: $e')));
    }
    setState(() => _eksporBerjalan = false);
  }

  @override
  Widget build(BuildContext context) {
    return StaffScaffold(
      profil: widget.profil,
      title: 'Nilai Ujian',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _err != null
              ? Center(child: Text(_err!))
              : RefreshIndicator(
                  onRefresh: _muat,
                  child: _rows.isEmpty
                      ? ListView(children: const [Padding(padding: EdgeInsets.all(32), child: Center(child: Text('Belum ada data.')))])
                      : ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: _rows.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final r = _rows[i];
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('${r['nama']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                        Text('${r['mulai'] ?? '-'}', style: const TextStyle(color: AppColors.sub, fontSize: 12.5)),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: _eksporBerjalan ? null : () => _eksporCsv(r['id'] as String, r['nama'] as String),
                                    icon: const Icon(Icons.download_outlined),
                                    tooltip: 'Ekspor Rekap Nilai (CSV)',
                                  ),
                                ]),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}
