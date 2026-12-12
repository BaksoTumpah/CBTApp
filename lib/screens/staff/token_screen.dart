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
  bool _loading = true;
  bool _aktif = false;
  String? _kode;
  String? _err;
  bool _proses = false;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() { _loading = true; _err = null; });
    try {
      final r = await Supa.client.from('token_ujian').select('kode').eq('aktif', true).limit(1);
      final rows = List<Map<String, dynamic>>.from(r);
      setState(() {
        _aktif = rows.isNotEmpty;
        _kode = rows.isNotEmpty ? rows.first['kode'] as String : null;
        _loading = false;
      });
    } catch (e) {
      setState(() { _err = 'Gagal memuat data: $e'; _loading = false; });
    }
  }

  Future<void> _bukaToken() async {
    setState(() => _proses = true);
    try {
      final kode = await Supa.client.rpc('buka_token_ujian') as String;
      setState(() { _aktif = true; _kode = kode; _proses = false; });
    } catch (e) {
      setState(() => _proses = false);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
  }

  Future<void> _tutupToken() async {
    setState(() => _proses = true);
    try {
      await Supa.client.rpc('tutup_token_ujian');
      setState(() { _aktif = false; _kode = null; _proses = false; });
    } catch (e) {
      setState(() => _proses = false);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return StaffScaffold(
      profil: widget.profil,
      title: 'Token Ujian',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _err != null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_err!, textAlign: TextAlign.center)))
              : RefreshIndicator(
                  onRefresh: _muat,
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      const Text(
                        'Satu token berlaku untuk semua jadwal ujian yang sedang berlangsung. '
                        'Bagikan kodenya secara lisan/tertulis saat ujian dimulai; tidak perlu dibuat per mata pelajaran atau per kelas.',
                        style: TextStyle(color: AppColors.sub, fontSize: 13),
                      ),
                      const SizedBox(height: 18),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(children: [
                            Icon(_aktif ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
                                size: 40, color: _aktif ? AppColors.good : AppColors.sub),
                            const SizedBox(height: 10),
                            Text(_aktif ? 'TOKEN SEDANG AKTIF' : 'TOKEN DITUTUP',
                                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: _aktif ? AppColors.good : AppColors.sub)),
                            const SizedBox(height: 14),
                            if (_aktif && _kode != null)
                              SelectableText(_kode!,
                                  style: const TextStyle(fontFamily: 'monospace', fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: 4))
                            else
                              const Text(
                                'Siswa tidak dapat memulai ujian sampai Anda membuka token.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.sub),
                              ),
                            const SizedBox(height: 18),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: _proses ? null : (_aktif ? _tutupToken : _bukaToken),
                                style: _aktif ? ElevatedButton.styleFrom(backgroundColor: AppColors.bad) : null,
                                child: Text(_aktif ? 'Tutup Token' : 'Buka Token'),
                              ),
                            ),
                          ]),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}
