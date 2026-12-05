import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../theme.dart';
import '../../models.dart';
import '../../services/supa.dart';
import '../../widgets/staff_scaffold.dart';

const _jenisPelanggaran = [
  'Aplikasi mengambang', 'Sematan dilepas', 'Keluar halaman ujian', 'Screenshot/layar terbagi',
  'Aksesibilitas aktif', 'Root/aplikasi virtual', 'Perangkat/aplikasi tidak asli',
];

class PelanggaranScreen extends StatefulWidget {
  final Profil profil;
  const PelanggaranScreen({super.key, required this.profil});
  @override
  State<PelanggaranScreen> createState() => _PelanggaranScreenState();
}

class _PelanggaranScreenState extends State<PelanggaranScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return StaffScaffold(
      profil: widget.profil,
      title: 'Rekap Pelanggaran Siswa',
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Rekap per Siswa')),
                ButtonSegment(value: 1, label: Text('Log Kejadian')),
              ],
              selected: {_tab},
              onSelectionChanged: (s) => setState(() => _tab = s.first),
            ),
          ),
          Expanded(child: _tab == 0 ? const _RekapTab() : const _LogTab()),
        ],
      ),
    );
  }
}

class _RekapTab extends StatefulWidget {
  const _RekapTab();
  @override
  State<_RekapTab> createState() => _RekapTabState();
}

class _RekapTabState extends State<_RekapTab> {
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
      final r = await Supa.client.rpc('rekap_pelanggaran_siswa');
      setState(() {
        _rows = List<Map<String, dynamic>>.from(r);
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_rows.isEmpty) return const Center(child: Text('Belum ada catatan pelanggaran.'));
    return RefreshIndicator(
      onRefresh: _muat,
      child: ListView.separated(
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
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${r['nama']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text('NIS ${r['nis']} · ${r['kelas']}', style: Theme.of(context).textTheme.bodySmall),
                  ]),
                ),
                Column(children: [
                  Text('${r['pelanggaran']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.warn)),
                  const Text('Pelanggaran', style: TextStyle(fontSize: 11)),
                ]),
                const SizedBox(width: 16),
                Column(children: [
                  Text('${r['diskualifikasi']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.bad)),
                  const Text('Diskualifikasi', style: TextStyle(fontSize: 11)),
                ]),
              ]),
            ),
          );
        },
      ),
    );
  }
}

/// Log kejadian: satu baris = satu pelanggaran, dengan filter mata pelajaran, jenis, dan tanggal.
class _LogTab extends StatefulWidget {
  const _LogTab();
  @override
  State<_LogTab> createState() => _LogTabState();
}

class _LogTabState extends State<_LogTab> {
  List<Map<String, dynamic>> _rows = [];
  List<Map<String, dynamic>> _mapel = [];
  String? _mapelId;
  String? _jenis;
  DateTime? _dari;
  DateTime? _sampai;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _muatMapel();
    _muat();
  }

  Future<void> _muatMapel() async {
    final r = await Supa.client.from('mata_pelajaran').select('id, nama').order('nama');
    setState(() => _mapel = List<Map<String, dynamic>>.from(r));
  }

  Future<void> _muat() async {
    setState(() => _loading = true);
    try {
      final r = await Supa.client.rpc('log_pelanggaran', params: {
        'p_mapel_id': _mapelId,
        'p_jenis': _jenis,
        'p_dari': _dari?.toIso8601String(),
        'p_sampai': _sampai?.toIso8601String(),
      });
      setState(() {
        _rows = List<Map<String, dynamic>>.from(r);
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _pilihTanggal(bool dari) async {
    final d = await showDatePicker(context: context, firstDate: DateTime(2020), lastDate: DateTime(2100), initialDate: DateTime.now());
    if (d == null) return;
    setState(() => dari ? _dari = d : _sampai = d);
    _muat();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
          child: Column(children: [
            DropdownButtonFormField<String?>(
              value: _mapelId,
              decoration: const InputDecoration(labelText: 'Mata pelajaran'),
              items: [const DropdownMenuItem(value: null, child: Text('Semua mata pelajaran')), ..._mapel.map((m) => DropdownMenuItem(value: m['id'] as String, child: Text(m['nama'])))],
              onChanged: (v) { setState(() => _mapelId = v); _muat(); },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String?>(
              value: _jenis,
              decoration: const InputDecoration(labelText: 'Jenis pelanggaran'),
              items: [const DropdownMenuItem(value: null, child: Text('Semua jenis pelanggaran')), ..._jenisPelanggaran.map((j) => DropdownMenuItem(value: j, child: Text(j)))],
              onChanged: (v) { setState(() => _jenis = v); _muat(); },
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => _pilihTanggal(true), child: Text(_dari == null ? 'Dari: —' : 'Dari: ${DateFormat('dd/MM/yyyy').format(_dari!)}'))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton(onPressed: () => _pilihTanggal(false), child: Text(_sampai == null ? 'Sampai: —' : 'Sampai: ${DateFormat('dd/MM/yyyy').format(_sampai!)}'))),
            ]),
          ]),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _rows.isEmpty
                  ? const Center(child: Text('Tidak ada kejadian pelanggaran.'))
                  : ListView.separated(
                      padding: const EdgeInsets.all(14),
                      itemCount: _rows.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final r = _rows[i];
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                Expanded(child: Text('${r['waktu_teks']}', style: Theme.of(context).textTheme.bodySmall)),
                                Chip(label: Text('${r['jenis']}'), backgroundColor: const Color(0xFFFEF3C7), labelStyle: const TextStyle(color: AppColors.warn, fontSize: 12)),
                              ]),
                              const SizedBox(height: 6),
                              Text('${r['nama']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text('NIS ${r['nis']} · ${r['kelas']}', style: Theme.of(context).textTheme.bodySmall),
                              const SizedBox(height: 4),
                              Text('${r['mapel']} · ${r['ujian']}', style: Theme.of(context).textTheme.bodySmall),
                            ]),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}
