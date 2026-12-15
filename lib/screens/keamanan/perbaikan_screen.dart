import 'package:flutter/material.dart';
import '../../config.dart';
import '../../theme.dart';
import '../../services/keamanan_service.dart';

class PerbaikanKeamananScreen extends StatefulWidget {
  final Widget Function() tujuan;
  const PerbaikanKeamananScreen({super.key, required this.tujuan});
  @override
  State<PerbaikanKeamananScreen> createState() => _PerbaikanKeamananScreenState();
}

class _PerbaikanKeamananScreenState extends State<PerbaikanKeamananScreen> {
  HasilPemeriksaanKeamanan _hasil = HasilPemeriksaanKeamanan.kosong();
  bool _memeriksa = true;

  @override
  void initState() {
    super.initState();
    _periksa();
  }

  Future<void> _periksa() async {
    setState(() => _memeriksa = true);
    final hasil = await KeamananService.periksaKeamanan(expectedCertSha256: Cfg.expectedCertSha256);
    if (!mounted) return;
    setState(() {
      _hasil = hasil;
      _memeriksa = false;
    });
    if (!hasil.adaMasalah && mounted) {
      await KeamananService.hentikanSirine();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => widget.tujuan()));
    }
  }

  @override
  Widget build(BuildContext context) {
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
                    const SizedBox(height: 12),
                    const Icon(Icons.shield_outlined, size: 48, color: AppColors.bad),
                    const SizedBox(height: 14),
                    Text('Perangkat Belum Memenuhi Syarat Ujian', style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
                    const SizedBox(height: 8),
                    Text(
                      'Selesaikan semua hal di bawah ini sebelum melanjutkan, lalu tekan "Periksa Ulang".',
                      style: Theme.of(context).textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    Expanded(
                      child: ListView(
                        children: [
                          ..._hasil.daftarJenisMasalah.map((j) => Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.warning_amber_outlined, color: AppColors.warn),
                                      const SizedBox(width: 10),
                                      Expanded(child: Text(j, style: Theme.of(context).textTheme.bodyMedium)),
                                    ],
                                  ),
                                ),
                              )),
                          if (_hasil.semuaPaketBermasalah.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text('Aplikasi yang perlu dihapus/dinonaktifkan:', style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 6),
                            ..._hasil.semuaPaketBermasalah.map((p) => Card(
                                  child: ListTile(
                                    title: Text(p, style: const TextStyle(fontSize: 13)),
                                    trailing: OutlinedButton(
                                      onPressed: () => KeamananService.bukaPengaturanAplikasi(p),
                                      child: const Text('Buka Pengaturan'),
                                    ),
                                  ),
                                )),
                          ],
                          if (_hasil.kecerahanRendah)
                            Card(
                              child: ListTile(
                                leading: const Icon(Icons.brightness_6_outlined, color: AppColors.warn),
                                title: const Text('Naikkan kecerahan layar dari Pengaturan HP sendiri.'),
                                trailing: OutlinedButton(
                                  onPressed: KeamananService.bukaPengaturanKecerahan,
                                  child: const Text('Buka Pengaturan'),
                                ),
                              ),
                            ),
                          if (!_hasil.dndDiizinkan)
                            Card(
                              child: ListTile(
                                leading: const Icon(Icons.notifications_off_outlined, color: AppColors.warn),
                                title: const Text(
                                  'Izinkan akses supaya aplikasi bisa otomatis menyalakan mode senyap '
                                  '(notifikasi lain diblokir, suara peringatan ujian tetap bunyi) selama ujian.',
                                ),
                                trailing: OutlinedButton(
                                  onPressed: KeamananService.mintaIzinNotifikasiSenyap,
                                  child: const Text('Izinkan'),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(onPressed: _periksa, child: const Text('Periksa Ulang')),
                  ],
                ),
        ),
      ),
    );
  }
}
