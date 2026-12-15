import 'package:flutter/foundation.dart';

/// Nama siswa yang sedang login, dipakai untuk watermark samar di semua layar
/// siswa (lihat main.dart). null = tidak ada siswa yang sedang aktif (belum
/// login, atau yang login adalah guru/admin/superadmin).
class SesiTampilan {
  static final ValueNotifier<String?> namaSiswaAktif = ValueNotifier<String?>(null);
}
