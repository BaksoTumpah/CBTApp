import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../theme.dart';
import '../../models.dart';
import '../../services/supa.dart';
import '../../widgets/staff_scaffold.dart';

class BackupScreen extends StatefulWidget {
  final Profil profil;
  const BackupScreen({super.key, required this.profil});
  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool _busy = false;

  String _csvAman(dynamic v) {
    final s = '${v ?? ''}'.replaceAll('"', '""');
    return s.contains(',') || s.contains('\n') ? '"$s"' : s;
  }

  Future<void> _simpanCsv(String namaFile, String isi) async {
    final path = await FilePicker.platform.saveFile(fileName: namaFile, bytes: Uint8List.fromList(utf8.encode(isi)));
    if (mounted && path != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Tersimpan: $path')));
    }
  }

  Future<void> _eksporPengguna() async {
    setState(() => _busy = true);
    try {
      final r = await Supa.client.from('profil').select('nama, nisn_nip, peran, kelas(nama)').eq('is_hidden', false).order('peran').order('nama');
      final buf = StringBuffer('nama,nisn_nip,peran,kelas\n');
      for (final row in List<Map<String, dynamic>>.from(r)) {
        final kelas = (row['kelas'] as Map<String, dynamic>?)?['nama'];
        buf.writeln('${_csvAman(row['nama'])},${_csvAman(row['nisn_nip'])},${_csvAman(row['peran'])},${_csvAman(kelas)}');
      }
      await _simpanCsv('Backup Pengguna.csv', buf.toString());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
    setState(() => _busy = false);
  }

  Future<void> _eksporKelas() async {
    setState(() => _busy = true);
    try {
      final r = await Supa.client.from('kelas').select('nama, tingkat').order('nama');
      final buf = StringBuffer('nama,tingkat\n');
      for (final row in List<Map<String, dynamic>>.from(r)) {
        buf.writeln('${_csvAman(row['nama'])},${_csvAman(row['tingkat'])}');
      }
      await _simpanCsv('Backup Kelas.csv', buf.toString());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
    setState(() => _busy = false);
  }

  Future<void> _eksporNilai() async {
    setState(() => _busy = true);
    try {
      final jadwalList = await Supa.client.from('jadwal_ujian').select('id, nama').order('mulai', ascending: false);
      final buf = StringBuffer('jadwal,nama,nisn_nip,kelas,status,nilai,selesai\n');
      for (final j in List<Map<String, dynamic>>.from(jadwalList)) {
        final data = await Supa.client.rpc('rekap_nilai_jadwal', params: {'p_jadwal_id': j['id']});
        for (final row in List<Map<String, dynamic>>.from(data)) {
          buf.writeln('${_csvAman(j['nama'])},${_csvAman(row['nama'])},${_csvAman(row['nisn_nip'])},${_csvAman(row['kelas'])},${_csvAman(row['status'])},${_csvAman(row['nilai'])},${_csvAman(row['selesai'])}');
        }
      }
      await _simpanCsv('Backup Rekap Nilai.csv', buf.toString());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return StaffScaffold(
      profil: widget.profil,
      title: 'Backup Data',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Unduh salinan data sekolah dalam format CSV (bisa dibuka di Excel). Lakukan ini secara berkala, terutama sebelum pergantian tahun ajaran.',
            style: TextStyle(color: AppColors.sub, fontSize: 13),
          ),
          const SizedBox(height: 18),
          Card(child: ListTile(
            leading: const Icon(Icons.people_outline),
            title: const Text('Data Pengguna'),
            subtitle: const Text('Semua siswa, guru, dan admin beserta kelasnya'),
            trailing: IconButton(onPressed: _busy ? null : _eksporPengguna, icon: const Icon(Icons.download_outlined)),
          )),
          Card(child: ListTile(
            leading: const Icon(Icons.class_outlined),
            title: const Text('Data Kelas'),
            trailing: IconButton(onPressed: _busy ? null : _eksporKelas, icon: const Icon(Icons.download_outlined)),
          )),
          Card(child: ListTile(
            leading: const Icon(Icons.grade_outlined),
            title: const Text('Rekap Nilai Semua Jadwal'),
            subtitle: const Text('Bisa memakan waktu jika jadwal ujian sudah banyak'),
            trailing: IconButton(onPressed: _busy ? null : _eksporNilai, icon: const Icon(Icons.download_outlined)),
          )),
          if (_busy) const Padding(padding: EdgeInsets.only(top: 16), child: Center(child: CircularProgressIndicator())),
        ],
      ),
    );
  }
}
