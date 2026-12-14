import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemChrome, SystemUiMode;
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

class _ExamScreenState extends State<ExamScreen> with WidgetsBindingObserver {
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
  StreamSubscription<int>? _syncStatusSub;
  int _belumSync = 0;
  int _jumlahKehilanganFokus = 0;
  Timer? _pemeriksaBerkala;
  int? _batasPelanggaran;
  int _jumlahPelanggaranServer = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _conn = ConnectivityService()..start();
    _conn.onChange.listen((o) => setState(() => _online = o));
    _sync = SyncService(sesiId: widget.sesiId, connectivity: _conn)..start();
    _syncStatusSub = _sync.statusBelumSync.listen((sisa) {
      if (mounted) setState(() => _belumSync = sisa);
    });
    KeamananService.tandaiUjianDimulai();
    _muat();
    _periksaIntegritas();
    // Android: deteksi kehilangan fokus granular (overlay/aplikasi lain) via kanal native.
    // Platform lain (Windows/macOS/iOS/Linux): tidak ada modul native setara, jadi dipakai
    // fallback siklus-hidup Flutter di didChangeAppLifecycleState di bawah supaya tetap ada
    // deteksi dasar saat siswa berpindah aplikasi/jendela selama ujian.
    if (Platform.isAndroid) {
      _fokusSub = KeamananService.perubahanFokus.listen(_saatFokusBerubah);
    }
    _pemeriksaBerkala = Timer.periodic(const Duration(seconds: 15), (_) => _periksaIntegritas());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (Platform.isAndroid) return; // sudah ditangani kanal native yang lebih akurat
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive || state == AppLifecycleState.hidden) {
      _saatFokusBerubah(false);
    } else if (state == AppLifecycleState.resumed) {
      _saatFokusBerubah(true);
    }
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
      await _muatHitunganPelanggaran();
    } catch (_) {}
  }

  // Tombol darurat: hanya untuk HP yang tidak bisa keluar dari mode terkunci lewat
  // navigasi biasa. Tetap dicatat sebagai pelanggaran dan suara peringatan tetap berbunyi.
  Future<void> _keluarDarurat() async {
    final sisa = await LocalDb.jumlahBelumSync(widget.sesiId);
    if (!mounted) return;
    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Aplikasi Ujian?'),
        content: Text(
          'Tombol ini hanya untuk keadaan darurat kalau HP tidak bisa keluar dari mode terkunci lewat '
          'navigasi biasa. Keluar sekarang akan dicatat sebagai pelanggaran dan suara peringatan akan '
          'tetap berbunyi.\n\n'
          '${sisa > 0 ? 'PERHATIAN: masih ada $sisa jawaban yang BELUM terkirim ke server (baru tersimpan di HP ini). '
              'Jawaban itu tetap aman selama HP ini tidak dihapus datanya, dan aplikasi akan tetap mencoba '
              'mengirimnya kalau dibuka lagi sebelum waktu ujian habis. Tetap yakin mau keluar sekarang?'
              : 'Semua jawaban yang sudah diisi sudah tersimpan di server.'}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ya, Keluar')),
        ],
      ),
    );
    if (konfirmasi != true) return;
    await _catat('Keluar paksa', 'Siswa menekan tombol keluar darurat dari dalam aplikasi ujian.');
    await KeamananService.keluarPaksaDenganPeringatan();
  }

  Future<void> _muatHitunganPelanggaran() async {
    try {
      final r = await Supa.client.from('pelanggaran').select('id').eq('sesi_id', widget.sesiId);
      if (mounted) setState(() => _jumlahPelanggaranServer = (r as List).length);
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
    _batasPelanggaran = jadwal?['batas_pelanggaran'] as int?;
    _muatHitunganPelanggaran();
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

  Future<void> _jawab(String soalId, String val, {bool? ragu}) async {
    final raguFinal = ragu ?? ((_jawaban[soalId]?['ragu'] as int? ?? 0) == 1);
    await LocalDb.simpanJawaban(widget.sesiId, soalId, val, ragu: raguFinal);
    setState(() => _jawaban[soalId] = {'jawaban': val, 'ragu': raguFinal ? 1 : 0});
    final sisa = await LocalDb.jumlahBelumSync(widget.sesiId);
    if (mounted) setState(() => _belumSync = sisa);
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
    WidgetsBinding.instance.removeObserver(this);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _ticker?.cancel();
    _fokusSub?.cancel();
    _syncStatusSub?.cancel();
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
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_belumSync == 0 ? Icons.cloud_done_rounded : Icons.cloud_upload_rounded,
                      size: 15, color: _belumSync == 0 ? AppColors.good : AppColors.warn),
                  const SizedBox(width: 5),
                  Text(
                    _belumSync == 0 ? 'Semua jawaban tersimpan di server' : '$_belumSync jawaban belum terkirim (aman di HP)',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _belumSync == 0 ? AppColors.good : AppColors.warn),
                  ),
                ],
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
                  IconButton(
                    onPressed: _keluarDarurat,
                    icon: const Icon(Icons.exit_to_app, color: AppColors.bad),
                    tooltip: 'Keluar Darurat',
                  ),
                ],
              ),
            ),
            if (_batasPelanggaran != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                child: Text(
                  'Pelanggaran: $_jumlahPelanggaranServer dari maksimal $_batasPelanggaran',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _jumlahPelanggaranServer > 0 ? AppColors.warn : AppColors.sub,
                  ),
                ),
              ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.teks, style: Theme.of(context).textTheme.bodyMedium),
                    if (s.gambarUrl != null && s.gambarUrl!.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(
                          s.gambarUrl!,
                          fit: BoxFit.contain,
                          loadingBuilder: (c, child, prog) => prog == null ? child : const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
                          errorBuilder: (c, e, st) => const Padding(padding: EdgeInsets.all(12), child: Text('Gagal memuat gambar.', style: TextStyle(color: AppColors.sub))),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    _isiJawaban(s, cur),
                    const SizedBox(height: 10),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: (_jawaban[s.id]?['ragu'] as int? ?? 0) == 1,
                      onChanged: (v) => _jawab(s.id, cur, ragu: v ?? false),
                      title: const Text('Tandai ragu-ragu', style: TextStyle(fontSize: 13)),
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

  Widget _isiJawaban(Soal s, String cur) {
    switch (s.tipe) {
      case 'pilihan_ganda':
        return Column(children: s.opsi.map((o) => _opsi(o['kode']!, o['teks']!, cur == o['kode'], () => _jawab(s.id, o['kode']!))).toList());
      case 'pilihan_ganda_kompleks':
        final dipilih = cur.split(',').map((e) => e.trim().toUpperCase()).where((e) => e.isNotEmpty).toSet();
        return Column(children: [
          const Align(alignment: Alignment.centerLeft, child: Text('Boleh memilih lebih dari satu jawaban.', style: TextStyle(fontSize: 12, color: AppColors.sub))),
          const SizedBox(height: 6),
          ...s.opsi.map((o) {
            final kode = o['kode']!;
            final sel = dipilih.contains(kode);
            return _opsi(kode, o['teks']!, sel, () {
              final baru = {...dipilih};
              sel ? baru.remove(kode) : baru.add(kode);
              final urut = baru.toList()..sort();
              _jawab(s.id, urut.join(','));
            }, kotak: true);
          }),
        ]);
      case 'benar_salah':
        return Row(children: [
          Expanded(child: _opsi('B', 'Benar', cur.toLowerCase() == 'benar', () => _jawab(s.id, 'benar'))),
          const SizedBox(width: 8),
          Expanded(child: _opsi('S', 'Salah', cur.toLowerCase() == 'salah', () => _jawab(s.id, 'salah'))),
        ]);
      case 'menjodohkan':
        Map<String, String> pasangan = {};
        if (cur.isNotEmpty) {
          try {
            pasangan = Map<String, String>.from(jsonDecode(cur) as Map);
          } catch (_) {}
        }
        final kanan = s.opsiKanan;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: s.opsiKiri.map((kiri) {
            final kodeKiri = kiri['kode']!;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 3, child: Padding(padding: const EdgeInsets.only(top: 12), child: Text(kiri['teks']!))),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    value: pasangan[kodeKiri],
                    isExpanded: true,
                    decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
                    hint: const Text('Pilih'),
                    items: [for (final k in kanan) DropdownMenuItem(value: k['kode'], child: Text('${k['kode']}. ${k['teks']}', overflow: TextOverflow.ellipsis))],
                    onChanged: (v) {
                      final baru = {...pasangan};
                      if (v == null) {
                        baru.remove(kodeKiri);
                      } else {
                        baru[kodeKiri] = v;
                      }
                      _jawab(s.id, jsonEncode(baru));
                    },
                  ),
                ),
              ]),
            );
          }).toList(),
        );
      default: // isian_singkat, esai
        return KolomInputAman(
          key: ValueKey(s.id),
          nilaiAwal: cur,
          maxBaris: s.tipe == 'esai' ? 8 : 1,
          onBerubah: (v) => _jawab(s.id, v),
        );
    }
  }

  Widget _opsi(String kode, String teks, bool sel, VoidCallback onTap, {bool kotak = false}) {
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
            if (kotak)
              Icon(sel ? Icons.check_box : Icons.check_box_outline_blank, color: sel ? AppColors.accent : AppColors.sub, size: 22)
            else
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
          final ragu = (_jawaban[_soal[i].id]?['ragu'] as int? ?? 0) == 1;
          final warna = ragu ? AppColors.warn : (done ? AppColors.accent : null);
          return InkWell(
            onTap: () {
              setState(() => _cur = i);
              Navigator.pop(context);
            },
            child: Container(
              decoration: BoxDecoration(
                color: warna,
                border: Border.all(color: AppColors.line),
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.center,
              child: Text('${i + 1}', style: TextStyle(color: warna != null ? Colors.white : AppColors.ink, fontWeight: FontWeight.w700)),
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
