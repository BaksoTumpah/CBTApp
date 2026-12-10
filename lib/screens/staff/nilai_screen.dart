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

  void _bukaDetail(String jadwalId, String nama) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => _DetailNilaiScreen(jadwalId: jadwalId, namaJadwal: nama)));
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
                              child: InkWell(
                                onTap: () => _bukaDetail(r['id'] as String, '${r['nama']}'),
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
                                    const Icon(Icons.chevron_right, color: AppColors.sub),
                                  ]),
                                ),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}

class _DetailNilaiScreen extends StatefulWidget {
  final String jadwalId;
  final String namaJadwal;
  const _DetailNilaiScreen({required this.jadwalId, required this.namaJadwal});
  @override
  State<_DetailNilaiScreen> createState() => _DetailNilaiScreenState();
}

class _DetailNilaiScreenState extends State<_DetailNilaiScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() => _loading = true);
    try {
      final r = await Supa.client.rpc('rekap_nilai_jadwal', params: {'p_jadwal_id': widget.jadwalId});
      setState(() { _rows = List<Map<String, dynamic>>.from(r); _loading = false; });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  String _labelStatus(Map<String, dynamic> r) {
    if (r['status'] == 'berlangsung') return 'Sedang mengerjakan';
    if (r['status'] == 'didiskualifikasi') return 'Didiskualifikasi';
    if (r['nilai'] == null) return 'Menunggu koreksi esai';
    return 'Selesai';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.namaJadwal, overflow: TextOverflow.ellipsis),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _KoreksiEsaiScreen(jadwalId: widget.jadwalId))).then((_) => _muat()),
            icon: const Icon(Icons.edit_note_outlined, color: Colors.white),
            label: const Text('Koreksi Esai', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _rows.isEmpty
              ? const Center(child: Text('Belum ada siswa yang mengerjakan.'))
              : RefreshIndicator(
                  onRefresh: _muat,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(14),
                    itemCount: _rows.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final r = _rows[i];
                      return Card(
                        child: ListTile(
                          title: Text('${r['nama']}'),
                          subtitle: Text('${r['nisn_nip']} · ${r['kelas'] ?? '-'} · ${_labelStatus(r)}', style: const TextStyle(fontSize: 12.5)),
                          trailing: Text(
                            r['nilai'] != null ? '${r['nilai']}' : '-',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: AppColors.accent),
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}

class _KoreksiEsaiScreen extends StatefulWidget {
  final String jadwalId;
  const _KoreksiEsaiScreen({required this.jadwalId});
  @override
  State<_KoreksiEsaiScreen> createState() => _KoreksiEsaiScreenState();
}

class _KoreksiEsaiScreenState extends State<_KoreksiEsaiScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  final Map<String, TextEditingController> _skorCtrl = {};

  @override
  void initState() {
    super.initState();
    _muat();
  }

  @override
  void dispose() {
    for (final c in _skorCtrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _muat() async {
    setState(() => _loading = true);
    try {
      final r = await Supa.client.rpc('ambil_esai_untuk_koreksi', params: {'p_jadwal_id': widget.jadwalId});
      final rows = List<Map<String, dynamic>>.from(r);
      for (final row in rows) {
        final key = '${row['sesi_id']}_${row['soal_id']}';
        _skorCtrl.putIfAbsent(key, () => TextEditingController(text: row['skor'] != null ? '${row['skor']}' : ''));
      }
      setState(() { _rows = rows; _loading = false; });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _simpanSkor(Map<String, dynamic> row) async {
    final key = '${row['sesi_id']}_${row['soal_id']}';
    final teks = _skorCtrl[key]?.text.trim() ?? '';
    final skor = double.tryParse(teks);
    final bobot = (row['bobot'] as num).toDouble();
    if (skor == null || skor < 0 || skor > bobot) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Isi skor antara 0 dan $bobot')));
      return;
    }
    try {
      await Supa.client.rpc('nilai_esai', params: {'p_sesi_id': row['sesi_id'], 'p_soal_id': row['soal_id'], 'p_skor': skor});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Skor disimpan')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final grup = <String, List<Map<String, dynamic>>>{};
    for (final r in _rows) {
      grup.putIfAbsent('${r['nama_siswa']}', () => []).add(r);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Koreksi Jawaban Esai')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _rows.isEmpty
              ? const Center(child: Text('Tidak ada soal esai pada jadwal ini.'))
              : ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    for (final entry in grup.entries)
                      Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ExpansionTile(
                          title: Text(entry.key, style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text('${entry.value.where((e) => e['skor'] != null).length}/${entry.value.length} soal sudah dinilai', style: const TextStyle(fontSize: 12)),
                          children: [
                            for (final row in entry.value)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text('No. ${row['nomor']}. ${row['teks']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                                  const SizedBox(height: 6),
                                  if ((row['kunci'] ?? '').toString().isNotEmpty) ...[
                                    Text('Rubrik/Kunci: ${row['kunci']}', style: const TextStyle(color: AppColors.sub, fontSize: 12.5, fontStyle: FontStyle.italic)),
                                    const SizedBox(height: 6),
                                  ],
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(color: AppColors.bg, border: Border.all(color: AppColors.line), borderRadius: BorderRadius.circular(6)),
                                    child: Text((row['jawaban'] ?? '(belum dijawab)').toString()),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(children: [
                                    Expanded(
                                      child: TextField(
                                        controller: _skorCtrl['${row['sesi_id']}_${row['soal_id']}'],
                                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                        decoration: InputDecoration(labelText: 'Skor (maks ${row['bobot']})', isDense: true),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    ElevatedButton(onPressed: () => _simpanSkor(row), child: const Text('Simpan')),
                                  ]),
                                ]),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
    );
  }
}
