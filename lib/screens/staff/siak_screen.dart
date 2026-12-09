import 'dart:convert';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:excel_plus/excel_plus.dart' hide Border, TextSpan;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../config.dart';
import '../../theme.dart';
import '../../models.dart';
import '../../services/supa.dart';
import '../../widgets/staff_scaffold.dart';

class SiakScreen extends StatefulWidget {
  final Profil profil;
  const SiakScreen({super.key, required this.profil});
  @override
  State<SiakScreen> createState() => _SiakScreenState();
}

class _SiakScreenState extends State<SiakScreen> {
  bool _loading = true;
  Map<String, dynamic>? _pengaturan;
  List<Map<String, dynamic>> _riwayat = [];

  final _urlCtrl = TextEditingController();
  final _headerNamaCtrl = TextEditingController();
  final _authNilaiCtrl = TextEditingController();
  final _authUserCtrl = TextEditingController();
  final _authPassCtrl = TextEditingController();
  final _rootPathCtrl = TextEditingController();
  String _authTipe = 'none';

  final Map<String, TextEditingController> _mapCtrl = {
    'nisn_nip': TextEditingController(),
    'nama': TextEditingController(),
    'peran': TextEditingController(),
    'kelas': TextEditingController(),
    'password': TextEditingController(),
  };

  bool _ujiBerjalan = false;
  String? _ujiHasil;
  bool _syncBerjalan = false;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _headerNamaCtrl.dispose();
    _authNilaiCtrl.dispose();
    _authUserCtrl.dispose();
    _authPassCtrl.dispose();
    _rootPathCtrl.dispose();
    for (final c in _mapCtrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _muat() async {
    setState(() => _loading = true);
    try {
      final p = await Supa.client.rpc('siak_baca_pengaturan');
      final riwayat = await Supa.client.from('sinkron_log').select().order('created_at', ascending: false).limit(20);
      Map<String, dynamic>? cfg;
      if (p is List && p.isNotEmpty) {
        cfg = Map<String, dynamic>.from(p.first);
      } else if (p is Map) {
        cfg = Map<String, dynamic>.from(p);
      }
      setState(() {
        _pengaturan = cfg;
        _riwayat = List<Map<String, dynamic>>.from(riwayat);
        _loading = false;
        if (cfg != null) {
          _urlCtrl.text = cfg['pull_url'] ?? '';
          _authTipe = cfg['pull_auth_tipe'] ?? 'none';
          _headerNamaCtrl.text = cfg['pull_auth_header_nama'] ?? '';
          _authNilaiCtrl.text = cfg['pull_auth_nilai'] ?? '';
          _authUserCtrl.text = cfg['pull_auth_user'] ?? '';
          _authPassCtrl.text = cfg['pull_auth_pass'] ?? '';
          _rootPathCtrl.text = cfg['pull_root_path'] ?? '';
          final mapping = Map<String, dynamic>.from(cfg['pemetaan_kolom'] ?? {});
          for (final k in _mapCtrl.keys) {
            _mapCtrl[k]!.text = mapping[k]?.toString() ?? k;
          }
        }
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Map<String, String> get _mapping => {for (final e in _mapCtrl.entries) e.key: e.value.text.trim()};

  Map<String, String> _headerUji() {
    switch (_authTipe) {
      case 'api_key':
        return {_headerNamaCtrl.text.trim(): _authNilaiCtrl.text.trim()};
      case 'bearer':
        return {'Authorization': 'Bearer ${_authNilaiCtrl.text.trim()}'};
      case 'basic':
        final token = base64Encode(utf8.encode('${_authUserCtrl.text}:${_authPassCtrl.text}'));
        return {'Authorization': 'Basic $token'};
      default:
        return {};
    }
  }

  List<dynamic> _ambilRoot(dynamic decoded) {
    if (_rootPathCtrl.text.trim().isEmpty) {
      return decoded is List ? decoded : [decoded];
    }
    dynamic cur = decoded;
    for (final bagian in _rootPathCtrl.text.trim().split('.')) {
      if (cur is Map && cur.containsKey(bagian)) {
        cur = cur[bagian];
      } else {
        return [];
      }
    }
    return cur is List ? cur : [cur];
  }

  List<Map<String, dynamic>> _petakan(List<dynamic> baris) {
    final mapping = _mapping;
    return baris.map((e) {
      final item = Map<String, dynamic>.from(e as Map);
      final hasil = <String, dynamic>{};
      mapping.forEach((kolomCbt, kunciSumber) {
        if (kunciSumber.isNotEmpty) hasil[kolomCbt] = item[kunciSumber];
      });
      return hasil;
    }).toList();
  }

  Future<void> _ujiKoneksi() async {
    setState(() { _ujiBerjalan = true; _ujiHasil = null; });
    try {
      final resp = await http.get(Uri.parse(_urlCtrl.text.trim()), headers: _headerUji()).timeout(const Duration(seconds: 15));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final decoded = jsonDecode(resp.body);
        final baris = _ambilRoot(decoded);
        setState(() => _ujiHasil = 'Berhasil. Ditemukan ${baris.length} baris data.');
      } else {
        setState(() => _ujiHasil = 'Server membalas kode ${resp.statusCode}.');
      }
    } catch (e) {
      setState(() => _ujiHasil = 'Gagal terhubung: $e');
    }
    setState(() => _ujiBerjalan = false);
  }

  Future<void> _simpanPengaturan() async {
    await Supa.client.rpc('siak_simpan_pengaturan', params: {
      'p_metode_aktif': 'pull',
      'p_pull_url': _urlCtrl.text.trim(),
      'p_pull_auth_tipe': _authTipe,
      'p_pull_auth_header_nama': _headerNamaCtrl.text.trim(),
      'p_pull_auth_nilai': _authNilaiCtrl.text.trim(),
      'p_pull_auth_user': _authUserCtrl.text.trim(),
      'p_pull_auth_pass': _authPassCtrl.text.trim(),
      'p_pull_root_path': _rootPathCtrl.text.trim(),
      'p_pemetaan_kolom': _mapping,
    });
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pengaturan tersimpan')));
  }

  Future<void> _sinkronkanSekarang({bool forceReset = false}) async {
    setState(() => _syncBerjalan = true);
    try {
      final resp = await http.get(Uri.parse(_urlCtrl.text.trim()), headers: _headerUji()).timeout(const Duration(seconds: 30));
      final decoded = jsonDecode(resp.body);
      final payload = _petakan(_ambilRoot(decoded));
      final hasil = await Supa.client.rpc('siak_sinkronkan', params: {'p_payload': payload, 'p_force_reset_password': forceReset});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Masuk: ${hasil['masuk']}, gagal: ${hasil['gagal']}')));
      }
      _muat();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Sinkronisasi gagal: $e')));
    }
    setState(() => _syncBerjalan = false);
  }

  Future<void> _resetWebhookSecret() async {
    final secret = await Supa.client.rpc('siak_reset_webhook_secret');
    _muat();
    if (mounted) {
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Webhook Secret Baru'),
          content: SelectableText(secret as String),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Tutup'))],
        ),
      );
    }
  }

  String? _cariNilaiKolom(Map<String, dynamic> item, List<String> kataKunciUrut) {
    for (final kunci in kataKunciUrut) {
      if (item.containsKey(kunci)) return item[kunci] as String?;
    }
    for (final kunci in kataKunciUrut) {
      for (final k in item.keys) {
        if (k.contains(kunci)) return item[k] as String?;
      }
    }
    return null;
  }

  List<List<String>> _bacaBarisDariCsv(List<int> bytes) {
    final teks = utf8.decode(bytes);
    final baris = teks.split(RegExp(r'\r?\n')).where((l) => l.trim().isNotEmpty).toList();
    return baris.map((b) => b.split(',').map((e) => e.trim()).toList()).toList();
  }

  List<List<String>> _bacaBarisDariXlsx(List<int> bytes) {
    final buku = Excel.decodeBytes(bytes);
    final sheet = buku.tables[buku.tables.keys.first];
    if (sheet == null) return [];
    final hasil = <List<String>>[];
    for (final baris in sheet.rows) {
      final kolom = baris.map((sel) => (sel?.value?.toString() ?? '').trim()).toList();
      if (kolom.every((k) => k.isEmpty)) continue;
      hasil.add(kolom);
    }
    return hasil;
  }

  Future<void> _importCsv() async {
    final hasil = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['csv', 'xlsx', 'xls'], withData: true);
    if (hasil == null || hasil.files.single.bytes == null) return;
    final namaFile = hasil.files.single.name.toLowerCase();
    final bytes = hasil.files.single.bytes!;
    List<List<String>> baris;
    try {
      baris = namaFile.endsWith('.xlsx') || namaFile.endsWith('.xls') ? _bacaBarisDariXlsx(bytes) : _bacaBarisDariCsv(bytes);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal membaca file: $e')));
      return;
    }
    if (baris.length < 2) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('File kosong atau formatnya tidak dikenali')));
      return;
    }
    final header = baris.first.map((e) => e.toLowerCase().trim()).toList();
    final payload = <Map<String, dynamic>>[];
    for (final kolom in baris.skip(1)) {
      final item = <String, dynamic>{};
      for (var i = 0; i < header.length && i < kolom.length; i++) {
        item[header[i]] = kolom[i];
      }
      payload.add({
        'nisn_nip': _cariNilaiKolom(item, const ['nisn_nip', 'nisn', 'nip']),
        'nama': _cariNilaiKolom(item, const ['nama lengkap', 'nama siswa', 'nama siswi', 'nama anggota', 'nama']),
        'peran': item.keys.any((k) => k.contains('nip')) ? 'guru' : 'siswa',
        'kelas': _cariNilaiKolom(item, const ['kelas']),
      });
    }
    setState(() => _syncBerjalan = true);
    try {
      final r = await Supa.client.rpc('siak_sinkronkan', params: {'p_payload': payload, 'p_force_reset_password': false});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Masuk: ${r['masuk']}, gagal: ${r['gagal']}')));
      _muat();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Impor gagal: $e')));
    }
    setState(() => _syncBerjalan = false);
  }

  @override
  Widget build(BuildContext context) {
    return StaffScaffold(
      profil: widget.profil,
      title: 'Sinkronisasi SIAK',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : DefaultTabController(
              length: 3,
              child: Column(
                children: [
                  const TabBar(
                    labelColor: AppColors.accent,
                    unselectedLabelColor: AppColors.sub,
                    indicatorColor: AppColors.accent,
                    tabs: [
                      Tab(text: 'Pull REST API'),
                      Tab(text: 'Push Webhook'),
                      Tab(text: 'Impor Excel/CSV'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [_tabPull(), _tabPush(), _tabImpor()],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _tabPull() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Dipakai sebelum hari ujian agar tidak membebani server SIAK saat ujian berlangsung.', style: TextStyle(color: AppColors.sub, fontSize: 13)),
        const SizedBox(height: 14),
        TextField(controller: _urlCtrl, decoration: const InputDecoration(labelText: 'URL Endpoint API SIAK')),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _authTipe,
          decoration: const InputDecoration(labelText: 'Metode Autentikasi'),
          items: const [
            DropdownMenuItem(value: 'none', child: Text('Tanpa Auth')),
            DropdownMenuItem(value: 'api_key', child: Text('API Key Custom Header')),
            DropdownMenuItem(value: 'bearer', child: Text('Bearer Token')),
            DropdownMenuItem(value: 'basic', child: Text('Basic Auth')),
          ],
          onChanged: (v) => setState(() => _authTipe = v ?? 'none'),
        ),
        const SizedBox(height: 12),
        if (_authTipe == 'api_key') ...[
          TextField(controller: _headerNamaCtrl, decoration: const InputDecoration(labelText: 'Nama Header')),
          const SizedBox(height: 12),
          TextField(controller: _authNilaiCtrl, decoration: const InputDecoration(labelText: 'Nilai Header')),
        ],
        if (_authTipe == 'bearer') TextField(controller: _authNilaiCtrl, decoration: const InputDecoration(labelText: 'Bearer Token')),
        if (_authTipe == 'basic') ...[
          TextField(controller: _authUserCtrl, decoration: const InputDecoration(labelText: 'Username')),
          const SizedBox(height: 12),
          TextField(controller: _authPassCtrl, decoration: const InputDecoration(labelText: 'Password'), obscureText: true),
        ],
        const SizedBox(height: 12),
        TextField(controller: _rootPathCtrl, decoration: const InputDecoration(labelText: 'Path Root Data (kosongkan jika respons berupa array langsung)')),
        const SizedBox(height: 18),
        Text('Pencocokan Kolom', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(color: AppColors.bg, border: Border.all(color: AppColors.line), borderRadius: BorderRadius.circular(8)),
          child: const Text(
            'Setiap sistem SIAK punya nama kolom JSON yang berbeda-beda. Isi kotak di bawah dengan nama kolom PERSIS seperti yang dipakai di respons API SIAK Anda, supaya datanya kebaca dengan benar.\n\n'
            'Contoh: kalau respons API SIAK Anda berbentuk {"no_induk": "123", "nama_siswa": "Budi", "jenis_akun": "siswa", "rombel": "XII IPA 1"}, maka isi:\n'
            '- Key JSON untuk "nisn_nip" -> no_induk\n'
            '- Key JSON untuk "nama" -> nama_siswa\n'
            '- Key JSON untuk "peran" -> jenis_akun\n'
            '- Key JSON untuk "kelas" -> rombel\n\n'
            'Kolom "password" boleh dikosongkan kalau SIAK tidak mengirim password; aplikasi otomatis memakai NISN/NIP sebagai password awal.',
            style: TextStyle(color: AppColors.sub, fontSize: 12.5),
          ),
        ),
        for (final k in _mapCtrl.keys)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TextField(controller: _mapCtrl[k], decoration: InputDecoration(labelText: 'Key JSON untuk "$k"')),
          ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: _ujiBerjalan ? null : _ujiKoneksi, child: _ujiBerjalan ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Uji Koneksi'))),
          const SizedBox(width: 10),
          Expanded(child: ElevatedButton(onPressed: _syncBerjalan ? null : () => _sinkronkanSekarang(), child: const Text('Sinkronkan Sekarang'))),
        ]),
        if (_ujiHasil != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_ujiHasil!)),
        const SizedBox(height: 10),
        OutlinedButton(onPressed: _simpanPengaturan, child: const Text('Simpan Pengaturan')),
        const SizedBox(height: 10),
        TextButton(
          onPressed: () => _konfirmasiResetDefault(),
          child: const Text('Reset Password ke Default (NISN/NIP)', style: TextStyle(color: AppColors.bad)),
        ),
        const SizedBox(height: 20),
        _riwayatList(),
      ],
    );
  }

  Widget _tabPush() {
    final url = '${Cfg.supabaseUrl}/rest/v1/rpc/siak_webhook_masuk';
    final secret = _pengaturan?['webhook_secret'] as String?;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: AppColors.bg,
          elevation: 0,
          shape: RoundedRectangleBorder(side: const BorderSide(color: AppColors.line), borderRadius: BorderRadius.circular(10)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Cara Pakai', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 10),
              _langkah(1, 'Tekan "Generate / Reset Secret" di bawah untuk membuat kode rahasia.'),
              _langkah(2, 'Buka sistem SIAK sekolah Anda, cari menu integrasi/webhook.'),
              _langkah(3, 'Masukkan Webhook URL dan Header di bawah ke pengaturan webhook SIAK tersebut.'),
              _langkah(4, 'Atur SIAK agar mengirim data memakai format "Contoh Payload JSON" di bawah, dengan "p_secret" diisi Secret Key yang sudah dibuat.'),
              _langkah(5, 'Setiap kali ada perubahan data siswa/guru di SIAK, sistem SIAK mengirim data ke URL ini secara otomatis.'),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        Text('Webhook URL', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 6),
        _baris('URL tujuan', url),
        Text('Header Wajib', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 6),
        _baris('apikey', '<anon key proyek Supabase Anda>'),
        _baris('content-type', 'application/json'),
        Text('Webhook Secret Key', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 6),
        if (secret != null) _baris('Secret aktif', secret) else const Text('Belum dibuat.', style: TextStyle(color: AppColors.sub)),
        const SizedBox(height: 4),
        OutlinedButton.icon(onPressed: _resetWebhookSecret, icon: const Icon(Icons.autorenew, size: 18), label: const Text('Generate / Reset Secret')),
        const SizedBox(height: 18),
        Text('Contoh Payload JSON', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: AppColors.bg, border: Border.all(color: AppColors.line), borderRadius: BorderRadius.circular(8)),
          child: SelectableText(
            const JsonEncoder.withIndent('  ').convert({
              'p_secret': secret ?? '(secret)',
              'p_payload': [
                {'nisn_nip': '0051234567', 'nama': 'Contoh Siswa', 'peran': 'siswa', 'kelas': 'XII IPA 1'},
              ],
            }),
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
          ),
        ),
        const SizedBox(height: 20),
        _riwayatList(),
      ],
    );
  }

  Widget _tabImpor() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Unggah file hasil ekspor SIAK (.csv atau .xlsx). Kolom yang dikenali: nisn, nip, nama, kelas.', style: TextStyle(color: AppColors.sub, fontSize: 13)),
        const SizedBox(height: 14),
        ElevatedButton.icon(
          onPressed: _syncBerjalan ? null : _importCsv,
          icon: const Icon(Icons.upload_file_outlined),
          label: Text(_syncBerjalan ? 'Memproses...' : 'Pilih File CSV'),
        ),
        const SizedBox(height: 20),
        _riwayatList(),
      ],
    );
  }

  void _konfirmasiResetDefault() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Reset password ke default?'),
        content: const Text('Seluruh akun hasil sinkronisasi SIAK akan dikembalikan passwordnya ke NISN/NIP masing-masing. Password yang sudah diubah sendiri oleh pengguna akan ikut direset.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), style: ElevatedButton.styleFrom(backgroundColor: AppColors.bad), child: const Text('Reset Sekarang')),
        ],
      ),
    );
    if (ok == true) _sinkronkanSekarang(forceReset: true);
  }

  void _salin(String nilai) {
    Clipboard.setData(ClipboardData(text: nilai));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Disalin')));
  }

  Widget _baris(String label, String nilai) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(color: AppColors.bg, border: Border.all(color: AppColors.line), borderRadius: BorderRadius.circular(8)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(color: AppColors.sub, fontSize: 12)),
            const SizedBox(height: 2),
            SelectableText(nilai, style: const TextStyle(fontFamily: 'monospace', fontSize: 13)),
          ]),
        ),
        IconButton(onPressed: () => _salin(nilai), icon: const Icon(Icons.copy_outlined, size: 18), tooltip: 'Salin'),
      ]),
    );
  }

  Widget _langkah(int nomor, String teks) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CircleAvatar(radius: 11, backgroundColor: AppColors.accent, child: Text('$nomor', style: const TextStyle(fontSize: 11, color: Colors.white))),
        const SizedBox(width: 10),
        Expanded(child: Text(teks, style: const TextStyle(fontSize: 13))),
      ]),
    );
  }

  Widget _riwayatList() {
    if (_riwayat.isEmpty) return const Text('Belum ada riwayat sinkronisasi.', style: TextStyle(color: AppColors.sub));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Riwayat Sinkronisasi', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final r in _riwayat)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: Icon(r['berhasil'] == true ? Icons.check_circle_outline : Icons.error_outline, color: r['berhasil'] == true ? AppColors.good : AppColors.bad),
              title: Text('${r['ringkasan'] ?? '-'}'),
              subtitle: Text('${r['jenis']} · ${r['created_at']}'),
            ),
          ),
      ],
    );
  }
}
