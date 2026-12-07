import 'package:flutter/material.dart';
import '../theme.dart';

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

  @override
  void initState() {
    super.initState();
    _teks = widget.nilaiAwal;
  }

  void _tambahKarakter(String k) {
    setState(() => _teks += k);
    widget.onBerubah(_teks);
  }

  void _hapusKarakter() {
    if (_teks.isEmpty) return;
    setState(() => _teks = _teks.substring(0, _teks.length - 1));
    widget.onBerubah(_teks);
  }

  void _tambahBaris() {
    if (widget.maxBaris <= 1) return;
    _tambahKarakter('\n');
  }

  void _tambahSpasi() => _tambahKarakter(' ');

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GestureDetector(
          onTap: () => setState(() => _papanTerbuka = !_papanTerbuka),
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
        ),
        if (_papanTerbuka) ...[
          const SizedBox(height: 10),
          _PapanKetikKhusus(
            onKarakter: _tambahKarakter,
            onHapus: _hapusKarakter,
            onSpasi: _tambahSpasi,
            onBaris: widget.maxBaris > 1 ? _tambahBaris : null,
            onTutup: () => setState(() => _papanTerbuka = false),
          ),
        ],
      ],
    );
  }
}

class _PapanKetikKhusus extends StatefulWidget {
  final ValueChanged<String> onKarakter;
  final VoidCallback onHapus;
  final VoidCallback onSpasi;
  final VoidCallback? onBaris;
  final VoidCallback onTutup;
  const _PapanKetikKhusus({
    required this.onKarakter,
    required this.onHapus,
    required this.onSpasi,
    required this.onBaris,
    required this.onTutup,
  });

  @override
  State<_PapanKetikKhusus> createState() => _PapanKetikKhususState();
}

class _PapanKetikKhususState extends State<_PapanKetikKhusus> {
  bool _kapital = false;
  bool _angka = false;

  static const _barisHuruf = ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'];
  static const _barisAngka = ['1234567890', '-/:;()&@"', '.,?!\'#%+'];

  Widget _tombol(String teks, {VoidCallback? onTap, int flex = 1, Color? warna, Color? warnaTeks}) {
    return Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: SizedBox(
          height: 42,
          child: Material(
            color: warna ?? AppColors.surface,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onTap,
              child: Center(child: Text(teks, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: warnaTeks))),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final baris = _angka ? _barisAngka : _barisHuruf;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.line)),
      child: Column(
        children: [
          for (final b in baris)
            Row(
              children: [
                for (final c in b.split(''))
                  _tombol(_angka ? c : (_kapital ? c.toUpperCase() : c), onTap: () => widget.onKarakter(_angka ? c : (_kapital ? c.toUpperCase() : c))),
              ],
            ),
          Row(
            children: [
              if (!_angka) _tombol(_kapital ? 'ABC' : 'abc', flex: 2, onTap: () => setState(() => _kapital = !_kapital)),
              _tombol(_angka ? 'ABC' : '123', flex: 2, onTap: () => setState(() => _angka = !_angka)),
              _tombol('spasi', flex: 4, onTap: widget.onSpasi),
              if (widget.onBaris != null) _tombol('↵', flex: 1, onTap: widget.onBaris),
              _tombol('⌫', flex: 1, onTap: widget.onHapus, warna: AppColors.line),
            ],
          ),
          Row(
            children: [
              _tombol('Selesai', flex: 6, onTap: widget.onTutup, warna: AppColors.accent, warnaTeks: Colors.white),
            ],
          ),
        ],
      ),
    );
  }
}
