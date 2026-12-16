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
    // Catatan: sebelumnya jarak antar nama dihitung dari rumus (lebar teks + jarak tetap),
    // yang untuk nama panjang/pendek tertentu bisa jadi terlalu rapat, saling tumpang tindih,
    // lalu "nge-blur" jadi kabut abu rata satu layar — bukan pola nama yang masih kebaca.
    // Sekarang jumlah barisnya DIBATASI TETAP (grid 3 kolom x 6 baris = 18 nama total,
    // berapa pun panjang nama & berapa pun ukuran layar), jadi dijamin selalu renggang.
    const sudut = -0.5;
    // Dibuat padat (banyak pengulangan) seperti watermark TikTok — jumlah baris/kolom
    // TETAP (bukan dari rumus jarak dinamis yang gampang salah hitung), jadi tetap
    // dijamin terkendali & tidak bisa "nge-blur" jadi kabut biar sepadat apa pun.
    const kolom = 4;
    const baris = 10;
    final style = TextStyle(color: Colors.black.withValues(alpha: 0.12), fontSize: 12, fontWeight: FontWeight.w600);
    final tp = TextPainter(text: TextSpan(text: teks, style: style), textDirection: TextDirection.ltr, maxLines: 1)..layout();
    final lebarSel = size.width / kolom;
    final tinggiSel = size.height / baris;
    for (var b = 0; b < baris; b++) {
      for (var k = 0; k < kolom; k++) {
        // Selang-seling kolom tiap baris ganjil, supaya polanya tidak berbaris lurus kaku.
        final geser = (b.isOdd) ? lebarSel / 2 : 0.0;
        final x = k * lebarSel + lebarSel / 2 + geser;
        final y = b * tinggiSel + tinggiSel / 2;
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(sudut);
        tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
        canvas.restore();
      }
    }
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
