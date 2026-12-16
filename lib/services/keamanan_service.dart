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
  final bool tandaTanganValid;

  HasilPemeriksaanKeamanan({
    required this.root,
    required this.customRom,
    required this.virtualSpace,
    required this.aplikasiMod,
    required this.aplikasiOverlay,
    required this.layananAksesibilitas,
    this.tandaTanganValid = true,
  });

  // Catatan: kecerahan layar & DND SENGAJA tidak lagi masuk ke sini (bukan dideteksi &
  // diblokir otomatis oleh aplikasi). Pembacaan kecerahan via Settings.System.SCREEN_BRIGHTNESS
  // tidak akurat di sebagian HP (terutama saat Kecerahan Otomatis aktif), dan memaksa izin DND
  // berarti aplikasi minta akses khusus — dua-duanya tidak diinginkan. Sebagai gantinya,
  // keduanya jadi daftar centang manual yang diisi jujur oleh siswa sendiri (lihat
  // perbaikan_screen.dart), berlaku sama di Android & iOS tanpa butuh API native apa pun.
  bool get adaMasalah =>
      root ||
      customRom ||
      virtualSpace ||
      aplikasiMod.isNotEmpty ||
      aplikasiOverlay.isNotEmpty ||
      layananAksesibilitas.isNotEmpty ||
      !tandaTanganValid;

  List<String> get daftarJenisMasalah {
    final hasil = <String>[];
    if (!tandaTanganValid) hasil.add('Aplikasi terdeteksi dimodifikasi/bukan rilis asli');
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
        tandaTanganValid: true,
      );

  factory HasilPemeriksaanKeamanan.fromMap(Map data, {bool tandaTanganValid = true}) {
    List<String> daftar(Object? v) => v is List ? v.map((e) => e.toString()).toList() : <String>[];
    return HasilPemeriksaanKeamanan(
      root: data['root'] == true,
      customRom: data['customRom'] == true,
      virtualSpace: data['virtualSpace'] == true,
      aplikasiMod: daftar(data['aplikasiMod']),
      aplikasiOverlay: daftar(data['aplikasiOverlay']),
      layananAksesibilitas: daftar(data['layananAksesibilitas']),
      tandaTanganValid: tandaTanganValid,
    );
  }
}

class StatusDnd {
  final bool diizinkan;
  final bool aktif;
  StatusDnd({required this.diizinkan, required this.aktif});
  factory StatusDnd.fromMap(Map data) => StatusDnd(
        diizinkan: data['diizinkan'] == true,
        aktif: data['aktif'] == true,
      );
  static StatusDnd kosong() => StatusDnd(diizinkan: false, aktif: false);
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

  static Future<void> tandaiUjianDimulai() async {
    if (!Platform.isAndroid) return;
    try {
      await _saluranMetode.invokeMethod('tandaiUjianDimulai');
    } catch (_) {}
  }

  static Future<void> keluarPaksaDenganPeringatan() async {
    if (!Platform.isAndroid) return;
    try {
      await _saluranMetode.invokeMethod('keluarPaksaDenganPeringatan');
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

  /// Buka layar Pengaturan Suara/DND bawaan Android (BUKAN layar izin akses
  /// khusus "Notification Policy Access"). Siswa menyalakan/mematikan DND
  /// sendiri dari sini, aplikasi tidak pernah meminta izin khusus apa pun.
  static Future<void> bukaPengaturanDnd() async {
    if (!Platform.isAndroid) return;
    try {
      await _saluranMetode.invokeMethod('bukaPengaturanDnd');
    } catch (_) {}
  }

  static Future<void> bukaPengaturanKecerahan() async {
    if (!Platform.isAndroid) return;
    try {
      await _saluranMetode.invokeMethod('bukaPengaturanKecerahan');
    } catch (_) {}
  }

  static Future<void> bunyikanSirine() async {
    if (!Platform.isAndroid) return;
    try {
      await _saluranMetode.invokeMethod('bunyikanSirine');
    } catch (_) {}
  }

  static Future<void> hentikanSirine() async {
    if (!Platform.isAndroid) return;
    try {
      await _saluranMetode.invokeMethod('hentikanSirine');
    } catch (_) {}
  }

  static Future<int> cekKecerahanLayar() async {
    if (!Platform.isAndroid) return 255;
    try {
      final v = await _saluranMetode.invokeMethod('cekKecerahanLayar');
      if (v is int) return v;
    } catch (_) {}
    return -1;
  }

  static Future<StatusDnd> cekStatusDnd() async {
    if (!Platform.isAndroid) return StatusDnd(diizinkan: true, aktif: true);
    try {
      final v = await _saluranMetode.invokeMethod('cekStatusDnd');
      if (v is Map) return StatusDnd.fromMap(v);
    } catch (_) {}
    return StatusDnd.kosong();
  }

  static Future<bool> verifikasiTandaTangan(String harapan) async {
    if (!Platform.isAndroid) return true;
    if (harapan.isEmpty) return true;
    try {
      final v = await _saluranMetode.invokeMethod('verifikasiTandaTangan', {'harapan': harapan});
      if (v is bool) return v;
    } catch (_) {}
    return false;
  }

  static Future<HasilPemeriksaanKeamanan> periksaKeamanan({String expectedCertSha256 = ''}) async {
    if (!Platform.isAndroid) return HasilPemeriksaanKeamanan.kosong();
    try {
      final hasil = await _saluranMetode.invokeMethod('periksaKeamanan');
      final tandaTanganValid = await verifikasiTandaTangan(expectedCertSha256);
      if (hasil is Map) return HasilPemeriksaanKeamanan.fromMap(hasil, tandaTanganValid: tandaTanganValid);
    } catch (_) {}
    return HasilPemeriksaanKeamanan.kosong();
  }

  static Stream<bool> get perubahanFokus {
    if (!Platform.isAndroid) return const Stream.empty();
    return _saluranFokus.receiveBroadcastStream().map((e) => e == true).handleError((_) {});
  }
}
