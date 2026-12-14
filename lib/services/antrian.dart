import 'supa.dart';

/// Antrean adaptif: makin banyak yang sedang antre (login / mulai ujian) dalam
/// jendela waktu tertentu, makin lama jeda acak untuk orang berikutnya. Dipakai
/// supaya 1500-an siswa tidak menghajar Supabase di waktu yang sama persis.
class Antrian {
  static Future<int> jumlah(String jenis, int jendelaDetik) async {
    try {
      final r = await Supa.client.rpc('catat_antrian', params: {
        'p_jenis': jenis,
        'p_jendela_detik': jendelaDetik,
      });
      return (r as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// [rujukan] = jumlah antre yang sudah dianggap "penuh" (jeda mentok maksimal).
  static int jeda(int jumlah, int minMs, int maksMs, int rujukan) {
    final skala = (jumlah / rujukan).clamp(0.0, 1.0);
    return minMs + ((maksMs - minMs) * skala).round();
  }
}
