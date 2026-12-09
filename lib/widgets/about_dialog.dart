import 'package:flutter/material.dart';
import '../config.dart';
import '../theme.dart';

void tampilkanTentangAplikasi(BuildContext context) {
  showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Tentang Aplikasi'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(Cfg.appName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 10),
          Text('Versi Mesin: ${Cfg.engineVersion}', style: const TextStyle(color: AppColors.sub)),
          const SizedBox(height: 4),
          const Text('Arsitektur: Flutter (Android, Windows) + Supabase', style: TextStyle(color: AppColors.sub)),
          const SizedBox(height: 4),
          const Text('Pola skalabilitas: ruang tunggu, cache lokal offline-first, autosave berkala, pemulihan koneksi otomatis, koneksi terkelola', style: TextStyle(color: AppColors.sub, fontSize: 12)),
          const SizedBox(height: 14),
          Text('Developed by ${Cfg.developerCredit}', style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
      actions: [TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Tutup'))],
    ),
  );
}
