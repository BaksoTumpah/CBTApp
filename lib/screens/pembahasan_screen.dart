import 'package:flutter/material.dart';
import '../theme.dart';
import '../services/supa.dart';

class PembahasanScreen extends StatefulWidget {
  final String sesiId;
  final String judul;
  const PembahasanScreen({super.key, required this.sesiId, required this.judul});
  @override
  State<PembahasanScreen> createState() => _PembahasanScreenState();
}

class _PembahasanScreenState extends State<PembahasanScreen> {
  bool _loading = true;
  String? _err;
  List<Map<String, dynamic>> _soal = [];

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    try {
      final r = await Supa.client.rpc('pembahasan_sesi', params: {'p_sesi_id': widget.sesiId});
      setState(() {
        _soal = List<Map<String, dynamic>>.from(r as List);
        _loading = false;
      });
    } catch (e) {
      setState(() { _err = 'Gagal memuat pembahasan: $e'; _loading = false; });
    }
  }

  String _labelJawaban(Map<String, dynamic> s, String? jawaban) {
    if (jawaban == null || jawaban.isEmpty) return '(tidak dijawab)';
    return jawaban;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Pembahasan: ${widget.judul}')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _err != null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_err!, textAlign: TextAlign.center)))
              : ListView.separated(
                  padding: const EdgeInsets.all(14),
                  itemCount: _soal.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final s = _soal[i];
                    final jawabanSiswa = s['jawaban_siswa'] as String?;
                    final kunci = s['kunci'] as String?;
                    final pembahasan = s['pembahasan'] as String?;
                    final skor = s['skor'];
                    final benar = skor != null && (skor as num) > 0;
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${s['nomor']}. ${s['teks']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          if ((s['gambar_url'] as String?)?.isNotEmpty == true) ...[
                            const SizedBox(height: 8),
                            ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(s['gambar_url'] as String, height: 120, fit: BoxFit.contain)),
                          ],
                          const SizedBox(height: 8),
                          Text('Jawaban Anda: ${_labelJawaban(s, jawabanSiswa)}', style: TextStyle(color: skor == null ? AppColors.sub : (benar ? AppColors.good : AppColors.bad))),
                          if (kunci != null && kunci.isNotEmpty) Text('Kunci Jawaban: $kunci', style: const TextStyle(color: AppColors.sub)),
                          if (pembahasan != null && pembahasan.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            const Divider(),
                            const Text('Pembahasan', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                            const SizedBox(height: 4),
                            Text(pembahasan),
                          ],
                        ]),
                      ),
                    );
                  },
                ),
    );
  }
}
