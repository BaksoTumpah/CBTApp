import 'dart:io';

class IntegrityService {
  static const _jalurRootAndroid = [
    '/system/app/Superuser.apk',
    '/system/xbin/su',
    '/system/bin/su',
    '/sbin/su',
    '/system/app/Magisk',
    '/data/adb/magisk',
    '/system/xbin/magisk',
  ];

  static Future<bool> kemungkinanRootAtauVirtual() async {
    if (!Platform.isAndroid) return false;
    for (final jalur in _jalurRootAndroid) {
      try {
        if (await File(jalur).exists() || await Directory(jalur).exists()) return true;
      } catch (_) {}
    }
    return false;
  }
}
