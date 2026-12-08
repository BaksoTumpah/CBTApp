import 'dart:async';
import 'package:flutter/material.dart';
import '../../theme.dart';
import '../../services/keamanan_service.dart';
import '../../services/supa.dart';

class PersyaratanUjianScreen extends StatefulWidget {
  final Widget Function() tujuan;
  const PersyaratanUjianScreen({super.key, required this.tujuan});
  @override
  State<PersyaratanUjianScreen> createState() => _PersyaratanUjianScreenState();
}

class _ItemSyarat {
  final String judul;
  final bool ok;
  final String? aksi;
  final VoidCallback? onAksi;
  _ItemSyarat({required this.judul, required this.ok, this.aksi, this.onAksi});
}

class _PersyaratanUjianScreenState extends State<PersyaratanUjianScreen> {
  bool _memeriksa = true;
  int _kecerahan = -1;
  StatusDnd _dnd = StatusDnd.kosong();
  bool _internetOk = false;
  int? _internetMs;

  static const _ambangKecerahan = 178; // kira-kira 70% dari 255

  @override
  void initState() {
    super.initState();
    _periksaSemua();
  }

  Future<void> _periksaSemua() async {
    setState(() => _memeriksa = true);
    final kecerahan = await KeamananService.cekKecerahanLayar();
    final dnd = await KeamananService.cekStatusDnd();
    final sw = Stopwatch()..start();
    var internetOk = false;
    try {
      await Supa.client.from('profil').select('id').limit(1).timeout(const Duration(seconds: 6));
      internetOk = true;
    } catch (_) {
      internetOk = false;
    }
    sw.stop();
    if (!mounted) return;
    setState(() {
      _kecerahan = kecerahan;
      _dnd = dnd;
      _internetOk = internetOk;
      _internetMs = sw.elapsedMilliseconds;
      _memeriksa = false;
    });
  }

  List<_ItemSyarat> get _daftar {
    final kecerahanOk = _kecerahan < 0 ? true : _kecerahan >= _ambangKecerahan;
    return [
      _ItemSyarat(
        judul: kecerahanOk
            ? 'Kecerahan layar cukup'
            : 'Kecerahan layar minimal 70% (sekarang ${(_kecerahan.clamp(0, 255) / 255 * 100).round()}%)',
        ok: kecerahanOk,
        aksi: kecerahanOk ? null : 'Buka Pengaturan',
        onAksi: kecerahanOk ? null : KeamananService.bukaPengaturanKecerahan,
      ),
      _ItemSyarat(
        judul: _dnd.aktif
            ? 'Mode Jangan Ganggu aktif'
            : (_dnd.diizinkan ? 'Mode Jangan Ganggu belum aktif' : 'Izin Jangan Ganggu belum diberikan'),
        ok: _dnd.aktif,
        aksi: _dnd.aktif ? null : 'Buka Pengaturan',
        onAksi: _dnd.aktif ? null : KeamananService.mintaIzinNotifikasiSenyap,
      ),
      _ItemSyarat(
        judul: _internetOk ? 'Koneksi internet lancar (${_internetMs ?? 0} md)' : 'Koneksi internet bermasalah atau lambat',
        ok: _internetOk,
      ),
    ];
  }

  bool get _semuaSiap => _daftar.every((d) => d.ok);

  @override
  Widget build(BuildContext context) {
    final daftar = _daftar;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: _memeriksa
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    const Icon(Icons.fact_check_outlined, size: 44, color: AppColors.accent),
                    const SizedBox(height: 14),
                    Text('Persyaratan Sebelum Ujian', style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
                    const SizedBox(height: 18),
                    Expanded(
                      child: ListView(
                        children: daftar
                            .map((d) => Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Row(
                                      children: [
                                        Icon(
                                          d.ok ? Icons.check_circle_outline : Icons.warning_amber_outlined,
                                          color: d.ok ? AppColors.good : AppColors.warn,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(child: Text(d.judul, style: Theme.of(context).textTheme.bodyMedium)),
                                        if (d.aksi != null)
                                          TextButton(onPressed: d.onAksi, child: Text(d.aksi!)),
                                      ],
                                    ),
                                  ),
                                ))
                            .toList(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(onPressed: _periksaSemua, child: const Text('Periksa Ulang')),
                    const SizedBox(height: 10),
                    ElevatedButton(
                      onPressed: _semuaSiap ? () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => widget.tujuan())) : null,
                      child: const Text('Mulai Ujian'),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
