import 'package:flutter/material.dart';
import '../../theme.dart';
import '../../models.dart';
import '../../services/supa.dart';
import '../../widgets/staff_scaffold.dart';

class PengaturanScreen extends StatefulWidget {
  final Profil profil;
  const PengaturanScreen({super.key, required this.profil});
  @override
  State<PengaturanScreen> createState() => _PengaturanScreenState();
}

class _PengaturanScreenState extends State<PengaturanScreen> {
  bool _longgar = false;
  String _urutan = 'acak';
  String _semester = 'ganjil';
  bool _loading = true;
  final _namaSekolahCtrl = TextEditingController();
  final _tahunAjaranCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    final r = await Supa.client.from('pengaturan_sekolah').select().maybeSingle();
    setState(() {
      _longgar = (r?['longgarkan'] as bool?) ?? false;
      _urutan = (r?['urutan_soal'] as String?) ?? 'acak';
      _semester = (r?['semester'] as String?) ?? 'ganjil';
      _namaSekolahCtrl.text = (r?['nama_sekolah'] as String?) ?? '';
      _tahunAjaranCtrl.text = (r?['tahun_aktif'] as String?) ?? '';
      _loading = false;
    });
  }

  Future<void> _simpanTahunAjaran() async {
    await Supa.client.from('pengaturan_sekolah').update({
      'nama_sekolah': _namaSekolahCtrl.text.trim(),
      'tahun_aktif': _tahunAjaranCtrl.text.trim(),
      'semester': _semester,
    }).eq('id', 1);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pengaturan sekolah disimpan')));
  }

  Future<void> _simpanLonggar(bool v) async {
    if (v) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Aktifkan mode longgar?'),
          content: const Text('Login siswa yang sedang mengerjakan akan direset.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
            ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Aktifkan')),
          ],
        ),
      );
      if (ok != true) return;
    }
    await Supa.client.from('pengaturan_sekolah').update({'longgarkan': v}).eq('id', 1);
    setState(() => _longgar = v);
  }

  Future<void> _simpanUrutan(String v) async {
    await Supa.client.from('pengaturan_sekolah').update({'urutan_soal': v}).eq('id', 1);
    setState(() => _urutan = v);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Urutan soal disimpan')));
  }

  @override
  Widget build(BuildContext context) {
    return StaffScaffold(
      profil: widget.profil,
      title: 'Pengaturan Ujian',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Profil Sekolah & Tahun Ajaran', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(height: 12),
                      TextField(controller: _namaSekolahCtrl, decoration: const InputDecoration(labelText: 'Nama Sekolah', border: OutlineInputBorder())),
                      const SizedBox(height: 10),
                      TextField(controller: _tahunAjaranCtrl, decoration: const InputDecoration(labelText: 'Tahun Ajaran (mis. 2026/2027)', border: OutlineInputBorder())),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: _semester,
                        decoration: const InputDecoration(labelText: 'Semester', border: OutlineInputBorder()),
                        items: const [
                          DropdownMenuItem(value: 'ganjil', child: Text('Ganjil')),
                          DropdownMenuItem(value: 'genap', child: Text('Genap')),
                        ],
                        onChanged: (v) => setState(() => _semester = v ?? _semester),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(width: double.infinity, child: ElevatedButton(onPressed: _simpanTahunAjaran, child: const Text('Simpan'))),
                    ]),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        const Expanded(child: Text('Longgarkan Semua Ujian Aktif', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                        Switch(value: _longgar, onChanged: _simpanLonggar, activeColor: AppColors.bad),
                      ]),
                      const SizedBox(height: 6),
                      const Text('Saat aktif: login semua siswa yang sedang mengerjakan direset dan siswa bebas masuk dari perangkat mana pun tanpa reset pengawas.', style: TextStyle(color: AppColors.sub, fontSize: 13)),
                    ]),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        const Expanded(child: Text('Urutan Soal Ujian', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                        Chip(label: Text(_urutan == 'urut' ? 'Sesuai urutan' : 'Acak'), backgroundColor: AppColors.accent.withValues(alpha: 0.08)),
                      ]),
                      const SizedBox(height: 6),
                      const Text('Berlaku untuk semua jadwal ujian, semua mata pelajaran dan kelas.', style: TextStyle(color: AppColors.sub, fontSize: 13)),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: _urutan,
                        items: const [
                          DropdownMenuItem(value: 'acak', child: Text('Acak urutan soal')),
                          DropdownMenuItem(value: 'urut', child: Text('Sesuai urutan (nomor bank soal)')),
                        ],
                        onChanged: (v) { if (v != null) _simpanUrutan(v); },
                      ),
                    ]),
                  ),
                ),
              ],
            ),
    );
  }
}
