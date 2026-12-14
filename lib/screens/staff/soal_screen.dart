import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions;
import '../../theme.dart';
import '../../services/supa.dart';

const kJenisSoal = {
  'pilihan_ganda': 'Pilihan Ganda',
  'pilihan_ganda_kompleks': 'Pilihan Ganda (Jawaban Lebih dari Satu)',
  'isian_singkat': 'Isian Singkat',
  'menjodohkan': 'Menjodohkan',
  'benar_salah': 'Benar / Salah',
  'esai': 'Esai',
};

class SoalScreen extends StatefulWidget {
  final String bankId;
  final String judulBank;
  const SoalScreen({super.key, required this.bankId, required this.judulBank});
  @override
  State<SoalScreen> createState() => _SoalScreenState();
}

class _SoalScreenState extends State<SoalScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String _q = '';

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() => _loading = true);
    final r = await Supa.client.from('soal').select().eq('bank_id', widget.bankId).order('nomor');
    setState(() {
      _rows = List<Map<String, dynamic>>.from(r);
      _loading = false;
    });
  }

  List<Map<String, dynamic>> get _rowsTersaring => _q.isEmpty
      ? _rows
      : _rows.where((r) {
          final q = _q.toLowerCase();
          return '${r['teks']}'.toLowerCase().contains(q) || '${r['tag'] ?? ''}'.toLowerCase().contains(q);
        }).toList();

  Future<void> _hapus(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus soal?'),
        content: const Text('Soal ini akan dihapus permanen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), style: ElevatedButton.styleFrom(backgroundColor: AppColors.bad), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    await Supa.client.from('soal').delete().eq('id', id);
    _muat();
  }

  Future<void> _bukaForm({Map<String, dynamic>? existing}) async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => _SoalFormScreen(bankId: widget.bankId, existing: existing, nomorBerikut: _rows.length + 1),
    ));
    if (ok == true) _muat();
  }

  String _cuplikan(Map<String, dynamic> r) {
    final t = (r['teks'] as String? ?? '').replaceAll('\n', ' ');
    return t.length > 80 ? '${t.substring(0, 80)}…' : t;
  }

  Future<void> _pengaturanBobot() async {
    if (_rows.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Belum ada soal di bank ini.')));
      return;
    }
    final jenisAda = _rows.map((r) => r['tipe'] as String).toSet().toList();
    String mode = 'sama_rata'; // sama_rata | custom_jenis
    final sameCtrl = TextEditingController(text: '1');
    final Map<String, TextEditingController> perJenisCtrl = {
      for (final t in jenisAda) t: TextEditingController(text: '1'),
    };

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Pengaturan Bobot Soal'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                value: 'sama_rata',
                groupValue: mode,
                onChanged: (v) => setS(() => mode = v!),
                title: const Text('Sama rata'),
                subtitle: const Text('Semua soal di bank ini dapat bobot yang sama.', style: TextStyle(fontSize: 12)),
              ),
              if (mode == 'sama_rata')
                Padding(
                  padding: const EdgeInsets.only(left: 12, bottom: 8),
                  child: TextField(
                    controller: sameCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Bobot untuk semua soal', border: OutlineInputBorder(), isDense: true),
                  ),
                ),
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                value: 'custom_jenis',
                groupValue: mode,
                onChanged: (v) => setS(() => mode = v!),
                title: const Text('Custom per jenis soal'),
                subtitle: const Text('Atur bobot berbeda untuk tiap jenis soal (mis. Esai lebih besar dari Pilihan Ganda).', style: TextStyle(fontSize: 12)),
              ),
              if (mode == 'custom_jenis')
                Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Column(children: [
                    for (final t in jenisAda)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(children: [
                          Expanded(child: Text(kJenisSoal[t] ?? t, style: const TextStyle(fontSize: 13))),
                          SizedBox(
                            width: 70,
                            child: TextField(
                              controller: perJenisCtrl[t],
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                            ),
                          ),
                        ]),
                      ),
                  ]),
                ),
              const SizedBox(height: 4),
              const Text(
                'Nilai akhir tetap otomatis diskalakan ke 0-100 berdasarkan total bobot. '
                'Bobot tiap soal masih bisa diubah manual lagi lewat layar edit soal setelah ini.',
                style: TextStyle(fontSize: 11.5, color: AppColors.sub),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Terapkan')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      if (mode == 'sama_rata') {
        final v = double.tryParse(sameCtrl.text) ?? 1;
        await Supa.client.from('soal').update({'bobot': v}).eq('bank_id', widget.bankId);
      } else {
        for (final t in jenisAda) {
          final v = double.tryParse(perJenisCtrl[t]!.text) ?? 1;
          await Supa.client.from('soal').update({'bobot': v}).eq('bank_id', widget.bankId).eq('tipe', t);
        }
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bobot soal diterapkan.')));
      _muat();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menerapkan bobot: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.judulBank), actions: [
        IconButton(onPressed: _pengaturanBobot, icon: const Icon(Icons.balance_outlined), tooltip: 'Pengaturan Bobot Soal'),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _bukaForm(),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Soal'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                child: TextField(
                  decoration: const InputDecoration(labelText: 'Cari teks soal / tag', prefixIcon: Icon(Icons.search), isDense: true),
                  onChanged: (v) => setState(() => _q = v),
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _muat,
                  child: _rowsTersaring.isEmpty
                      ? ListView(children: const [Padding(padding: EdgeInsets.all(32), child: Center(child: Text('Belum ada soal. Tambahkan secara manual atau impor dari Excel/CSV.')))])
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(14, 10, 14, 90),
                          itemCount: _rowsTersaring.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final r = _rowsTersaring[i];
                            final tag = r['tag'] as String?;
                            return Card(
                              child: ListTile(
                                onTap: () => _bukaForm(existing: r),
                                leading: CircleAvatar(backgroundColor: AppColors.accent, child: Text('${r['nomor']}', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700))),
                                title: Text(_cuplikan(r)),
                                subtitle: Text('${kJenisSoal[r['tipe']] ?? r['tipe']} · Bobot ${r['bobot']}'
                                    '${(r['gambar_url'] as String?)?.isNotEmpty == true ? ' · gambar' : ''}'
                                    '${tag != null && tag.isNotEmpty ? ' · $tag' : ''}'),
                                trailing: IconButton(icon: const Icon(Icons.delete_outline, color: AppColors.bad), onPressed: () => _hapus(r['id'] as String)),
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

class _SoalFormScreen extends StatefulWidget {
  final String bankId;
  final Map<String, dynamic>? existing;
  final int nomorBerikut;
  const _SoalFormScreen({required this.bankId, this.existing, required this.nomorBerikut});
  @override
  State<_SoalFormScreen> createState() => _SoalFormScreenState();
}

class _SoalFormScreenState extends State<_SoalFormScreen> {
  late String _tipe;
  final _teksCtrl = TextEditingController();
  final _bobotCtrl = TextEditingController(text: '1');
  final _nomorCtrl = TextEditingController();
  final _tagCtrl = TextEditingController();
  String? _gambarUrl;
  bool _mengunggah = false;
  bool _menyimpan = false;

  // pilihan_ganda / kompleks
  List<Map<String, TextEditingController>> _opsiPg = [];
  final Set<String> _kunciPgSet = {};

  // isian_singkat
  final _kunciIsianCtrl = TextEditingController();

  // benar_salah
  String _kunciBs = 'benar';

  // esai
  final _rubrikCtrl = TextEditingController();

  // menjodohkan
  List<TextEditingController> _kiriCtrl = [];
  List<TextEditingController> _kananCtrl = [];
  Map<String, String> _pasangan = {}; // kode kiri -> kode kanan

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _tipe = e?['tipe'] as String? ?? 'pilihan_ganda';
    _teksCtrl.text = e?['teks'] as String? ?? '';
    _bobotCtrl.text = '${e?['bobot'] ?? 1}';
    _nomorCtrl.text = '${e?['nomor'] ?? widget.nomorBerikut}';
    _gambarUrl = e?['gambar_url'] as String?;
    _tagCtrl.text = e?['tag'] as String? ?? '';

    final opsi = e?['opsi'];
    final kunci = e?['kunci'] as String?;

    if (_tipe == 'pilihan_ganda' || _tipe == 'pilihan_ganda_kompleks') {
      if (opsi is List && opsi.isNotEmpty) {
        _opsiPg = opsi.map((o) => {'kode': TextEditingController(text: o['kode']), 'teks': TextEditingController(text: o['teks'])}).toList();
      } else {
        _opsiPg = [for (final k in ['A', 'B', 'C', 'D']) {'kode': TextEditingController(text: k), 'teks': TextEditingController()}];
      }
      if (kunci != null) _kunciPgSet.addAll(kunci.split(',').map((s) => s.trim().toUpperCase()));
    } else if (_tipe == 'isian_singkat') {
      _kunciIsianCtrl.text = kunci ?? '';
    } else if (_tipe == 'benar_salah') {
      _kunciBs = (kunci ?? 'benar').toLowerCase();
    } else if (_tipe == 'esai') {
      _rubrikCtrl.text = kunci ?? '';
    } else if (_tipe == 'menjodohkan') {
      if (opsi is Map) {
        _kiriCtrl = ((opsi['kiri'] as List?) ?? []).map((o) => TextEditingController(text: o['teks'])).toList();
        _kananCtrl = ((opsi['kanan'] as List?) ?? []).map((o) => TextEditingController(text: o['teks'])).toList();
      }
      if (_kiriCtrl.isEmpty) _kiriCtrl = [TextEditingController(), TextEditingController()];
      if (_kananCtrl.isEmpty) _kananCtrl = [TextEditingController(), TextEditingController()];
      if (kunci != null && kunci.isNotEmpty) {
        try {
          _pasangan = Map<String, String>.from(jsonDecode(kunci) as Map);
        } catch (_) {}
      }
    }
  }

  void _gantiTipe(String? v) {
    if (v == null) return;
    setState(() {
      _tipe = v;
      if ((v == 'pilihan_ganda' || v == 'pilihan_ganda_kompleks') && _opsiPg.isEmpty) {
        _opsiPg = [for (final k in ['A', 'B', 'C', 'D']) {'kode': TextEditingController(text: k), 'teks': TextEditingController()}];
      }
      if (v == 'menjodohkan' && (_kiriCtrl.isEmpty || _kananCtrl.isEmpty)) {
        _kiriCtrl = [TextEditingController(), TextEditingController()];
        _kananCtrl = [TextEditingController(), TextEditingController()];
      }
    });
  }

  Future<void> _pilihGambar() async {
    final hasil = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    if (hasil == null || hasil.files.single.bytes == null) return;
    setState(() => _mengunggah = true);
    try {
      final f = hasil.files.single;
      final ext = (f.extension ?? 'jpg').toLowerCase();
      final nama = 'soal_${DateTime.now().millisecondsSinceEpoch}.$ext';
      await Supa.client.storage.from('soal_gambar').uploadBinary(nama, f.bytes!, fileOptions: FileOptions(contentType: 'image/$ext', upsert: true));
      final url = Supa.client.storage.from('soal_gambar').getPublicUrl(nama);
      setState(() => _gambarUrl = url);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal unggah gambar: $e')));
    }
    if (mounted) setState(() => _mengunggah = false);
  }

  String? _validasi() {
    if (_teksCtrl.text.trim().isEmpty) return 'Teks soal wajib diisi.';
    if (_tipe == 'pilihan_ganda' && _kunciPgSet.length != 1) return 'Pilih tepat satu jawaban benar.';
    if (_tipe == 'pilihan_ganda_kompleks' && _kunciPgSet.isEmpty) return 'Pilih minimal satu jawaban benar.';
    if ((_tipe == 'pilihan_ganda' || _tipe == 'pilihan_ganda_kompleks')) {
      for (final o in _opsiPg) {
        if (o['teks']!.text.trim().isEmpty) return 'Semua pilihan jawaban wajib diisi.';
      }
    }
    if (_tipe == 'isian_singkat' && _kunciIsianCtrl.text.trim().isEmpty) return 'Kunci jawaban wajib diisi.';
    if (_tipe == 'menjodohkan') {
      for (final c in [..._kiriCtrl, ..._kananCtrl]) {
        if (c.text.trim().isEmpty) return 'Semua item kiri/kanan wajib diisi.';
      }
      if (_pasangan.length != _kiriCtrl.length) return 'Setiap item kiri harus punya pasangan di kanan.';
    }
    return null;
  }

  Future<void> _simpan() async {
    final err = _validasi();
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    setState(() => _menyimpan = true);
    dynamic opsi;
    String? kunci;
    switch (_tipe) {
      case 'pilihan_ganda':
      case 'pilihan_ganda_kompleks':
        opsi = [for (final o in _opsiPg) {'kode': o['kode']!.text.trim().toUpperCase(), 'teks': o['teks']!.text.trim()}];
        kunci = (_kunciPgSet.toList()..sort()).join(',');
        break;
      case 'isian_singkat':
        kunci = _kunciIsianCtrl.text.trim();
        break;
      case 'benar_salah':
        kunci = _kunciBs;
        break;
      case 'esai':
        kunci = _rubrikCtrl.text.trim();
        break;
      case 'menjodohkan':
        final kiri = [for (var i = 0; i < _kiriCtrl.length; i++) {'kode': '${i + 1}', 'teks': _kiriCtrl[i].text.trim()}];
        final kanan = [for (var i = 0; i < _kananCtrl.length; i++) {'kode': String.fromCharCode(65 + i), 'teks': _kananCtrl[i].text.trim()}];
        opsi = {'kiri': kiri, 'kanan': kanan};
        kunci = jsonEncode(_pasangan);
        break;
    }
    final payload = {
      'bank_id': widget.bankId,
      'nomor': int.tryParse(_nomorCtrl.text) ?? widget.nomorBerikut,
      'tipe': _tipe,
      'teks': _teksCtrl.text.trim(),
      'gambar_url': _gambarUrl,
      'opsi': opsi,
      'kunci': kunci,
      'bobot': double.tryParse(_bobotCtrl.text) ?? 1,
      'tag': _tagCtrl.text.trim().isEmpty ? null : _tagCtrl.text.trim(),
    };
    try {
      if (widget.existing != null) {
        await Supa.client.from('soal').update(payload).eq('id', widget.existing!['id'] as String);
      } else {
        await Supa.client.from('soal').insert(payload);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
    }
    if (mounted) setState(() => _menyimpan = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing != null ? 'Ubah Soal' : 'Tambah Soal'),
        actions: [
          TextButton(
            onPressed: _menyimpan ? null : _simpan,
            child: _menyimpan ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Simpan', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<String>(
            value: _tipe,
            decoration: const InputDecoration(labelText: 'Jenis Soal', border: OutlineInputBorder()),
            items: [for (final e in kJenisSoal.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: _gantiTipe,
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: TextField(controller: _nomorCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nomor', border: OutlineInputBorder()))),
            const SizedBox(width: 10),
            Expanded(child: TextField(controller: _bobotCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Bobot Nilai', border: OutlineInputBorder()))),
          ]),
          const SizedBox(height: 12),
          TextField(controller: _teksCtrl, maxLines: 4, decoration: const InputDecoration(labelText: 'Teks Soal', border: OutlineInputBorder(), alignLabelWithHint: true)),
          const SizedBox(height: 12),
          TextField(controller: _tagCtrl, decoration: const InputDecoration(labelText: 'Tag / Kategori (opsional, mis. Bab 1, HOTS)', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          _blokGambar(),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 8),
          _formTipe(),
        ],
      ),
    );
  }

  Widget _blokGambar() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Gambar / Diagram (opsional)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
      const SizedBox(height: 8),
      if (_gambarUrl != null && _gambarUrl!.isNotEmpty)
        Stack(children: [
          ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(_gambarUrl!, height: 140, fit: BoxFit.contain)),
          Positioned(
            right: 4, top: 4,
            child: InkWell(onTap: () => setState(() => _gambarUrl = null), child: const CircleAvatar(radius: 14, backgroundColor: AppColors.bad, child: Icon(Icons.close, size: 16, color: Colors.white))),
          ),
        ])
      else
        OutlinedButton.icon(
          onPressed: _mengunggah ? null : _pilihGambar,
          icon: _mengunggah ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.image_outlined),
          label: Text(_mengunggah ? 'Mengunggah…' : 'Unggah Gambar'),
        ),
    ]);
  }

  Widget _formTipe() {
    switch (_tipe) {
      case 'pilihan_ganda':
      case 'pilihan_ganda_kompleks':
        final kompleks = _tipe == 'pilihan_ganda_kompleks';
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(kompleks ? 'Pilihan Jawaban (centang semua yang benar)' : 'Pilihan Jawaban (pilih satu yang benar)', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(height: 8),
          ..._opsiPg.map((o) {
            final kode = o['kode']!.text.trim().toUpperCase();
            final benar = _kunciPgSet.contains(kode);
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                SizedBox(
                  width: 52,
                  child: TextField(
                    controller: o['kode'],
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                    decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(vertical: 12)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: o['teks'], decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(), hintText: 'Teks pilihan'))),
                Checkbox(
                  value: benar,
                  onChanged: (v) => setState(() {
                    if (!kompleks) _kunciPgSet.clear();
                    v == true ? _kunciPgSet.add(kode) : _kunciPgSet.remove(kode);
                  }),
                ),
                IconButton(icon: const Icon(Icons.remove_circle_outline, size: 20), onPressed: _opsiPg.length <= 2 ? null : () => setState(() => _opsiPg.remove(o))),
              ]),
            );
          }),
          TextButton.icon(
            onPressed: () => setState(() => _opsiPg.add({'kode': TextEditingController(text: String.fromCharCode(65 + _opsiPg.length)), 'teks': TextEditingController()})),
            icon: const Icon(Icons.add), label: const Text('Tambah Pilihan'),
          ),
        ]);
      case 'isian_singkat':
        return TextField(controller: _kunciIsianCtrl, decoration: const InputDecoration(labelText: 'Kunci Jawaban', border: OutlineInputBorder(), helperText: 'Dicocokkan tanpa membedakan besar/kecil huruf dan spasi.'));
      case 'benar_salah':
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Kunci Jawaban', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(height: 6),
          SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'benar', label: Text('Benar')), ButtonSegment(value: 'salah', label: Text('Salah'))],
            selected: {_kunciBs},
            onSelectionChanged: (s) => setState(() => _kunciBs = s.first),
          ),
        ]);
      case 'esai':
        return TextField(controller: _rubrikCtrl, maxLines: 4, decoration: const InputDecoration(labelText: 'Pedoman/Rubrik Penilaian (untuk guru, tidak terlihat siswa)', border: OutlineInputBorder(), alignLabelWithHint: true));
      case 'menjodohkan':
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Item Kiri', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(height: 8),
          ..._kiriCtrl.asMap().entries.map((e) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  SizedBox(width: 24, child: Text('${e.key + 1}.')),
                  Expanded(child: TextField(controller: e.value, decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()))),
                  IconButton(icon: const Icon(Icons.remove_circle_outline, size: 20), onPressed: _kiriCtrl.length <= 2 ? null : () => setState(() => _kiriCtrl.removeAt(e.key))),
                ]),
              )),
          TextButton.icon(onPressed: () => setState(() => _kiriCtrl.add(TextEditingController())), icon: const Icon(Icons.add), label: const Text('Tambah Item Kiri')),
          const SizedBox(height: 14),
          const Text('Item Kanan (jawaban)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(height: 8),
          ..._kananCtrl.asMap().entries.map((e) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  SizedBox(width: 24, child: Text(String.fromCharCode(65 + e.key))),
                  Expanded(child: TextField(controller: e.value, decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()))),
                  IconButton(icon: const Icon(Icons.remove_circle_outline, size: 20), onPressed: _kananCtrl.length <= 2 ? null : () => setState(() => _kananCtrl.removeAt(e.key))),
                ]),
              )),
          TextButton.icon(onPressed: () => setState(() => _kananCtrl.add(TextEditingController())), icon: const Icon(Icons.add), label: const Text('Tambah Item Kanan')),
          const SizedBox(height: 14),
          const Text('Jodohkan (kunci jawaban)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(height: 8),
          ..._kiriCtrl.asMap().entries.map((e) {
            final kodeKiri = '${e.key + 1}';
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Expanded(child: Text('${e.key + 1}. ${e.value.text.isEmpty ? '(kosong)' : e.value.text}', overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 8),
                DropdownButton<String>(
                  value: _pasangan[kodeKiri],
                  hint: const Text('Pilih'),
                  items: [for (var i = 0; i < _kananCtrl.length; i++) DropdownMenuItem(value: String.fromCharCode(65 + i), child: Text(String.fromCharCode(65 + i)))],
                  onChanged: (v) => setState(() {
                    if (v == null) {
                      _pasangan.remove(kodeKiri);
                    } else {
                      _pasangan[kodeKiri] = v;
                    }
                  }),
                ),
              ]),
            );
          }),
        ]);
      default:
        return const SizedBox();
    }
  }
}
