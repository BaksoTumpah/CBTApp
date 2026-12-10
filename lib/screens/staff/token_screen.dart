import 'dart:math';
import 'package:flutter/material.dart';
import '../../theme.dart';
import '../../models.dart';
import '../../services/supa.dart';
import '../../widgets/staff_scaffold.dart';

class TokenScreen extends StatefulWidget {
  final Profil profil;
  const TokenScreen({super.key, required this.profil});
  @override
  State<TokenScreen> createState() => _TokenScreenState();
}

class _TokenScreenState extends State<TokenScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String? _err;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() { _loading = true; _err = null; });
    try {
      final r = await Supa.client.from('token_ujian').select('id, kode, aktif, jadwal_ujian(nama)').order('created_at', ascending: false);
      setState(() { _rows = List<Map<String, dynamic>>.from(r); _loading = false; });
    } catch (e) {
      setState(() { _err = 'Gagal memuat data.'; _loading = false; });
    }
  }

  String _buatKode() {
    const huruf = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = Random.secure();
    return List.generate(6, (_) => huruf[rnd.nextInt(huruf.length)]).join();
  }

  Future<void> _tambah() async {
    final jadwalRes = await Supa.client.from('jadwal_ujian').select('id, nama').order('mulai', ascending: false).limit(100);
    final jadwalList = List<Map<String, dynamic>>.from(jadwalRes);
    if (jadwalList.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Buat jadwal ujian dulu sebelum membuat token.')));
      return;
    }
    String jadwalId = jadwalList.first['id'] as String;
    final kode = TextEditingController(text: _buatKode());
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Token Ujian Baru'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            DropdownButtonFormField<String>(
              value: jadwalId,
              decoration: const InputDecoration(labelText: 'Untuk Jadwal'),
              items: [for (final j in jadwalList) DropdownMenuItem(value: j['id'] as String, child: Text('${j['nama']}', overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setS(() => jadwalId = v ?? jadwalId),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: kode,
              decoration: InputDecoration(
                labelText: 'Kode Token',
                suffixIcon: IconButton(icon: const Icon(Icons.autorenew), onPressed: () => setS(() => kode.text = _buatKode())),
              ),
            ),
            const SizedBox(height: 6),
            const Text('Bagikan kode ini ke siswa secara lisan/tertulis saat ujian dimulai. Siswa wajib memasukkan kode ini sebelum bisa mengerjakan jadwal tersebut.', style: TextStyle(color: AppColors.sub, fontSize: 12.5)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );
    if (ok != true || kode.text.trim().isEmpty) return;
    try {
      await Supa.client.from('token_ujian').insert({'jadwal_id': jadwalId, 'kode': kode.text.trim().toUpperCase()});
      _muat();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menyimpan (kode mungkin sudah dipakai): $e')));
    }
  }

  Future<void> _ubahAktif(String id, bool v) async {
    await Supa.client.from('token_ujian').update({'aktif': v}).eq('id', id);
    _muat();
  }

  Future<void> _hapus(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus token ini?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: AppColors.bad), onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    await Supa.client.from('token_ujian').delete().eq('id', id);
    _muat();
  }

  @override
  Widget build(BuildContext context) {
    return StaffScaffold(
      profil: widget.profil,
      title: 'Token Ujian',
      actions: [IconButton(onPressed: _tambah, icon: const Icon(Icons.add), tooltip: 'Tambah Token')],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _err != null
              ? Center(child: Text(_err!))
              : RefreshIndicator(
                  onRefresh: _muat,
                  child: _rows.isEmpty
                      ? ListView(children: const [
                          Padding(
                            padding: EdgeInsets.all(32),
                            child: Center(child: Text('Belum ada token. Jadwal tanpa token bisa langsung dikerjakan siswa tanpa kode.')),
                          ),
                        ])
                      : ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: _rows.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final r = _rows[i];
                            final jadwalR = r['jadwal_ujian'] as Map<String, dynamic>?;
                            final aktif = r['aktif'] as bool? ?? true;
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(children: [
                                  Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text('${jadwalR?['nama'] ?? '-'}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                      const SizedBox(height: 4),
                                      Text('${r['kode']}', style: const TextStyle(fontFamily: 'monospace', fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: 2)),
                                    ]),
                                  ),
                                  Switch(value: aktif, onChanged: (v) => _ubahAktif(r['id'] as String, v)),
                                  IconButton(onPressed: () => _hapus(r['id'] as String), icon: const Icon(Icons.delete_outline, color: AppColors.bad)),
                                ]),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}
