import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../theme.dart';
import '../models.dart';
import '../services/supa.dart';
import '../services/keamanan_service.dart';
import 'waiting_room_screen.dart';

class KonfirmasiUjianScreen extends StatefulWidget {
  final Profil profil;
  final String jadwalId;
  const KonfirmasiUjianScreen({super.key, required this.profil, required this.jadwalId});
  @override
  State<KonfirmasiUjianScreen> createState() => _KonfirmasiUjianScreenState();
}

class _KonfirmasiUjianScreenState extends State<KonfirmasiUjianScreen> {
  Map<String, dynamic>? _info;
  bool _loading = true;
  String? _err;
  bool _setuju = false;
  bool _memeriksaToken = false;
  String? _errToken;
  final _tokenCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Aplikasi disematkan (lock task/kiosk) mulai di halaman ini — halaman masukkan token +
    // tata tertib — bukan sejak login. Supaya siswa masih bebas pakai HP normal sampai
    // benar-benar commit mau mulai ujian.
    KeamananService.aktifkanModeUjian();
    _muat();
  }

  @override
  void dispose() {
    _tokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _muat() async {
    setState(() { _loading = true; _err = null; });
    try {
      final r = await Supa.client.rpc('jadwal_info_konfirmasi', params: {'p_jadwal_id': widget.jadwalId});
      setState(() { _info = Map<String, dynamic>.from(r as Map); _loading = false; });
    } catch (e) {
      setState(() { _err = 'Gagal memuat info ujian. Periksa koneksi internet.'; _loading = false; });
    }
  }

  String _fmt(String? iso) {
    final d = DateTime.tryParse(iso ?? '');
    if (d == null) return '-';
    return DateFormat('dd MMM yyyy HH:mm').format(d.toLocal());
  }

  Future<void> _mulai() async {
    final statusToken = _info?['status_token'] as String?;
    final token = statusToken == 'aktif' ? _tokenCtrl.text.trim() : null;
    setState(() { _memeriksaToken = true; _errToken = null; });
    try {
      // Cek token DULU (cepat, tanpa antre) sebelum masuk ruang tunggu, supaya siswa
      // yang salah ketik token langsung tahu sekarang, tidak perlu nunggu hitungan
      // mundur ruang tunggu (bisa sampai 2 menit) baru ketahuan salah.
      await Supa.client.rpc('periksa_token_ujian', params: {'p_jadwal_id': widget.jadwalId, 'p_token': token});
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => WaitingRoomScreen(profil: widget.profil, jadwalId: widget.jadwalId, token: token),
      ));
    } on PostgrestException catch (e) {
      if (!mounted) return;
      setState(() { _memeriksaToken = false; _errToken = e.message; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _memeriksaToken = false; _errToken = 'Gagal memeriksa token. Periksa koneksi internet lalu coba lagi.'; });
    }
  }

  bool _sedangKembali = false;

  // Tombol back manual: antisipasi kalau siswa salah klik jadwal ujian. Back sistem
  // (tombol/gestur HP) sengaja tetap diblokir selama di halaman ini (lock task sudah aktif),
  // jadi ini satu-satunya jalan keluar yang disengaja, bukan celah keamanan — lepas sematan
  // dulu baru kembali ke daftar jadwal.
  Future<void> _kembali() async {
    if (_sedangKembali) return;
    setState(() => _sedangKembali = true);
    await KeamananService.nonaktifkanModeUjian();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    // canPop: false + onPopInvokedWithResult: jaga-jaga supaya pop (termasuk gestur back
    // prediktif Android 13+) tidak pernah lolos tanpa lewat _kembali() dulu (lepas sematan).
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _kembali();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Konfirmasi Ujian'),
          leading: _sedangKembali
              ? const Padding(padding: EdgeInsets.all(14), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))
              : IconButton(icon: const Icon(Icons.arrow_back), tooltip: 'Kembali ke Jadwal Ujian', onPressed: _kembali),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _err != null
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_err!, textAlign: TextAlign.center)))
                : _isi(),
      ),
    );
  }

  Widget _isi() {
    final info = _info!;
    final statusToken = info['status_token'] as String? ?? 'tidak_ada';
    final bisaMulai = _setuju && (statusToken != 'tertutup') && (statusToken != 'aktif' || _tokenCtrl.text.trim().isNotEmpty);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${info['mapel'] ?? '-'}'.toUpperCase(), style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('${info['nama']}', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
          ]),
        ),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: _kartuInfo('Jumlah Soal', '${info['jumlah_soal']}')),
          const SizedBox(width: 10),
          Expanded(child: _kartuInfo('Durasi', '${info['durasi_menit']} menit')),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _kartuInfo('Mulai', _fmt(info['mulai'] as String?))),
          const SizedBox(width: 10),
          Expanded(child: _kartuInfo('Berakhir', _fmt(info['selesai'] as String?))),
        ]),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: AppColors.bg, border: Border.all(color: AppColors.line), borderRadius: BorderRadius.circular(10)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Tata Tertib Ujian', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            _aturan('1', 'Ujian dikerjakan dalam mode layar penuh terkunci. Jangan mencoba keluar dari mode ini.'),
            _aturan('2', 'Dilarang membuka aplikasi lain, jendela mengambang, atau mengaktifkan fitur bantuan aksesibilitas selama ujian.'),
            _aturan('3', 'Dilarang menggunakan perangkat yang sudah di-root, custom ROM, aplikasi kloning/ruang virtual, atau aplikasi ujian yang telah dimodifikasi.'),
            _aturan('4', 'Pelanggaran akan tercatat otomatis beserta peringatan suara. Setelah melewati ${info['batas_pelanggaran']} kali pelanggaran, ujian otomatis dihentikan (didiskualifikasi).'),
            _aturan('5', 'Jawaban tersimpan otomatis setiap kali Anda memilih atau mengubah jawaban.'),
            _aturan('6', 'Ujian otomatis dikumpulkan ketika waktu habis.'),
          ]),
        ),
        const SizedBox(height: 16),
        if (statusToken == 'tertutup')
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xFFFEF3C7), border: Border.all(color: AppColors.warn), borderRadius: BorderRadius.circular(10)),
            child: const Text(
              'Token ujian sedang ditutup oleh pengawas. Ujian belum dapat dimulai. Tunggu pengumuman pengawas.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.warn),
            ),
          )
        else ...[
          if (statusToken == 'aktif') ...[
            const Text('Token Ujian', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            TextField(
              controller: _tokenCtrl,
              textCapitalization: TextCapitalization.characters,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, letterSpacing: 6, fontWeight: FontWeight.w700),
              decoration: const InputDecoration(border: OutlineInputBorder(), hintText: '- - - - - -'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 4),
            const Text('Token diberikan oleh pengawas ujian.', style: TextStyle(color: AppColors.sub, fontSize: 12.5)),
            const SizedBox(height: 14),
          ],
          if (_errToken != null) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFFEE2E2), border: Border.all(color: AppColors.bad), borderRadius: BorderRadius.circular(10)),
              child: Text(_errToken!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.bad)),
            ),
            const SizedBox(height: 10),
          ],
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _setuju,
            onChanged: (v) => setState(() => _setuju = v ?? false),
            title: const Text('Saya telah membaca dan menyetujui tata tertib ujian.'),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: (bisaMulai && !_memeriksaToken) ? _mulai : null,
              style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
              child: _memeriksaToken
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Mulai Mengerjakan'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _kartuInfo(String label, String nilai) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.bg, border: Border.all(color: AppColors.line), borderRadius: BorderRadius.circular(10)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: AppColors.sub, fontSize: 12.5)),
        const SizedBox(height: 4),
        Text(nilai, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
      ]),
    );
  }

  Widget _aturan(String nomor, String teks) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('$nomor. ', style: const TextStyle(fontWeight: FontWeight.w600)),
        Expanded(child: Text(teks, style: const TextStyle(fontSize: 13))),
      ]),
    );
  }
}
