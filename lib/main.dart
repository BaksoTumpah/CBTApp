import 'dart:math';
import 'package:flutter/material.dart';
import 'config.dart';
import 'theme.dart';
import 'services/supa.dart';
import 'db/local_db.dart';
import 'models.dart';
import 'screens/login_screen.dart';
import 'screens/siswa_home_screen.dart';
import 'screens/staff/staff_home.dart';
import 'screens/keamanan/perbaikan_screen.dart';
import 'services/global_sync_sweeper.dart';
import 'services/sesi_tampilan.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalDb.open();
  await Supa.init();
  // Terus coba kirim jawaban ujian yang masih tersimpan lokal (sesi manapun),
  // selama aplikasi ini terbuka — termasuk kalau dibuka lagi di rumah nanti.
  GlobalSyncSweeper.start();
  runApp(const CbtApp());
}

class CbtApp extends StatelessWidget {
  const CbtApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: Cfg.appName,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const _Gerbang(),
      // Android 15+ (SDK 35+) wajibkan layar edge-to-edge: tanpa ini, menu/tombol paling
      // bawah di tiap layar bisa ketutup navbar virtual (gesture bar / tombol 3 bar).
      // Dipasang sekali di sini supaya berlaku ke semua layar, bukan ditambal satu-satu.
      builder: (context, child) => SafeArea(
        top: false,
        left: false,
        right: false,
        child: Stack(
          children: [
            child ?? const SizedBox.shrink(),
            // Watermark nama siswa, samar, di semua layar siswa — menyulitkan kalau layar
            // di-screenshot/di-OCR AI pihak ketiga untuk cari jawaban. Tidak menghalangi
            // ketukan (IgnorePointer) dan otomatis hilang kalau yang login bukan siswa.
            ValueListenableBuilder<String?>(
              valueListenable: SesiTampilan.namaSiswaAktif,
              builder: (_, nama, __) => nama == null ? const SizedBox.shrink() : IgnorePointer(child: _WatermarkNama(teks: nama)),
            ),
          ],
        ),
      ),
    );
  }
}

class _WatermarkNama extends StatelessWidget {
  final String teks;
  const _WatermarkNama({required this.teks});
  @override
  Widget build(BuildContext context) => Positioned.fill(child: CustomPaint(painter: _WatermarkPainter(teks)));
}

class _WatermarkPainter extends CustomPainter {
  final String teks;
  _WatermarkPainter(this.teks);

  @override
  void paint(Canvas canvas, Size size) {
    // Catatan: sebelumnya jarak antar nama (stepX/stepY) dihitung dari ukuran teks TANPA
    // rotasi, padahal teksnya digambar miring (-0.5 rad). Hasilnya rapat berlebihan: nama
    // di baris/kolom sebelah saling tumpang tindih lalu "nge-blur" jadi kabut abu rata satu
    // layar penuh — bukan pola watermark nama yang masih bisa dibaca. Sekarang jarak dihitung
    // dari lebar/tinggi kotak teks SETELAH diputar, ditambah jarak kosong yang cukup lebar,
    // supaya tiap nama berdiri sendiri-sendiri dan jelas berpola, bukan menyatu jadi kabut.
    const sudut = -0.5;
    final style = TextStyle(color: Colors.black.withValues(alpha: 0.09), fontSize: 13, fontWeight: FontWeight.w600);
    final tp = TextPainter(text: TextSpan(text: teks, style: style), textDirection: TextDirection.ltr)..layout();
    final cosA = cos(sudut).abs();
    final sinA = sin(sudut).abs();
    final lebarMiring = tp.width * cosA + tp.height * sinA;
    final tinggiMiring = tp.width * sinA + tp.height * cosA;
    final stepX = lebarMiring + 110;
    final stepY = tinggiMiring + 140;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(sudut);
    final span = size.width + size.height;
    for (double y = -span; y < span; y += stepY) {
      for (double x = -span; x < span; x += stepX) {
        tp.paint(canvas, Offset(x, y));
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WatermarkPainter oldDelegate) => oldDelegate.teks != teks;
}

class _Gerbang extends StatefulWidget {
  const _Gerbang();
  @override
  State<_Gerbang> createState() => _GerbangState();
}

class _GerbangState extends State<_Gerbang> {
  bool _cek = true;
  Profil? _profil;

  @override
  void initState() {
    super.initState();
    _periksa();
  }

  Future<void> _periksa() async {
    try {
      final sesi = Supa.client.auth.currentSession;
      if (sesi != null) {
        final r = await Supa.client.from('profil').select().eq('id', sesi.user.id).maybeSingle();
        if (r != null) _profil = Profil.fromJson(r);
      }
    } catch (_) {
      _profil = null;
    }
    if (_profil != null && _profil!.isSiswa) {
      SesiTampilan.namaSiswaAktif.value = _profil!.nama;
      // Mode ujian (sematkan layar) tidak lagi diaktifkan di sini — lihat catatan di
      // KonfirmasiUjianScreen, sekarang baru disematkan di halaman masukkan token.
    } else {
      SesiTampilan.namaSiswaAktif.value = null;
    }
    if (mounted) setState(() => _cek = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_cek) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final p = _profil;
    if (p == null) return const LoginScreen();
    if (p.isSiswa) {
      return PerbaikanKeamananScreen(tujuan: () => SiswaHomeScreen(profil: p));
    }
    return StaffHome(profil: p);
  }
}
