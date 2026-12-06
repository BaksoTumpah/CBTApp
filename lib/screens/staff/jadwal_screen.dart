import 'package:flutter/material.dart';
import '../../theme.dart';
import '../../models.dart';
import '../../services/supa.dart';
import '../../widgets/staff_scaffold.dart';

class JadwalScreen extends StatefulWidget {
  final Profil profil;
  const JadwalScreen({super.key, required this.profil});
  @override
  State<JadwalScreen> createState() => _JadwalScreenState();
}

class _JadwalScreenState extends State<JadwalScreen> {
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
      final r = await Supa.client.from('jadwal_ujian').select('id, nama, mulai, selesai').order('mulai', ascending: false);
      setState(() { _rows = List<Map<String, dynamic>>.from(r); _loading = false; });
    } catch (e) {
      setState(() { _err = 'Gagal memuat data.'; _loading = false; });
    }
  }

  Future<void> _buatSusulan(String jadwalId) async {
    final siswaList = List<Map<String, dynamic>>.from(await Supa.client.rpc('daftar_siswa_kelas'));
    if (!mounted) return;
    if (siswaList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Belum ada data siswa.')));
      return;
    }
    String siswaId = siswaList.first['id'] as String;
    DateTime mulai = DateTime.now();
    DateTime selesai = DateTime.now().add(const Duration(hours: 1));

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Buat Ujian Susulan'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            DropdownButtonFormField<String>(
              value: siswaId,
              decoration: const InputDecoration(labelText: 'Siswa'),
              items: [for (final s in siswaList) DropdownMenuItem(value: s['id'] as String, child: Text('${s['nama']} (${s['nisn_nip']})'))],
              onChanged: (v) => setS(() => siswaId = v ?? siswaId),
            ),
            const SizedBox(height: 10),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Mulai'),
              subtitle: Text(mulai.toString()),
              trailing: const Icon(Icons.edit_calendar_outlined),
              onTap: () async {
                final d = await showDatePicker(context: ctx, initialDate: mulai, firstDate: DateTime.now().subtract(const Duration(days: 1)), lastDate: DateTime.now().add(const Duration(days: 60)));
                if (d == null) return;
                final t = await showTimePicker(context: ctx, initialTime: TimeOfDay.fromDateTime(mulai));
                if (t == null) return;
                setS(() => mulai = DateTime(d.year, d.month, d.day, t.hour, t.minute));
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Selesai'),
              subtitle: Text(selesai.toString()),
              trailing: const Icon(Icons.edit_calendar_outlined),
              onTap: () async {
                final d = await showDatePicker(context: ctx, initialDate: selesai, firstDate: DateTime.now().subtract(const Duration(days: 1)), lastDate: DateTime.now().add(const Duration(days: 60)));
                if (d == null) return;
                final t = await showTimePicker(context: ctx, initialTime: TimeOfDay.fromDateTime(selesai));
                if (t == null) return;
                setS(() => selesai = DateTime(d.year, d.month, d.day, t.hour, t.minute));
              },
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await Supa.client.rpc('buat_ujian_susulan', params: {
      'p_jadwal_id': jadwalId,
      'p_siswa_id': siswaId,
      'p_mulai': mulai.toIso8601String(),
      'p_selesai': selesai.toIso8601String(),
    });
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ujian susulan dibuat')));
  }

  @override
  Widget build(BuildContext context) {
    return StaffScaffold(
      profil: widget.profil,
      title: 'Jadwal Ujian',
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
                                        Text('${r['mulai'] ?? '-'} s.d. ${r['selesai'] ?? '-'}', style: const TextStyle(color: AppColors.sub, fontSize: 12.5)),
                                      ],
                                    ),
                                  ),
                                  OutlinedButton(
                                    onPressed: () => _buatSusulan(r['id'] as String),
                                    child: const Text('Ujian Susulan'),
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
