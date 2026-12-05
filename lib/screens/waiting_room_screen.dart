import 'dart:convert';
import 'package:flutter/material.dart';
import '../config.dart';
import '../theme.dart';
import '../models.dart';
import '../services/waiting_room.dart';
import '../services/supa.dart';
import '../db/local_db.dart';
import 'exam/exam_screen.dart';

/// Pola skalabilitas 1: ruang tunggu dengan jitter acak sebelum menembak API.
/// Hanya tampil saat siswa memulai sesi ujian (bukan saat sekadar login/lihat jadwal).
class WaitingRoomScreen extends StatefulWidget {
  final Profil profil;
  final String? jadwalId;
  const WaitingRoomScreen({super.key, required this.profil, this.jadwalId});
  @override
  State<WaitingRoomScreen> createState() => _WaitingRoomScreenState();
}

class _WaitingRoomScreenState extends State<WaitingRoomScreen> {
  late final WaitingRoom _wr;
  int _sisa = 0;
  bool _mengunduh = false;
  String? _err;

  @override
  void initState() {
    super.initState();
    if (widget.jadwalId == null) return; // hanya lihat jadwal, lewati antrean
    _wr = WaitingRoom(lo: Cfg.waitingRoomMinSec, hi: Cfg.waitingRoomMaxSec);
    _sisa = _wr.totalDetik;
    _wr.sisaDetik.listen((v) => setState(() => _sisa = v));
    _wr.start(_unduhSoal);
  }

  @override
  void dispose() {
    if (widget.jadwalId != null) _wr.dispose();
    super.dispose();
  }

  /// Dipanggil tepat setelah antrean 00:00. Timer durasi ujian baru dimulai setelah ini selesai,
  /// bukan selama menunggu — supaya siswa dengan antrean lebih panjang tidak dirugikan waktunya.
  Future<void> _unduhSoal() async {
    setState(() => _mengunduh = true);
    try {
      final r = await Supa.client.rpc('mulai_sesi_ujian', params: {'p_jadwal_id': widget.jadwalId});
      final sesiId = r['sesi_id'] as String;
      final jadwal = Map<String, dynamic>.from(r['jadwal']);
      final soalMentah = List<Map<String, dynamic>>.from(r['soal'].map((e) => Map<String, dynamic>.from(e)));
      // Urutkan sesuai urutan_soal yang ditetapkan RPC untuk sesi ini (acak-per-siswa atau sesuai nomor),
      // lalu ubah 'opsi' (list JSON) menjadi 'opsi_json' (teks) + beri nomor tampilan berurutan 1..n
      // sesuai kontrak kolom di LocalDb (soal_cache menyimpan opsi sebagai teks, bukan objek).
      final urutanId = (r['urutan_soal'] as List?)?.map((e) => e.toString()).toList() ?? soalMentah.map((e) => e['id'].toString()).toList();
      final byId = {for (final s in soalMentah) s['id'].toString(): s};
      var i = 0;
      final soalList = urutanId.where((id) => byId.containsKey(id)).map((id) {
        final s = byId[id]!;
        i++;
        return {
          'id': s['id'],
          'nomor': s['nomor'],
          'tipe': s['tipe'],
          'teks': s['teks'],
          'gambar_url': s['gambar_url'],
          'opsi_json': s['opsi'] == null ? null : jsonEncode(s['opsi']),
          'bobot': s['bobot'],
          'urutan_tampil': i,
        };
      }).toList();
      await LocalDb.simpanJadwalDanSoal(sesiId: sesiId, jadwal: jadwal, soalList: soalList);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => ExamScreen(sesiId: sesiId, profil: widget.profil)));
    } catch (e) {
      setState(() {
        _mengunduh = false;
        _err = 'Gagal mengambil paket soal. Periksa koneksi internet lalu coba lagi.';
      });
    }
  }

  String _fmt(int s) {
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final d = (s % 60).toString().padLeft(2, '0');
    return '$m:$d';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_mengunduh) ...[
                  const CircularProgressIndicator(color: AppColors.accent),
                  const SizedBox(height: 18),
                  const Text('Mengunduh paket soal…'),
                ] else if (_err != null) ...[
                  const Icon(Icons.wifi_off_rounded, size: 40, color: AppColors.bad),
                  const SizedBox(height: 14),
                  Text(_err!, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  ElevatedButton(onPressed: _unduhSoal, child: const Text('Coba Lagi')),
                ] else ...[
                  const Icon(Icons.hourglass_top_rounded, size: 40, color: AppColors.accent),
                  const SizedBox(height: 18),
                  Text(_fmt(_sisa), style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
                  const SizedBox(height: 14),
                  const Text('Sistem sedang menyiapkan lembar soal Anda.\nAnda akan masuk otomatis saat hitungan selesai.', textAlign: TextAlign.center),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
