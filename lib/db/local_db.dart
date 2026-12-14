import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class LocalDb {
  static Database? _db;

  static Future<Database> open() async {
    if (_db != null) return _db!;
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    final dir = await getApplicationSupportDirectory();
    final path = p.join(dir.path, 'cbtsmansa_local.db');
    _db = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, v) async {
          await db.execute('''
            CREATE TABLE jadwal_cache (
              id TEXT PRIMARY KEY, sesi_id TEXT, nama TEXT, mapel TEXT,
              durasi_menit INTEGER, mulai TEXT, selesai TEXT, diunduh_pada TEXT,
              batas_pelanggaran INTEGER
            )''');
          await db.execute('''
            CREATE TABLE soal_cache (
              id TEXT PRIMARY KEY, sesi_id TEXT, nomor INTEGER, tipe TEXT,
              teks TEXT, gambar_url TEXT, opsi_json TEXT, bobot REAL,
              urutan_tampil INTEGER
            )''');
          await db.execute('''
            CREATE TABLE jawaban_lokal (
              sesi_id TEXT, soal_id TEXT, jawaban TEXT, ragu INTEGER DEFAULT 0,
              updated_at TEXT, synced INTEGER DEFAULT 0,
              PRIMARY KEY (sesi_id, soal_id)
            )''');
          await db.execute('CREATE INDEX idx_jawaban_sync ON jawaban_lokal (sesi_id, synced)');
        },
        onUpgrade: (db, oldV, newV) async {
          if (oldV < 2) {
            await db.execute('ALTER TABLE jadwal_cache ADD COLUMN batas_pelanggaran INTEGER');
          }
        },
      ),
    );
    return _db!;
  }

  static Future<void> simpanJadwalDanSoal({
    required String sesiId,
    required Map<String, dynamic> jadwal,
    required List<Map<String, dynamic>> soalList,
  }) async {
    final db = await open();
    await db.transaction((txn) async {
      await txn.insert('jadwal_cache', {
        'id': jadwal['id'],
        'sesi_id': sesiId,
        'nama': jadwal['nama'],
        'mapel': jadwal['mapel'],
        'durasi_menit': jadwal['durasi_menit'],
        'mulai': jadwal['mulai'],
        'selesai': jadwal['selesai'],
        'diunduh_pada': DateTime.now().toIso8601String(),
        'batas_pelanggaran': jadwal['batas_pelanggaran'],
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      for (final s in soalList) {
        await txn.insert('soal_cache', {
          'id': s['id'],
          'sesi_id': sesiId,
          'nomor': s['nomor'],
          'tipe': s['tipe'],
          'teks': s['teks'],
          'gambar_url': s['gambar_url'],
          'opsi_json': s['opsi_json'],
          'bobot': s['bobot'],
          'urutan_tampil': s['urutan_tampil'],
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  static Future<List<Map<String, Object?>>> soalUntukSesi(String sesiId) async {
    final db = await open();
    return db.query('soal_cache', where: 'sesi_id = ?', whereArgs: [sesiId], orderBy: 'urutan_tampil ASC');
  }

  static Future<Map<String, Object?>?> jadwalUntukSesi(String sesiId) async {
    final db = await open();
    final r = await db.query('jadwal_cache', where: 'sesi_id = ?', whereArgs: [sesiId], limit: 1);
    return r.isEmpty ? null : r.first;
  }

  static Future<void> simpanJawaban(String sesiId, String soalId, String jawaban, {bool ragu = false}) async {
    final db = await open();
    await db.insert(
      'jawaban_lokal',
      {
        'sesi_id': sesiId,
        'soal_id': soalId,
        'jawaban': jawaban,
        'ragu': ragu ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
        'synced': 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<List<Map<String, Object?>>> jawabanBelumSync(String sesiId, {int limit = 200}) async {
    final db = await open();
    return db.query('jawaban_lokal', where: 'sesi_id = ? AND synced = 0', whereArgs: [sesiId], limit: limit);
  }

  static Future<void> tandaiSynced(String sesiId, List<String> soalIds) async {
    if (soalIds.isEmpty) return;
    final db = await open();
    final batch = db.batch();
    for (final id in soalIds) {
      batch.update('jawaban_lokal', {'synced': 1}, where: 'sesi_id = ? AND soal_id = ?', whereArgs: [sesiId, id]);
    }
    await batch.commit(noResult: true);
  }

  /// Daftar sesi ujian (dari mapel apa saja) yang masih punya jawaban belum terkirim ke
  /// server, dipakai untuk kasih tahu siswa apa saja yang masih pending — termasuk sesi
  /// ujian hari-hari sebelumnya yang belum sempat sync waktu itu (server sempat error, dll).
  static Future<List<Map<String, Object?>>> daftarPendingSync() async {
    final db = await open();
    return db.rawQuery('''
      SELECT j.sesi_id AS sesi_id, COUNT(*) AS jumlah,
             c.nama AS nama_jadwal, c.mapel AS mapel
      FROM jawaban_lokal j
      LEFT JOIN jadwal_cache c ON c.sesi_id = j.sesi_id
      WHERE j.synced = 0
      GROUP BY j.sesi_id
    ''');
  }

  static Future<int> jumlahBelumSync(String sesiId) async {
    final db = await open();
    final r = await db.rawQuery('SELECT COUNT(*) c FROM jawaban_lokal WHERE sesi_id = ? AND synced = 0', [sesiId]);
    return (r.first['c'] as int?) ?? 0;
  }

  static Future<List<String>> sesiBelumSync() async {
    final db = await open();
    final rows = await db.rawQuery('SELECT DISTINCT sesi_id FROM jawaban_lokal WHERE synced = 0');
    return rows.map((r) => r['sesi_id'] as String).toList();
  }

  static Future<Map<String, Map<String, Object?>>> semuaJawaban(String sesiId) async {
    final db = await open();
    final rows = await db.query('jawaban_lokal', where: 'sesi_id = ?', whereArgs: [sesiId]);
    return {for (final r in rows) r['soal_id'] as String: r};
  }
}
