import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Ulangi [aksi] dengan jeda makin lama (exponential backoff + jitter) kalau
/// kegagalannya terlihat sementara (Supabase sedang kewalahan/koneksi putus),
/// bukan kesalahan bisnis (token salah, password salah, dll — itu tidak diulang).
/// Dipakai di jalur yang rawan diserbu bersamaan: login dan mulai ujian.
Future<T> retryBackoff<T>(
  Future<T> Function() aksi, {
  int percobaan = 3,
  int dasarMs = 1200,
}) async {
  final rng = Random();
  for (var i = 0; i < percobaan; i++) {
    try {
      return await aksi();
    } catch (e) {
      if (i == percobaan - 1 || !_bisaDiulang(e)) rethrow;
      final tunggu = dasarMs * (1 << i) + rng.nextInt(dasarMs);
      await Future.delayed(Duration(milliseconds: tunggu));
    }
  }
  throw StateError('retryBackoff: tidak tercapai');
}

bool _bisaDiulang(Object e) {
  if (e is TimeoutException) return true;
  if (e is SocketException) return true;
  if (e is PostgrestException) {
    final kode = e.code;
    if (kode != null && (kode.startsWith('5') || kode == '429' || kode == '408')) return true;
    final pesan = e.message.toLowerCase();
    return pesan.contains('timeout') || pesan.contains('connection') || pesan.contains('temporar');
  }
  if (e is AuthException) return false; // kredensial salah dll — jangan diulang
  return false;
}
