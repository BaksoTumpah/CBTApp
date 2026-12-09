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

  Future<void> _tambahJadwal() async {
    final bankRes = await Supa.client.from('bank_soal').select('id, judul, mapel_id').order('created_at', ascending: false);
    final bankList = List<Map<String, dynamic>>.from(bankRes);
    if (bankList.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Buat Bank Soal dan isi soalnya dulu sebelum membuat jadwal.')));
      }
      return;
    }
    final kelasRes = await Supa.client.from('kelas').select('id, nama').order('nama');
    final kelasList = List<Map<String, dynamic>>.from(kelasRes);

    final nama = TextEditingController();
    final durasi = TextEditingController(text: '90');
    final batasPelanggaran = TextEditingController(text: '3');
    String bankId = bankList.first['id'] as String;
    String? kelasId;
    bool acakSoal = true;
    DateTime mulai = DateTime.now();
    DateTime selesai = DateTime.now().add(const Duration(hours: 1));

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Jadwal Ujian Baru'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextField(controller: nama, decoration: const InputDecoration(labelText: 'Nama Ujian')),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: bankId,
                decoration: const InputDecoration(labelText: 'Bank Soal'),
                items: [for (final b in bankList) DropdownMenuItem(value: b['id'] as String, child: Text('${b['judul']}'))],
                onChanged: (v) => setS(() => bankId = v ?? bankId),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                value: kelasId,
                decoration: const InputDecoration(labelText: 'Kelas'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Semua Kelas')),
                  for (final k in kelasList) DropdownMenuItem(value: k['id'] as String, child: Text('${k['nama']}')),
                ],
                onChanged: (v) => setS(() => kelasId = v),
              ),
              const SizedBox(height: 10),
              TextField(controller: durasi, decoration: const InputDecoration(labelText: 'Durasi (menit)'), keyboardType: TextInputType.number),
              const SizedBox(height: 10),
              TextField(controller: batasPelanggaran, decoration: const InputDecoration(labelText: 'Batas Jumlah Pelanggaran'), keyboardType: TextInputType.number),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Acak Urutan Soal'),
                value: acakSoal,
                onChanged: (v) => setS(() => acakSoal = v),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Mulai'),
                subtitle: Text(mulai.toString()),
                trailing: const Icon(Icons.edit_calendar_outlined),
                onTap: () async {
                  final d = await showDatePicker(context: ctx, initialDate: mulai, firstDate: DateTime.now().subtract(const Duration(days: 1)), lastDate: DateTime.now().add(const Duration(days: 180)));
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
                  final d = await showDatePicker(context: ctx, initialDate: selesai, firstDate: DateTime.now().subtract(const Duration(days: 1)), lastDate: DateTime.now().add(const Duration(days: 180)));
                  if (d == null) return;
                  final t = await showTimePicker(context: ctx, initialTime: TimeOfDay.fromDateTime(selesai));
                  if (t == null) return;
                  setS(() => selesai = DateTime(d.year, d.month, d.day, t.hour, t.minute));
                },
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );
    if (ok != true || nama.text.trim().isEmpty) return;
    if (!selesai.isAfter(mulai)) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Waktu selesai harus setelah waktu mulai.')));
      return;
    }
    final mapelId = bankList.firstWhere((b) => b['id'] == bankId)['mapel_id'];
    try {
      await Supa.client.from('jadwal_ujian').insert({
        'nama': nama.text.trim(),
        'bank_id': bankId,
        'mapel_id': mapelId,
        'kelas_id': kelasId,
        'durasi_menit': int.tryParse(durasi.text.trim()) ?? 90,
        'batas_pelanggaran': int.tryParse(batasPelanggaran.text.trim()) ?? 3,
        'acak_soal': acakSoal,
        'mulai': mulai.toIso8601String(),
        'selesai': selesai.toIso8601String(),
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Jadwal ujian dibuat')));
      _muat();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal membuat jadwal: $e')));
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
      actions: [
        IconButton(onPressed: _tambahJadwal, icon: const Icon(Icons.add), tooltip: 'Tambah Jadwal'),
      ],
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
