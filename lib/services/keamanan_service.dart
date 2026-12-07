import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';

class HasilPemeriksaanKeamanan {
  final bool root;
  final bool customRom;
  final bool virtualSpace;
  final List<String> aplikasiMod;
  final List<String> aplikasiOverlay;
  final List<String> layananAksesibilitas;

  HasilPemeriksaanKeamanan({
    required this.root,
    required this.customRom,
    required this.virtualSpace,
    required this.aplikasiMod,
    required this.aplikasiOverlay,
    required this.layananAksesibilitas,
  });

  bool get adaMasalah =>
      root || customRom || virtualSpace || aplikasiMod.isNotEmpty || aplikasiOverlay.isNotEmpty || layananAksesibilitas.isNotEmpty;

  List<String> get daftarJenisMasalah {
    final hasil = <String>[];
    if (root) hasil.add('Perangkat root');
    if (customRom) hasil.add('Custom ROM/emulator');
    if (virtualSpace) hasil.add('Aplikasi penggandaan/virtual space');
    if (aplikasiMod.isNotEmpty) hasil.add('Aplikasi mod/auto-click/root manager');
    if (aplikasiOverlay.isNotEmpty) hasil.add('Aplikasi dengan izin overlay/mengambang');
    if (layananAksesibilitas.isNotEmpty) hasil.add('Layanan aksesibilitas pihak ketiga aktif');
    return hasil;
  }

  List<String> get semuaPaketBermasalah => [...aplikasiMod, ...aplikasiOverlay, ...layananAksesibilitas];

  static HasilPemeriksaanKeamanan kosong() => HasilPemeriksaanKeamanan(
        root: false,
        customRom: false,
        virtualSpace: false,
        aplikasiMod: const [],
        aplikasiOverlay: const [],
        layananAksesibilitas: const [],
      );

  factory HasilPemeriksaanKeamanan.fromMap(Map data) {
    List<String> daftar(Object? v) => v is List ? v.map((e) => e.toString()).toList() : <String>[];
    return HasilPemeriksaanKeamanan(
      root: data['root'] == true,
      customRom: data['customRom'] == true,
      virtualSpace: data['virtualSpace'] == true,
      aplikasiMod: daftar(data['aplikasiMod']),
      aplikasiOverlay: daftar(data['aplikasiOverlay']),
      layananAksesibilitas: daftar(data['layananAksesibilitas']),
    );
  }
}

class KeamananService {
  static const _saluranMetode = MethodChannel('cbt/keamanan');
  static const _saluranFokus = EventChannel('cbt/fokus');

  static Future<void> aktifkanModeUjian() async {
    if (!Platform.isAndroid) return;
    try {
      await _saluranMetode.invokeMethod('aktifkanModeUjian');
    } catch (_) {}
  }

  static Future<void> nonaktifkanModeUjian() async {
    if (!Platform.isAndroid) return;
    try {
      await _saluranMetode.invokeMethod('nonaktifkanModeUjian');
    } catch (_) {}
  }

  static Future<void> mintaIzinNotifikasiSenyap() async {
    if (!Platform.isAndroid) return;
    try {
      await _saluranMetode.invokeMethod('mintaIzinNotifikasiSenyap');
    } catch (_) {}
  }

  static Future<void> bukaPengaturanAplikasi(String paket) async {
    if (!Platform.isAndroid) return;
    try {
      await _saluranMetode.invokeMethod('bukaPengaturanAplikasi', {'paket': paket});
    } catch (_) {}
  }

  static Future<HasilPemeriksaanKeamanan> periksaKeamanan() async {
    if (!Platform.isAndroid) return HasilPemeriksaanKeamanan.kosong();
    try {
      final hasil = await _saluranMetode.invokeMethod('periksaKeamanan');
      if (hasil is Map) return HasilPemeriksaanKeamanan.fromMap(hasil);
    } catch (_) {}
    return HasilPemeriksaanKeamanan.kosong();
  }

  static Stream<bool> get perubahanFokus {
    if (!Platform.isAndroid) return const Stream.empty();
    return _saluranFokus.receiveBroadcastStream().map((e) => e == true).handleError((_) {});
  }
}
