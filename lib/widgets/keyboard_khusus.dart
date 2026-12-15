import 'dart:async';
import 'package:flutter/material.dart';
import '../theme.dart';

/// Kolom isian jawaban yang TIDAK PERNAH memakai TextField/keyboard sistem.
/// Mengetik lewat papan ketik kustom (_PapanOverlay) yang dibangun agar
/// tampilan, posisi, cara muncul, dan animasi ketiknya semirip mungkin
/// dengan keyboard Android bawaan (Gboard/AOSP gaya default), supaya
/// keyboard pihak ketiga (yang mungkin disusupi AI) tidak pernah dipakai
/// sama sekali saat mengerjakan ujian.
class KolomInputAman extends StatefulWidget {
  final String nilaiAwal;
  final int maxBaris;
  final String label;
  final ValueChanged<String> onBerubah;
  const KolomInputAman({
    super.key,
    required this.nilaiAwal,
    required this.onBerubah,
    this.maxBaris = 1,
    this.label = 'Jawaban Anda',
  });

  @override
  State<KolomInputAman> createState() => _KolomInputAmanState();
}

class _KolomInputAmanState extends State<KolomInputAman> {
  late String _teks;
  bool _papanTerbuka = false;
  OverlayEntry? _overlay;

  @override
  void initState() {
    super.initState();
    _teks = widget.nilaiAwal;
  }

  @override
  void dispose() {
    _overlay?.remove();
    super.dispose();
  }

  void _ubahTeks(String v) {
    if (!mounted) return;
    setState(() => _teks = v);
    widget.onBerubah(v);
  }

  void _bukaPapan() {
    if (_overlay != null) return;
    setState(() => _papanTerbuka = true);
    _overlay = OverlayEntry(
      builder: (_) => _PapanOverlay(
        nilaiAwal: _teks,
        maxBaris: widget.maxBaris,
        onBerubah: _ubahTeks,
        onTutup: _tutupPapan,
      ),
    );
    Overlay.of(context).insert(_overlay!);
  }

  void _tutupPapan() {
    _overlay?.remove();
    _overlay = null;
    if (mounted) setState(() => _papanTerbuka = false);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _papanTerbuka ? null : _bukaPapan,
      child: Container(
        constraints: BoxConstraints(minHeight: widget.maxBaris > 1 ? 120 : 52),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _papanTerbuka ? AppColors.accent : AppColors.line, width: _papanTerbuka ? 1.6 : 1),
        ),
        child: Align(
          alignment: Alignment.topLeft,
          child: Text(
            _teks.isEmpty ? widget.label : _teks,
            style: _teks.isEmpty
                ? const TextStyle(color: AppColors.sub, fontSize: 14.5)
                : const TextStyle(color: AppColors.ink, fontSize: 14.5, height: 1.4),
          ),
        ),
      ),
    );
  }
}

/// Papan ketik yang disematkan (overlay) di dasar layar, persis posisi
/// keyboard Android asli, dengan animasi muncul geser-naik dari bawah.
class _PapanOverlay extends StatefulWidget {
  final String nilaiAwal;
  final int maxBaris;
  final ValueChanged<String> onBerubah;
  final VoidCallback onTutup;
  const _PapanOverlay({required this.nilaiAwal, required this.maxBaris, required this.onBerubah, required this.onTutup});

  @override
  State<_PapanOverlay> createState() => _PapanOverlayState();
}

class _PapanOverlayState extends State<_PapanOverlay> with SingleTickerProviderStateMixin {
  late String _teks;
  late AnimationController _ctrl;
  late Animation<Offset> _geser;

  @override
  void initState() {
    super.initState();
    _teks = widget.nilaiAwal;
    // Durasi & kurva mirip animasi tampil keyboard Android bawaan: cepat,
    // naik dari luar layar (bukan fade atau muncul tiba-tiba).
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 220));
    _geser = Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _tambah(String k) {
    _teks += k;
    widget.onBerubah(_teks);
  }

  void _hapus() {
    if (_teks.isEmpty) return;
    _teks = _teks.substring(0, _teks.length - 1);
    widget.onBerubah(_teks);
  }

  void _tutupDenganAnimasi() async {
    await _ctrl.reverse();
    widget.onTutup();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Area gelap transparan di atas konten lain, tap di luar papan = tutup
        // (persis seperti sentuh di luar area keyboard sistem).
        Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.translucent, onTap: _tutupDenganAnimasi)),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: SlideTransition(
            position: _geser,
            child: SafeArea(
              top: false,
              child: _PapanKetikAndroid(
                onKarakter: _tambah,
                onHapus: _hapus,
                enterBuatBaris: widget.maxBaris > 1,
                onEnter: widget.maxBaris > 1 ? () => _tambah('\n') : _tutupDenganAnimasi,
                onTutup: _tutupDenganAnimasi,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Warna & ukuran meniru tema keyboard Android bawaan (Gboard/AOSP) gaya
/// terang: latar abu muda, tombol huruf rata tanpa kotak, tombol fungsi
/// (shift/backspace/123/spasi/enter) punya latar abu agak gelap.
class _WarnaPapan {
  static const latar = Color(0xFFE4E7EB);
  static const tombolFungsi = Color(0xFFC9CDD3);
  static const tombolFungsiAktif = Color(0xFFADB2BA);
  static const teks = Color(0xFF1A1C1E);
}

class _PapanKetikAndroid extends StatefulWidget {
  final ValueChanged<String> onKarakter;
  final VoidCallback onHapus;
  final bool enterBuatBaris;
  final VoidCallback onEnter;
  final VoidCallback onTutup;
  const _PapanKetikAndroid({
    required this.onKarakter,
    required this.onHapus,
    required this.enterBuatBaris,
    required this.onEnter,
    required this.onTutup,
  });

  @override
  State<_PapanKetikAndroid> createState() => _PapanKetikAndroidState();
}

class _PapanKetikAndroidState extends State<_PapanKetikAndroid> {
  bool _kapital = false;
  bool _angka = false;
  Timer? _ulangHapus;

  static const _barisHuruf = ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'];
  static const _barisAngka = ['1234567890', "-/:;()₹&@\"", '.,?!\'#%+'];

  void _mulaiUlangHapus() {
    widget.onHapus();
    _ulangHapus?.cancel();
    _ulangHapus = Timer.periodic(const Duration(milliseconds: 90), (_) => widget.onHapus());
  }

  void _hentikanUlangHapus() {
    _ulangHapus?.cancel();
    _ulangHapus = null;
  }

  @override
  void dispose() {
    _ulangHapus?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baris = _angka ? _barisAngka : _barisHuruf;
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
      decoration: const BoxDecoration(color: _WarnaPapan.latar),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.enterBuatBaris)
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 24),
                iconSize: 18,
                icon: const Icon(Icons.keyboard_hide_outlined, color: _WarnaPapan.teks),
                onPressed: widget.onTutup,
              ),
            ),
          // Baris pertama: huruf rata (tanpa indent), seperti keyboard asli.
          _BarisTombol([for (final c in baris[0].split('')) _tombolHuruf(c)]),
          // Baris kedua: diberi jarak kiri-kanan separuh lebar tombol (stagger),
          // persis tata letak QWERTY asli.
          _BarisTombol([
            const Spacer(flex: 1),
            for (final c in baris[1].split('')) Expanded(flex: 2, child: _tombolHuruf(c)),
            const Spacer(flex: 1),
          ]),
          // Baris ketiga: diapit shift & backspace (hanya mode huruf).
          _BarisTombol([
            if (!_angka)
              _TombolFungsi(
                flex: 3,
                aktif: _kapital,
                child: Icon(_kapital ? Icons.keyboard_capslock : Icons.arrow_upward, size: 20, color: _WarnaPapan.teks),
                onTap: () => setState(() => _kapital = !_kapital),
              )
            else
              const Spacer(flex: 3),
            for (final c in baris[2].split('')) Expanded(flex: 2, child: _tombolHuruf(c)),
            _TombolFungsi(
              flex: 3,
              child: const Icon(Icons.backspace_outlined, size: 19, color: _WarnaPapan.teks),
              onTapDown: _mulaiUlangHapus,
              onTapUp: _hentikanUlangHapus,
              onTapCancel: _hentikanUlangHapus,
            ),
          ]),
          // Baris bawah: 123/ABC, koma, SPASI (paling lebar), titik, enter —
          // proporsi lebar mirip keyboard bawaan.
          _BarisTombol([
            _TombolFungsi(
              flex: 3,
              child: Text(_angka ? 'ABC' : '123', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _WarnaPapan.teks)),
              onTap: () => setState(() => _angka = !_angka),
            ),
            Expanded(flex: 2, child: _tombolHuruf(',', karakterAsli: true)),
            Expanded(
              flex: 10,
              child: _TombolBiasa(onTap: () => widget.onKarakter(' '), child: const SizedBox.shrink()),
            ),
            Expanded(flex: 2, child: _tombolHuruf('.', karakterAsli: true)),
            _TombolFungsi(
              flex: 3,
              warna: AppColors.accent,
              child: Icon(widget.enterBuatBaris ? Icons.keyboard_return : Icons.check, size: 19, color: Colors.white),
              onTap: widget.onEnter,
            ),
          ]),
        ],
      ),
    );
  }

  Widget _tombolHuruf(String c, {bool karakterAsli = false}) {
    final tampil = karakterAsli ? c : (_kapital ? c.toUpperCase() : c);
    return _TombolBiasa(onTap: () => widget.onKarakter(tampil), child: Text(tampil, style: const TextStyle(fontSize: 17, color: _WarnaPapan.teks)));
  }
}

Widget _BarisTombol(List<Widget> anak) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(children: anak),
    );

/// Tombol huruf biasa: rata tanpa kotak terlihat, hanya highlight abu saat
/// ditekan + sedikit mengecil (meniru "animasi ketik" keyboard Android).
class _TombolBiasa extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  const _TombolBiasa({required this.child, required this.onTap});
  @override
  State<_TombolBiasa> createState() => _TombolBiasaState();
}

class _TombolBiasaState extends State<_TombolBiasa> {
  bool _ditekan = false;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _ditekan = true),
        onTapUp: (_) => setState(() => _ditekan = false),
        onTapCancel: () => setState(() => _ditekan = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _ditekan ? 0.88 : 1,
          duration: const Duration(milliseconds: 70),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 70),
            height: 42,
            decoration: BoxDecoration(
              color: _ditekan ? Colors.white.withValues(alpha: 0.55) : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
            ),
            alignment: Alignment.center,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Tombol fungsi (shift, backspace, 123, enter): punya latar abu lebih
/// gelap, mendukung tap biasa atau tahan-ulang (untuk backspace).
class _TombolFungsi extends StatefulWidget {
  final Widget child;
  final int flex;
  final bool aktif;
  final Color? warna;
  final VoidCallback? onTap;
  final VoidCallback? onTapDown;
  final VoidCallback? onTapUp;
  final VoidCallback? onTapCancel;
  const _TombolFungsi({required this.child, this.flex = 1, this.aktif = false, this.warna, this.onTap, this.onTapDown, this.onTapUp, this.onTapCancel});
  @override
  State<_TombolFungsi> createState() => _TombolFungsiState();
}

class _TombolFungsiState extends State<_TombolFungsi> {
  bool _ditekan = false;
  @override
  Widget build(BuildContext context) {
    final warnaDasar = widget.warna ?? (widget.aktif ? _WarnaPapan.tombolFungsiAktif : _WarnaPapan.tombolFungsi);
    return Expanded(
      flex: widget.flex,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: GestureDetector(
          onTapDown: (_) {
            setState(() => _ditekan = true);
            widget.onTapDown?.call();
          },
          onTapUp: (_) {
            setState(() => _ditekan = false);
            widget.onTapUp?.call();
          },
          onTapCancel: () {
            setState(() => _ditekan = false);
            widget.onTapCancel?.call();
          },
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _ditekan ? 0.9 : 1,
            duration: const Duration(milliseconds: 70),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 90),
              height: 42,
              decoration: BoxDecoration(color: _ditekan ? warnaDasar.withValues(alpha: 0.7) : warnaDasar, borderRadius: BorderRadius.circular(8)),
              alignment: Alignment.center,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
