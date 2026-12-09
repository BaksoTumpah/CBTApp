import 'package:flutter/material.dart';
import '../theme.dart';

/// Menampilkan logo sekolah dari assets/logo.png.
/// Kalau file belum ada, otomatis tampil ikon sekolah bawaan sebagai cadangan
/// supaya aplikasi tidak error walau logo belum ditambahkan.
class AppLogo extends StatelessWidget {
  final double size;
  const AppLogo({super.key, this.size = 32});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/logo.png',
      width: size,
      height: size,
      errorBuilder: (_, __, ___) => Icon(Icons.school_outlined, size: size, color: AppColors.accent),
    );
  }
}
