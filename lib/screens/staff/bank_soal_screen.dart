import 'dart:convert';
import 'package:excel_plus/excel_plus.dart' hide Border, TextSpan;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../theme.dart';
import '../../models.dart';
import '../../services/supa.dart';
import '../../widgets/staff_scaffold.dart';
import 'soal_screen.dart';

class BankSoalScreen extends StatefulWidget {
  final Profil profil;
  const BankSoalScreen({super.key, required this.profil});
  @override
  State<BankSoalScreen> createState() => _BankSoalScreenState();
}

class _BankSoalScreenState extends State<BankSoalScreen> {
  List<Map<String, dynamic>> _rows = [];
  List<Map<String, dynamic>> _mapelList = [];
  bool _loading = true;
  String? _err;
  bool _imporBerjalan = false;
  String _q = '';
  String? _mapelFilter;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() { _loading = true; _err = null; });
    try {
      final r = await Supa.client.from('bank_soal').select('id, judul, created_at, mapel_id, mata_pelajaran(nama), profil(nama)').order('created_at', ascending: false);
      final m = await Supa.client.from('mata_pelajaran').select('id, nama').order('nama');
      setState(() {
        _rows = List<Map<String, dynamic>>.from(r);
        _mapelList = List<Map<String, dynamic>>.from(m);
        _loading = false;
      });
    } catch (e) {
      setState(() { _err = 'Gagal memuat data.'; _loading = false; });
    }
  }

  List<Map<String, dynamic>> get _rowsTersaring => _rows.where((r) {
        final cocokQ = _q.isEmpty || '${r['judul']}'.toLowerCase().contains(_q.toLowerCase());
        final cocokMapel = _mapelFilter == null || r['mapel_id'] == _mapelFilter;
        return cocokQ && cocokMapel;
      }).toList();

  Future<void> _tambahBank() async {
    final judul = TextEditingController();
    final mapel = await Supa.client.from('mata_pelajaran').select();
    final mapelList = List<Map<String, dynamic>>.from(mapel);
    String? mapelId = mapelList.isNotEmpty ? mapelList.first['id'] as String : null;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Bank Soal Baru'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: judul, decoration: const InputDecoration(labelText: 'Judul')),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: mapelId,
              decoration: const InputDecoration(labelText: 'Mata Pelajaran'),
              items: [for (final m in mapelList) DropdownMenuItem(value: m['id'] as String, child: Text(m['nama']))],
              onChanged: (v) => setS(() => mapelId = v),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );
    if (ok != true || judul.text.trim().isEmpty) return;
    await Supa.client.from('bank_soal').insert({'judul': judul.text.trim(), 'mapel_id': mapelId, 'dibuat_oleh': widget.profil.id});
    _muat();
  }

  List<List<String>> _bacaBarisDariCsv(List<int> bytes) {
    final teks = utf8.decode(bytes);
    final baris = teks.split(RegExp(r'\r?\n')).where((l) => l.trim().isNotEmpty).toList();
    return baris.map((b) => b.split(',').map((e) => e.trim()).toList()).toList();
  }

  List<List<String>> _bacaBarisDariXlsx(List<int> bytes) {
    final buku = Excel.decodeBytes(bytes);
    final sheet = buku.tables[buku.tables.keys.first];
    if (sheet == null) return [];
    final hasil = <List<String>>[];
    for (final baris in sheet.rows) {
      final kolom = baris.map((sel) => (sel?.value?.toString() ?? '').trim()).toList();
      if (kolom.every((k) => k.isEmpty)) continue;
      hasil.add(kolom);
    }
    return hasil;
  }

  Future<void> _imporCsv(String bankId) async {
    final hasil = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['csv', 'xlsx', 'xls'], withData: true);
    if (hasil == null || hasil.files.single.bytes == null) return;
    final namaFile = hasil.files.single.name.toLowerCase();
    setState(() => _imporBerjalan = true);
    try {
      final bytes = hasil.files.single.bytes!;
      final baris = namaFile.endsWith('.xlsx') || namaFile.endsWith('.xls') ? _bacaBarisDariXlsx(bytes) : _bacaBarisDariCsv(bytes);
      if (baris.length < 2) return;
      final header = baris.first.map((e) => e.toLowerCase()).toList();
      final soalBaru = <Map<String, dynamic>>[];
      for (final kolom in baris.skip(1)) {
        final item = <String, String>{};
        for (var i = 0; i < header.length && i < kolom.length; i++) {
          item[header[i]] = kolom[i].trim();
        }
        final tipe = item['tipe'] ?? 'pilihan_ganda';
        List<Map<String, String>>? opsi;
        if (tipe == 'pilihan_ganda') {
          opsi = [];
          for (final kode in ['a', 'b', 'c', 'd']) {
            final teksOpsi = item['opsi_$kode'];
            if (teksOpsi != null && teksOpsi.isNotEmpty) opsi.add({'kode': kode.toUpperCase(), 'teks': teksOpsi});
          }
        }
        soalBaru.add({
          'bank_id': bankId,
          'nomor': int.tryParse(item['nomor'] ?? '') ?? (soalBaru.length + 1),
          'tipe': tipe,
          'teks': item['teks'] ?? '',
          'opsi': opsi,
          'kunci': item['kunci'],
          'bobot': double.tryParse(item['bobot'] ?? '1') ?? 1,
        });
      }
      await Supa.client.from('soal').insert(soalBaru);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${soalBaru.length} soal berhasil diimpor')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Impor gagal: $e')));
    }
    setState(() => _imporBerjalan = false);
  }

  Future<void> _lihatStatistik(String bankId, String judul) async {
    final data = await Supa.client.rpc('statistik_butir_soal', params: {'p_bank_id': bankId});
    final rows = List<Map<String, dynamic>>.from(data);
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Statistik: $judul'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              if (rows.isEmpty) const Text('Belum ada jawaban siswa untuk soal ini.'),
              for (final r in rows)
                ListTile(
                  dense: true,
                  title: Text('Soal nomor ${r['nomor']}'),
                  subtitle: Text('Benar: ${r['jumlah_benar']} · Salah: ${r['jumlah_salah']} · Tingkat kesulitan: ${r['persentase_benar']}%'),
                ),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Tutup'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StaffScaffold(
      profil: widget.profil,
      title: 'Bank Soal',
      actions: [IconButton(onPressed: _tambahBank, icon: const Icon(Icons.add))],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _err != null
              ? Center(child: Text(_err!))
              : Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                    child: TextField(
                      decoration: const InputDecoration(labelText: 'Cari judul bank soal', prefixIcon: Icon(Icons.search)),
                      onChanged: (v) => setState(() => _q = v),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                    child: DropdownButtonFormField<String?>(
                      value: _mapelFilter,
                      decoration: const InputDecoration(labelText: 'Mata pelajaran'),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('Semua mata pelajaran')),
                        for (final m in _mapelList) DropdownMenuItem(value: m['id'] as String, child: Text('${m['nama']}')),
                      ],
                      onChanged: (v) => setState(() => _mapelFilter = v),
                    ),
                  ),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _muat,
                      child: _rowsTersaring.isEmpty
                          ? ListView(children: const [Padding(padding: EdgeInsets.all(32), child: Center(child: Text('Belum ada data.')))])
                          : ListView.separated(
                              padding: const EdgeInsets.all(14),
                              itemCount: _rowsTersaring.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 8),
                              itemBuilder: (_, i) {
                                final r = _rowsTersaring[i];
                            return Card(
                              child: InkWell(
                                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                                  builder: (_) => SoalScreen(bankId: r['id'] as String, judulBank: r['judul'] as String),
                                )),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(children: [
                                        Expanded(child: Text('${r['judul']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                                        const Icon(Icons.chevron_right, color: AppColors.sub),
                                      ]),
                                      Text('${r['mata_pelajaran']?['nama'] ?? '-'} · dibuat oleh ${r['profil']?['nama'] ?? '-'}', style: const TextStyle(color: AppColors.sub, fontSize: 12.5)),
                                      const SizedBox(height: 10),
                                      Wrap(spacing: 8, children: [
                                        OutlinedButton.icon(
                                          onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                                            builder: (_) => SoalScreen(bankId: r['id'] as String, judulBank: r['judul'] as String),
                                          )),
                                          icon: const Icon(Icons.list_alt_outlined, size: 18),
                                          label: const Text('Kelola Soal'),
                                        ),
                                        OutlinedButton.icon(
                                          onPressed: _imporBerjalan ? null : () => _imporCsv(r['id'] as String),
                                          icon: const Icon(Icons.upload_file_outlined, size: 18),
                                          label: const Text('Impor CSV/Excel'),
                                        ),
                                        OutlinedButton.icon(
                                          onPressed: () => _lihatStatistik(r['id'] as String, r['judul'] as String),
                                          icon: const Icon(Icons.bar_chart_outlined, size: 18),
                                          label: const Text('Statistik'),
                                        ),
                                      ]),
                                    ],
                                  ),
                                ),
                              ),
                            );
                              },
                            ),
                    ),
                  ),
                ]),
    );
  }
}
