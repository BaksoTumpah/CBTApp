import 'package:flutter/material.dart';
import '../../config.dart';
import '../../theme.dart';
import '../../services/keamanan_service.dart';

/// Layar pengecekan di awal (sesudah login, sebelum masuk halaman siswa).
/// Dua jenis pengecekan dipisah dengan jelas:
/// 1. Terdeteksi otomatis (root/custom ROM/virtual space/aplikasi mod/overlay/
///    aksesibilitas/tanda tangan APK) — ini ancaman keamanan sungguhan, jadi tetap
///    dideteksi aplikasi sendiri, bukan dipercayakan ke siswa.
/// 2. Daftar centang manual (kecerahan layar, mode senyap/DND) — ini pengaturan HP
///    pribadi siswa. Aplikasi TIDAK membaca/mengubahnya secara otomatis (pembacaan
///    kecerahan lewat API Android tidak akurat di banyak HP, dan mengubah DND otomatis
///    butuh izin akses khusus yang tidak ingin diminta aplikasi) — siswa sendiri yang
///    menyalakan/mematikan dari Pengaturan HP, lalu mencentang jujur di sini. Berlaku
///    sama persis di Android maupun iOS karena tidak bergantung API native apa pun.
class PerbaikanKeamananScreen extends StatefulWidget {
  final Widget Function() tujuan;
  const PerbaikanKeamananScreen({super.key, required this.tujuan});
  @override
  State<PerbaikanKeamananScreen> createState() => _PerbaikanKeamananScreenState();
}

class _PerbaikanKeamananScreenState extends State<PerbaikanKeamananScreen> {
  HasilPemeriksaanKeamanan _hasil = HasilPemeriksaanKeamanan.kosong();
  bool _memeriksa = true;
  bool _cekKecerahan = false;
  bool _cekSenyap = false;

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
    _cobaLanjut();
  }

  void _cobaLanjut() {
    if (_hasil.adaMasalah || !_cekKecerahan || !_cekSenyap) return;
    KeamananService.hentikanSirine();
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => widget.tujuan()));
  }

  @override
  Widget build(BuildContext context) {
    final bolehLanjut = !_hasil.adaMasalah && _cekKecerahan && _cekSenyap;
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
                    Icon(Icons.shield_outlined, size: 48, color: _hasil.adaMasalah ? AppColors.bad : AppColors.good),
                    const SizedBox(height: 14),
                    Text('Persiapan Sebelum Ujian', style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
                    const SizedBox(height: 8),
                    Text(
                      'Selesaikan semua hal di bawah ini sebelum melanjutkan.',
                      style: Theme.of(context).textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    Expanded(
                      child: ListView(
                        children: [
                          if (_hasil.adaMasalah) ...[
                            Text('Terdeteksi Otomatis', style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 6),
                            ..._hasil.daftarJenisMasalah.map((j) => Card(
                                  margin: const EdgeInsets.only(bottom: 8),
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
                              const SizedBox(height: 4),
                              Text('Aplikasi yang perlu dihapus/dinonaktifkan:', style: Theme.of(context).textTheme.bodySmall),
                              const SizedBox(height: 6),
                              ..._hasil.semuaPaketBermasalah.map((p) => Card(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    child: ListTile(
                                      title: Text(p, style: const TextStyle(fontSize: 13)),
                                      trailing: OutlinedButton(
                                        onPressed: () => KeamananService.bukaPengaturanAplikasi(p),
                                        child: const Text('Buka Pengaturan'),
                                      ),
                                    ),
                                  )),
                            ],
                            const SizedBox(height: 16),
                          ],
                          Text('Centang Sendiri Sebelum Lanjut', style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 6),
                          Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: Column(
                              children: [
                                CheckboxListTile(
                                  value: _cekKecerahan,
                                  onChanged: (v) {
                                    setState(() => _cekKecerahan = v ?? false);
                                    _cobaLanjut();
                                  },
                                  controlAffinity: ListTileControlAffinity.leading,
                                  title: const Text('Kecerahan layar HP sudah saya naikkan (disarankan minimal 50%).'),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(left: 8, right: 14, bottom: 8),
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: OutlinedButton(onPressed: KeamananService.bukaPengaturanKecerahan, child: const Text('Buka Pengaturan')),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: Column(
                              children: [
                                CheckboxListTile(
                                  value: _cekSenyap,
                                  onChanged: (v) {
                                    setState(() => _cekSenyap = v ?? false);
                                    _cobaLanjut();
                                  },
                                  controlAffinity: ListTileControlAffinity.leading,
                                  title: const Text(
                                    'Mode Senyap/Jangan Ganggu HP sudah saya atur sendiri sesuai keinginan saya '
                                    '(boleh dinyalakan untuk menghindari gangguan notifikasi lain — suara '
                                    'peringatan ujian akan tetap terdengar meski mode senyap aktif).',
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(left: 8, right: 14, bottom: 8),
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: OutlinedButton(onPressed: KeamananService.bukaPengaturanDnd, child: const Text('Buka Pengaturan')),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_hasil.adaMasalah)
                      ElevatedButton(onPressed: _periksa, child: const Text('Periksa Ulang'))
                    else
                      ElevatedButton(onPressed: bolehLanjut ? _cobaLanjut : null, child: const Text('Lanjut')),
                  ],
                ),
        ),
      ),
    );
  }
}
