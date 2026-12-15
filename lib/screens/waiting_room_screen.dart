import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config.dart';
import '../theme.dart';
import '../models.dart';
import '../services/waiting_room.dart';
import '../services/supa.dart';
import '../services/retry.dart';
import '../services/antrian.dart';
import '../db/local_db.dart';
import 'exam/exam_screen.dart';
import 'konfirmasi_ujian_screen.dart';

class WaitingRoomScreen extends StatefulWidget {
  final Profil profil;
  final String? jadwalId;
  final String? token;
  const WaitingRoomScreen({super.key, required this.profil, this.jadwalId, this.token});
  @override
  State<WaitingRoomScreen> createState() => _WaitingRoomScreenState();
}

class _WaitingRoomScreenState extends State<WaitingRoomScreen> {
  WaitingRoom? _wr;
  int _sisa = 0;
  bool _mengunduh = false;
  String? _err;
  bool _errToken = false;
  late String? _token;

  @override
  void initState() {
    super.initState();
    _token = widget.token;
    if (widget.jadwalId == null) return; // hanya lihat jadwal, lewati antrean
    _siapkanAntrian();
  }

  // Makin banyak siswa yang masih antre mulai ujian di waktu yang sama, makin
  // dekat hitungan mundur ruang tunggu ke waitingRoomMaxSec (maksimal 2 menit).
  Future<void> _siapkanAntrian() async {
    final jumlahAntre = await Antrian.jumlah('ujian', Cfg.ujianAntrianJendelaDetik);
    final hi = Antrian.jeda(jumlahAntre, Cfg.waitingRoomMinSec * 1000, Cfg.waitingRoomMaxSec * 1000, Cfg.ujianAntrianRujukan) ~/ 1000;
    if (!mounted) return;
    final wr = WaitingRoom(lo: Cfg.waitingRoomMinSec, hi: hi.clamp(Cfg.waitingRoomMinSec, Cfg.waitingRoomMaxSec));
    setState(() { _wr = wr; _sisa = wr.totalDetik; });
    wr.sisaDetik.listen((v) => setState(() => _sisa = v));
    wr.start(_unduhSoal);
  }

  Future<void> _cobaLagi() async {
    _unduhSoal();
  }

  @override
  void dispose() {
    _wr?.dispose();
    super.dispose();
  }

  Future<void> _unduhSoal() async {
    setState(() => _mengunduh = true);
    try {
      final r = await retryBackoff(() => Supa.client.rpc('mulai_sesi_ujian', params: {'p_jadwal_id': widget.jadwalId, 'p_token': _token}));
      final sesiId = r['sesi_id'] as String;
      final jadwal = Map<String, dynamic>.from(r['jadwal']);
      final soalMentah = List<Map<String, dynamic>>.from(r['soal'].map((e) => Map<String, dynamic>.from(e)));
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
      // Langsung ke ExamScreen, tanpa layar pengecekan device lagi — semua syarat
      // (aplikasi pihak ketiga, kecerahan, dll) sudah dicek di awal setelah login
      // (lihat PerbaikanKeamananScreen), bukan di sini / sesudah ruang tunggu.
      Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => ExamScreen(sesiId: sesiId, profil: widget.profil),
      ));
    } on PostgrestException catch (e) {
      final salahToken = e.message.toLowerCase().contains('token');
      // Token ternyata salah/berubah (jarang: lolos cek awal tapi berubah pas hitungan mundur
      // selesai) -> langsung lompat balik ke halaman token+tata tertib, bukan popup di sini.
      if (salahToken && widget.jadwalId != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
        Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (_) => KonfirmasiUjianScreen(profil: widget.profil, jadwalId: widget.jadwalId!),
        ));
        return;
      }
      setState(() {
        _mengunduh = false;
        _err = e.message;
        _errToken = salahToken;
      });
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
                if (_wr == null && widget.jadwalId != null && !_mengunduh && _err == null) ...[
                  const CircularProgressIndicator(color: AppColors.accent),
                  const SizedBox(height: 18),
                  const Text('Menyiapkan antrean…'),
                ] else if (_mengunduh) ...[
                  const CircularProgressIndicator(color: AppColors.accent),
                  const SizedBox(height: 18),
                  const Text('Mengunduh paket soal…'),
                ] else if (_err != null) ...[
                  const Icon(Icons.wifi_off_rounded, size: 40, color: AppColors.bad),
                  const SizedBox(height: 14),
                  Text(_err!, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  ElevatedButton(onPressed: _cobaLagi, child: Text(_errToken ? 'Masukkan Token Lagi' : 'Coba Lagi')),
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
