class Profil {
  final String id;
  final String nisnNip;
  final String nama;
  final String peran; // superadmin|admin|guru|siswa
  final String? kelas;
  final bool isHidden;
  Profil({required this.id, required this.nisnNip, required this.nama, required this.peran, this.kelas, this.isHidden = false});
  factory Profil.fromJson(Map<String, dynamic> j) => Profil(
        id: j['id'] as String,
        nisnNip: j['nisn_nip'] as String,
        nama: j['nama'] as String,
        peran: j['peran'] as String,
        kelas: (j['kelas'] ?? j['kelas_id']) as String?,
        isHidden: (j['is_hidden'] as bool?) ?? false,
      );
  bool get isSiswa => peran == 'siswa';
  bool get isSuperadmin => peran == 'superadmin';
}

class Soal {
  final String id;
  final int nomor;
  final String tipe; // pilihan_ganda|isian_singkat|esai
  final String teks;
  final String? gambarUrl;
  final List<Map<String, String>> opsi; // [{kode, teks}]
  final double bobot;
  Soal({required this.id, required this.nomor, required this.tipe, required this.teks, this.gambarUrl, this.opsi = const [], this.bobot = 0});
  factory Soal.fromJson(Map<String, dynamic> j) => Soal(
        id: j['id'] as String,
        nomor: j['nomor'] as int,
        tipe: j['tipe'] as String,
        teks: j['teks'] as String,
        gambarUrl: j['gambar_url'] as String?,
        opsi: ((j['opsi'] as List?) ?? []).map((e) => Map<String, String>.from(e as Map)).toList(),
        bobot: (j['bobot'] as num?)?.toDouble() ?? 0,
      );
}

class JadwalUjian {
  final String id;
  final String nama;
  final String mapel;
  final int durasiMenit;
  final DateTime mulai;
  final DateTime selesai;
  JadwalUjian({required this.id, required this.nama, required this.mapel, required this.durasiMenit, required this.mulai, required this.selesai});
  factory JadwalUjian.fromJson(Map<String, dynamic> j) => JadwalUjian(
        id: j['id'] as String,
        nama: j['nama'] as String,
        mapel: j['mapel'] as String,
        durasiMenit: j['durasi_menit'] as int,
        mulai: DateTime.parse(j['mulai'] as String),
        selesai: DateTime.parse(j['selesai'] as String),
      );
}
