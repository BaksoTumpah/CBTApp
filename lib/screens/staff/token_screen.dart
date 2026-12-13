import 'dart:async';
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
  bool? _cronAktif;
  Timer? _timerPutar;

  @override
  void initState() {
    super.initState();
    _muat();
    _cekCron();
    _timerPutar = Timer.periodic(const Duration(minutes: 1), (_) => _putarOtomatis());
  }

  Future<void> _cekCron() async {
    try {
      final r = await Supa.client.rpc('status_cron_rotasi') as Map<String, dynamic>;
      if (mounted) setState(() => _cronAktif = r['aktif'] == true);
    } catch (_) {
      if (mounted) setState(() => _cronAktif = false);
    }
  }

  @override
  void dispose() {
    _timerPutar?.cancel();
    super.dispose();
  }

  Future<void> _putarOtomatis() async {
    try {
      await Supa.client.rpc('putar_token_otomatis');
      await _muat(diam: true);
    } catch (_) {}
  }

  Future<void> _muat({bool diam = false}) async {
    if (!diam) setState(() { _loading = true; _err = null; });
    try {
      final r = await Supa.client.from('token_ujian').select('kode').eq('aktif', true).limit(1);
      final rows = List<Map<String, dynamic>>.from(r);
      setState(() {
        _aktif = rows.isNotEmpty;
        _kode = rows.isNotEmpty ? rows.first['kode'] as String : null;
        _loading = false;
      });
    } catch (e) {
      if (!diam) setState(() { _err = 'Gagal memuat data: $e'; _loading = false; });
    }
  }

  Future<void> _bukaToken() async {
    setState(() => _proses = true);
    try {
      final kode = await Supa.client.rpc('buka_token_ujian') as String;
      setState(() { _aktif = true; _kode = kode; _proses = false; });
      _cekCron();
    } catch (e) {
      setState(() => _proses = false);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
  }

  Future<void> _gantiToken() async {
    setState(() => _proses = true);
    try {
      final kode = await Supa.client.rpc('buka_token_ujian') as String;
      setState(() { _aktif = true; _kode = kode; _proses = false; });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Token baru dibuat')));
      _cekCron();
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
                            if (_aktif)
                              Row(children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: _proses ? null : _gantiToken,
                                    child: const Text('Ganti Token'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: ElevatedButton(
                                    onPressed: _proses ? null : _tutupToken,
                                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.bad),
                                    child: const Text('Tutup Token'),
                                  ),
                                ),
                              ])
                            else
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: _proses ? null : _bukaToken,
                                  child: const Text('Buka Token'),
                                ),
                              ),
                            if (_aktif) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: (_cronAktif == true ? AppColors.good : AppColors.bad).withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(mainAxisSize: MainAxisSize.min, children: [
                                  Icon(_cronAktif == true ? Icons.autorenew : Icons.info_outline,
                                      size: 16, color: _cronAktif == true ? AppColors.good : AppColors.bad),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      _cronAktif == null
                                          ? 'Memeriksa status rotasi otomatis...'
                                          : _cronAktif == true
                                              ? 'Rotasi otomatis aktif — token berganti tiap 30 menit.'
                                              : 'Rotasi otomatis belum aktif (pg_cron belum diaktifkan). Token tetap bisa dipakai, ganti manual pakai tombol di atas.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: _cronAktif == true ? AppColors.good : AppColors.bad,
                                          fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ]),
                              ),
                            ],
                          ]),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}
