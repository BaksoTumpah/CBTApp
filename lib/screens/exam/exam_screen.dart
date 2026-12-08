import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../../theme.dart';
import '../../models.dart';
import '../../db/local_db.dart';
import '../../services/connectivity_service.dart';
import '../../services/sync_service.dart';
import '../../services/supa.dart';
import '../../config.dart';
import '../../services/keamanan_service.dart';
import '../../widgets/keyboard_khusus.dart';
import '../keamanan/perbaikan_screen.dart';

class ExamScreen extends StatefulWidget {
  final String sesiId;
  final Profil profil;
  const ExamScreen({super.key, required this.sesiId, required this.profil});
  @override
  State<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends State<ExamScreen> {
  List<Soal> _soal = [];
  Map<String, Map<String, Object?>> _jawaban = {};
  int _cur = 0;
  bool _loading = true;
  bool _online = true;
  late final ConnectivityService _conn;
  late final SyncService _sync;
  DateTime? _mulaiLokal;
  int? _durasiDetik;
  Timer? _ticker;
  int _sisaDetik = 0;
  StreamSubscription<bool>? _fokusSub;
  int _jumlahKehilanganFokus = 0;
  Timer? _pemeriksaBerkala;

  @override
  void initState() {
    super.initState();
    _conn = ConnectivityService()..start();
    _conn.onChange.listen((o) => setState(() => _online = o));
    _sync = SyncService(sesiId: widget.sesiId, connectivity: _conn)..start();
    _muat();
    _periksaIntegritas();
    _fokusSub = KeamananService.perubahanFokus.listen(_saatFokusBerubah);
    _pemeriksaBerkala = Timer.periodic(const Duration(seconds: 15), (_) => _periksaIntegritas());
  }

  void _saatFokusBerubah(bool adaFokus) {
    if (!adaFokus) {
      _jumlahKehilanganFokus++;
      KeamananService.bunyikanSirine();
      _catat('Layar kehilangan fokus', 'Kemungkinan ada tampilan lain (overlay/aplikasi lain) yang muncul di atas layar ujian. Kejadian ke-$_jumlahKehilanganFokus.');
    } else {
      KeamananService.hentikanSirine();
    }
  }

  Future<void> _catat(String jenis, String keterangan) async {
    try {
      await Supa.client.rpc('catat_pelanggaran', params: {
        'p_sesi_id': widget.sesiId,
        'p_jenis': jenis,
        'p_keterangan': keterangan,
      });
    } catch (_) {}
  }

  Future<void> _periksaIntegritas() async {
    final hasil = await KeamananService.periksaKeamanan(expectedCertSha256: Cfg.expectedCertSha256);
    if (!hasil.tandaTanganValid) {
      await _catat('Aplikasi dimodifikasi', 'Tanda tangan aplikasi tidak cocok dengan rilis resmi');
      await KeamananService.bunyikanSirine();
    }
    if (hasil.root) await _catat('Perangkat root', 'Terindikasi berdasarkan pemeriksaan sisi klien');
    if (hasil.customRom) await _catat('Custom ROM/emulator', 'Terindikasi berdasarkan pemeriksaan sisi klien');
    if (hasil.virtualSpace) await _catat('Aplikasi penggandaan/virtual space', 'Terindikasi berdasarkan pemeriksaan sisi klien');
    for (final p in hasil.aplikasiMod) {
      await _catat('Aplikasi mod/root manager', 'Paket terpasang: $p');
    }
    for (final p in hasil.aplikasiOverlay) {
      await _catat('Aplikasi dengan izin overlay', 'Paket terpasang: $p');
    }
    for (final p in hasil.layananAksesibilitas) {
      await _catat('Layanan aksesibilitas pihak ketiga', 'Paket terpasang: $p');
    }
    if (hasil.adaMasalah && mounted) {
      await KeamananService.bunyikanSirine();
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => PerbaikanKeamananScreen(tujuan: () => ExamScreen(sesiId: widget.sesiId, profil: widget.profil)),
      ));
    }
  }

  Future<void> _muat() async {
    final jadwal = await LocalDb.jadwalUntukSesi(widget.sesiId);
    final rows = await LocalDb.soalUntukSesi(widget.sesiId);
    _jawaban = await LocalDb.semuaJawaban(widget.sesiId);
    final soal = rows
        .map((r) => Soal.fromJson({
              'id': r['id'],
              'nomor': r['nomor'],
              'tipe': r['tipe'],
              'teks': r['teks'],
              'gambar_url': r['gambar_url'],
              'opsi': r['opsi_json'] == null ? [] : jsonDecode(r['opsi_json'] as String),
              'bobot': r['bobot'],
            }))
        .toList();
    _durasiDetik = ((jadwal?['durasi_menit'] as int?) ?? 90) * 60;
    _mulaiLokal = DateTime.now();
    _sisaDetik = _durasiDetik!;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final lewat = DateTime.now().difference(_mulaiLokal!).inSeconds;
      final sisa = _durasiDetik! - lewat;
      setState(() => _sisaDetik = sisa < 0 ? 0 : sisa);
      if (sisa <= 0) _selesai(auto: true);
    });
    setState(() {
      _soal = soal;
      _loading = false;
    });
  }

  Future<void> _jawab(String soalId, String val, {bool ragu = false}) async {
    await LocalDb.simpanJawaban(widget.sesiId, soalId, val, ragu: ragu);
    setState(() => _jawaban[soalId] = {'jawaban': val, 'ragu': ragu ? 1 : 0});
  }

  Future<void> _selesai({bool auto = false}) async {
    _ticker?.cancel();
    final ok = await _sync.flush();
    if (!mounted) return;
    try {
      await Supa.client.rpc('selesaikan_sesi_ujian', params: {'p_sesi_id': widget.sesiId});
    } catch (_) {
    }
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(auto ? 'Waktu Habis' : 'Ujian Selesai'),
        content: Text(ok ? 'Jawaban Anda telah tersimpan dan dikirim.' : 'Jawaban tersimpan di perangkat dan akan dikirim otomatis saat koneksi tersedia.'),
        actions: [TextButton(onPressed: () => Navigator.of(context)..pop()..pop(), child: const Text('Tutup'))],
      ),
    );
  }

  String _fmt(int s) {
    final h = (s ~/ 3600).toString().padLeft(2, '0');
    final m = ((s % 3600) ~/ 60).toString().padLeft(2, '0');
    final d = (s % 60).toString().padLeft(2, '0');
    return '$h:$m:$d';
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _fokusSub?.cancel();
    _pemeriksaBerkala?.cancel();
    KeamananService.hentikanSirine();
    _sync.dispose();
    _conn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final s = _soal[_cur];
    final cur = _jawaban[s.id]?['jawaban'] as String? ?? '';
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: _online ? AppColors.good.withValues(alpha: 0.1) : AppColors.warn.withValues(alpha: 0.12),
              padding: const EdgeInsets.symmetric(vertical: 4),
              width: double.infinity,
              child: Text(
                _online ? 'Online' : 'Offline — Tersimpan Lokal',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: _online ? AppColors.good : AppColors.warn),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Soal Nomor ${_cur + 1} / ${_soal.length}', style: Theme.of(context).textTheme.titleMedium),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(10)),
                    child: Text(_fmt(_sisaDetik), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
                  ),
                  IconButton(onPressed: _bukaDaftarSoal, icon: const Icon(Icons.grid_view_rounded)),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.teks, style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 14),
                    if (s.tipe == 'pilihan_ganda')
                      ...s.opsi.map((o) => _opsi(o['kode']!, o['teks']!, cur == o['kode'], () => _jawab(s.id, o['kode']!)))
                    else
                      KolomInputAman(
                        key: ValueKey(s.id),
                        nilaiAwal: cur,
                        maxBaris: s.tipe == 'esai' ? 8 : 1,
                        onBerubah: (v) => _jawab(s.id, v),
                      ),
                  ],
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                child: Row(
                  children: [
                    if (_cur > 0) Expanded(child: OutlinedButton(onPressed: () => setState(() => _cur--), child: const Text('Sebelumnya'))),
                    if (_cur > 0) const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _cur < _soal.length - 1 ? () => setState(() => _cur++) : () => _konfirmasiSelesai(),
                        style: _cur == _soal.length - 1 ? ElevatedButton.styleFrom(backgroundColor: AppColors.good) : null,
                        child: Text(_cur < _soal.length - 1 ? 'Berikutnya' : 'Selesai Ujian'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _opsi(String kode, String teks, bool sel, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: sel ? AppColors.accent : AppColors.line, width: sel ? 1.6 : 1),
            color: sel ? AppColors.accent.withValues(alpha: 0.06) : null,
          ),
          child: Row(children: [
            CircleAvatar(radius: 14, backgroundColor: sel ? AppColors.accent : AppColors.bg, child: Text(kode, style: TextStyle(color: sel ? Colors.white : AppColors.ink, fontWeight: FontWeight.w700, fontSize: 13))),
            const SizedBox(width: 12),
            Expanded(child: Text(teks)),
          ]),
        ),
      ),
    );
  }

  void _bukaDaftarSoal() {
    showModalBottomSheet(
      context: context,
      builder: (_) => GridView.builder(
        padding: const EdgeInsets.all(14),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 5, mainAxisSpacing: 8, crossAxisSpacing: 8),
        itemCount: _soal.length,
        itemBuilder: (_, i) {
          final done = (_jawaban[_soal[i].id]?['jawaban'] as String? ?? '').isNotEmpty;
          return InkWell(
            onTap: () {
              setState(() => _cur = i);
              Navigator.pop(context);
            },
            child: Container(
              decoration: BoxDecoration(
                color: done ? AppColors.accent : null,
                border: Border.all(color: AppColors.line),
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.center,
              child: Text('${i + 1}', style: TextStyle(color: done ? Colors.white : AppColors.ink, fontWeight: FontWeight.w700)),
            ),
          );
        },
      ),
    );
  }

  void _konfirmasiSelesai() {
    final belum = _soal.where((s) => (_jawaban[s.id]?['jawaban'] as String? ?? '').isEmpty).length;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Selesaikan ujian?'),
        content: Text('Setelah dikirim, jawaban tidak bisa diubah.${belum > 0 ? '\n$belum soal belum dijawab.' : ''}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Kembali')),
          ElevatedButton(onPressed: () {
            Navigator.pop(context);
            _selesai();
          }, child: const Text('Ya, Kirim Jawaban')),
        ],
      ),
    );
  }
}
