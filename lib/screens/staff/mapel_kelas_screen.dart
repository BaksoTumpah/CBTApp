import 'package:flutter/material.dart';
import '../../theme.dart';
import '../../models.dart';
import '../../services/supa.dart';
import '../../widgets/staff_scaffold.dart';

class MapelKelasScreen extends StatefulWidget {
  final Profil profil;
  const MapelKelasScreen({super.key, required this.profil});
  @override
  State<MapelKelasScreen> createState() => _MapelKelasScreenState();
}

class _MapelKelasScreenState extends State<MapelKelasScreen> {
  int _tab = 0;
  final _mapelKey = GlobalKey<_MapelTabState>();
  final _kelasKey = GlobalKey<_KelasTabState>();

  @override
  Widget build(BuildContext context) {
    return StaffScaffold(
      profil: widget.profil,
      title: 'Mata Pelajaran & Kelas',
      actions: [
        IconButton(
          tooltip: _tab == 0 ? 'Tambah Mata Pelajaran' : 'Tambah Kelas',
          onPressed: () => _tab == 0 ? _mapelKey.currentState?.tambah() : _kelasKey.currentState?.tambah(),
          icon: const Icon(Icons.add),
        ),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Mata Pelajaran')),
                ButtonSegment(value: 1, label: Text('Kelas')),
              ],
              selected: {_tab},
              onSelectionChanged: (s) => setState(() => _tab = s.first),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [_MapelTab(key: _mapelKey), _KelasTab(key: _kelasKey)],
            ),
          ),
        ],
      ),
    );
  }
}

class _MapelTab extends StatefulWidget {
  const _MapelTab({super.key});
  @override
  State<_MapelTab> createState() => _MapelTabState();
}

class _MapelTabState extends State<_MapelTab> {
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
      final r = await Supa.client.from('mata_pelajaran').select().order('nama');
      setState(() { _rows = List<Map<String, dynamic>>.from(r); _loading = false; });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> tambah({Map<String, dynamic>? data}) async {
    final nama = TextEditingController(text: data?['nama'] ?? '');
    final kode = TextEditingController(text: data?['kode'] ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(data == null ? 'Mata Pelajaran Baru' : 'Ubah Mata Pelajaran'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nama, decoration: const InputDecoration(labelText: 'Nama Mata Pelajaran')),
          const SizedBox(height: 10),
          TextField(controller: kode, decoration: const InputDecoration(labelText: 'Kode (opsional)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok != true || nama.text.trim().isEmpty) return;
    try {
      if (data == null) {
        await Supa.client.from('mata_pelajaran').insert({'nama': nama.text.trim(), 'kode': kode.text.trim().isEmpty ? null : kode.text.trim()});
      } else {
        await Supa.client.from('mata_pelajaran').update({'nama': nama.text.trim(), 'kode': kode.text.trim().isEmpty ? null : kode.text.trim()}).eq('id', data['id']);
      }
      _muat();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
    }
  }

  Future<void> _hapus(String id, String nama) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Hapus "$nama"?'),
        content: const Text('Bank soal dan jadwal yang memakai mata pelajaran ini tidak akan terhapus, hanya tautannya yang dikosongkan.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: AppColors.bad), onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    await Supa.client.from('mata_pelajaran').delete().eq('id', id);
    _muat();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_rows.isEmpty) return const Center(child: Text('Belum ada mata pelajaran. Tekan + untuk menambah.'));
    return RefreshIndicator(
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
              subtitle: r['kode'] != null ? Text('${r['kode']}') : null,
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(onPressed: () => tambah(data: r), icon: const Icon(Icons.edit_outlined, size: 20)),
                IconButton(onPressed: () => _hapus(r['id'] as String, '${r['nama']}'), icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.bad)),
              ]),
            ),
          );
        },
      ),
    );
  }
}

class _KelasTab extends StatefulWidget {
  const _KelasTab({super.key});
  @override
  State<_KelasTab> createState() => _KelasTabState();
}

class _KelasTabState extends State<_KelasTab> {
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
      final r = await Supa.client.from('kelas').select().order('nama');
      setState(() { _rows = List<Map<String, dynamic>>.from(r); _loading = false; });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> tambah({Map<String, dynamic>? data}) async {
    final nama = TextEditingController(text: data?['nama'] ?? '');
    final tingkat = TextEditingController(text: data?['tingkat'] ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(data == null ? 'Kelas Baru' : 'Ubah Kelas'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nama, decoration: const InputDecoration(labelText: 'Nama Kelas (mis. XII IPA 1)')),
          const SizedBox(height: 10),
          TextField(controller: tingkat, decoration: const InputDecoration(labelText: 'Tingkat (opsional, mis. XII)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok != true || nama.text.trim().isEmpty) return;
    try {
      if (data == null) {
        await Supa.client.from('kelas').insert({'nama': nama.text.trim(), 'tingkat': tingkat.text.trim().isEmpty ? null : tingkat.text.trim()});
      } else {
        await Supa.client.from('kelas').update({'nama': nama.text.trim(), 'tingkat': tingkat.text.trim().isEmpty ? null : tingkat.text.trim()}).eq('id', data['id']);
      }
      _muat();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
    }
  }

  Future<void> _kenaikanKelas() async {
    if (_rows.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Minimal perlu 2 kelas untuk memindahkan siswa.')));
      return;
    }
    String dari = _rows.first['id'] as String;
    String ke = _rows[1]['id'] as String;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Kenaikan Kelas Massal'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Semua siswa di kelas asal akan dipindahkan ke kelas tujuan.', style: TextStyle(color: AppColors.sub, fontSize: 13)),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              value: dari,
              decoration: const InputDecoration(labelText: 'Kelas asal'),
              items: [for (final r in _rows) DropdownMenuItem(value: r['id'] as String, child: Text('${r['nama']}'))],
              onChanged: (v) => setS(() => dari = v ?? dari),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: ke,
              decoration: const InputDecoration(labelText: 'Kelas tujuan'),
              items: [for (final r in _rows) DropdownMenuItem(value: r['id'] as String, child: Text('${r['nama']}'))],
              onChanged: (v) => setS(() => ke = v ?? ke),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Pindahkan')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    if (dari == ke) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kelas asal dan tujuan tidak boleh sama.')));
      return;
    }
    try {
      final jumlah = await Supa.client.rpc('naikkan_kelas_massal', params: {'p_dari_kelas': dari, 'p_ke_kelas': ke});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$jumlah siswa berhasil dipindahkan.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
  }

  Future<void> _hapus(String id, String nama) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Hapus "$nama"?'),
        content: const Text('Siswa dan jadwal yang memakai kelas ini tidak akan terhapus, hanya tautannya yang dikosongkan (siswa jadi tanpa kelas, jadwal jadi untuk semua kelas).'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: AppColors.bad), onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    await Supa.client.from('kelas').delete().eq('id', id);
    _muat();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
        child: Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(onPressed: _kenaikanKelas, icon: const Icon(Icons.move_up_outlined), label: const Text('Kenaikan Kelas Massal')),
        ),
      ),
      Expanded(
        child: _rows.isEmpty
            ? const Center(child: Text('Belum ada kelas. Tekan + untuk menambah.\n(Kelas juga otomatis dibuat lewat Sinkronisasi SIAK.)', textAlign: TextAlign.center))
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
                        subtitle: r['tingkat'] != null ? Text('Tingkat ${r['tingkat']}') : null,
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(onPressed: () => tambah(data: r), icon: const Icon(Icons.edit_outlined, size: 20)),
                          IconButton(onPressed: () => _hapus(r['id'] as String, '${r['nama']}'), icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.bad)),
                        ]),
                      ),
                    );
                  },
                ),
              ),
      ),
    ]);
  }
}
