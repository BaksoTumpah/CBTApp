import 'package:flutter/material.dart';
import '../../theme.dart';
import '../../models.dart';
import '../../services/supa.dart';
import '../../widgets/staff_scaffold.dart';

class PenggunaScreen extends StatefulWidget {
  final Profil profil;
  const PenggunaScreen({super.key, required this.profil});
  @override
  State<PenggunaScreen> createState() => _PenggunaScreenState();
}

class _PenggunaScreenState extends State<PenggunaScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String _q = '';

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() => _loading = true);
    try {
      final r = await Supa.client.rpc('daftar_pengguna', params: {'p_q': _q});
      setState(() {
        _rows = List<Map<String, dynamic>>.from(r);
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _tambahPengguna() async {
    final kelasRes = await Supa.client.from('kelas').select('id, nama').order('nama');
    final kelasList = List<Map<String, dynamic>>.from(kelasRes);
    final nisn = TextEditingController();
    final nama = TextEditingController();
    String peran = 'siswa';
    String? kelasId;
    final pass = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Tambah Pengguna'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: nisn, decoration: const InputDecoration(labelText: 'NISN / NIP')),
              const SizedBox(height: 8),
              TextField(controller: nama, decoration: const InputDecoration(labelText: 'Nama')),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: peran,
                decoration: const InputDecoration(labelText: 'Peran'),
                items: const [
                  DropdownMenuItem(value: 'siswa', child: Text('Siswa')),
                  DropdownMenuItem(value: 'guru', child: Text('Guru')),
                  DropdownMenuItem(value: 'admin', child: Text('Admin')),
                ],
                onChanged: (v) => setS(() => peran = v ?? 'siswa'),
              ),
              if (peran == 'siswa') ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<String?>(
                  value: kelasId,
                  decoration: const InputDecoration(labelText: 'Kelas (opsional)'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Belum ditentukan')),
                    for (final k in kelasList) DropdownMenuItem(value: k['id'] as String, child: Text('${k['nama']}')),
                  ],
                  onChanged: (v) => setS(() => kelasId = v),
                ),
              ],
              const SizedBox(height: 8),
              TextField(controller: pass, decoration: const InputDecoration(labelText: 'Password awal'), obscureText: true),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await Supa.client.rpc('tambah_pengguna', params: {
        'p_nisn_nip': nisn.text.trim(),
        'p_nama': nama.text.trim(),
        'p_peran': peran,
        'p_password': pass.text,
        'p_kelas_id': peran == 'siswa' ? kelasId : null,
      });
      _muat();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menambah pengguna: $e')));
    }
  }

  Future<void> _ubahPengguna(Map<String, dynamic> row) async {
    final kelasRes = await Supa.client.from('kelas').select('id, nama').order('nama');
    final kelasList = List<Map<String, dynamic>>.from(kelasRes);
    final nama = TextEditingController(text: '${row['nama']}');
    String peran = row['peran'] as String;
    String? kelasId = row['kelas_id'] as String?;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Ubah Pengguna'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: nama, decoration: const InputDecoration(labelText: 'Nama')),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: peran,
                decoration: const InputDecoration(labelText: 'Peran'),
                items: const [
                  DropdownMenuItem(value: 'siswa', child: Text('Siswa')),
                  DropdownMenuItem(value: 'guru', child: Text('Guru')),
                  DropdownMenuItem(value: 'admin', child: Text('Admin')),
                ],
                onChanged: (v) => setS(() => peran = v ?? peran),
              ),
              if (peran == 'siswa') ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<String?>(
                  value: kelasId,
                  decoration: const InputDecoration(labelText: 'Kelas (opsional)'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Belum ditentukan')),
                    for (final k in kelasList) DropdownMenuItem(value: k['id'] as String, child: Text('${k['nama']}')),
                  ],
                  onChanged: (v) => setS(() => kelasId = v),
                ),
              ],
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await Supa.client.rpc('ubah_pengguna', params: {
        'p_user_id': row['id'],
        'p_nama': nama.text.trim(),
        'p_peran': peran,
        'p_kelas_id': peran == 'siswa' ? kelasId : null,
      });
      _muat();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal mengubah: $e')));
    }
  }

  Future<void> _editPassword(Map<String, dynamic> row) async {
    final pass = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Ganti Password: ${row['nama']}'),
        content: TextField(controller: pass, decoration: const InputDecoration(labelText: 'Password baru'), obscureText: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok != true || pass.text.length < 6) return;
    try {
      await Supa.client.rpc('reset_password_pengguna', params: {'p_user_id': row['id'], 'p_password_baru': pass.text});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password diganti')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
  }

  Future<void> _buatPasswordBaru(Map<String, dynamic> row) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Buat password baru: ${row['nama']}'),
        content: const Text('Password baru akan dibuat acak lalu ditampilkan di sini satu kali. Password lama tidak bisa dilihat karena hanya tersimpan sebagai hash satu arah, bukan teks biasa.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Buat Password Baru')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final hasil = await Supa.client.rpc('reset_password_acak_pengguna', params: {'p_user_id': row['id']});
      final pass = hasil as String;
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Password baru: ${row['nama']}'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Catat sekarang, tidak akan ditampilkan lagi:'),
            const SizedBox(height: 8),
            SelectableText(pass, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, letterSpacing: 1)),
          ]),
          actions: [ElevatedButton(onPressed: () => Navigator.pop(ctx), child: const Text('Selesai'))],
        ),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
  }

  Future<void> _hapus(Map<String, dynamic> row) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus pengguna?'),
        content: Text('Hapus akun "${row['nama']}"? Tindakan ini tidak dapat dibatalkan.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), style: ElevatedButton.styleFrom(backgroundColor: AppColors.bad), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Supa.client.rpc('hapus_pengguna', params: {'p_user_id': row['id']});
      _muat();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final superadmin = widget.profil.isSuperadmin;
    return StaffScaffold(
      profil: widget.profil,
      title: 'Pengguna',
      actions: superadmin ? [IconButton(onPressed: _tambahPengguna, icon: const Icon(Icons.person_add_alt_outlined))] : const [],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(children: [
              Padding(
                padding: const EdgeInsets.all(14),
                child: TextField(
                  decoration: const InputDecoration(labelText: 'Cari nama / NISN / NIP', prefixIcon: Icon(Icons.search)),
                  onChanged: (v) { _q = v; _muat(); },
                ),
              ),
              Expanded(
                child: _rows.isEmpty
                    ? const Center(child: Text('Tidak ada pengguna.'))
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                        itemCount: _rows.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final r = _rows[i];
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(children: [
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text('${r['nama']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                    Text('${r['nisn_nip']} · ${r['peran']}${r['kelas'] != null ? ' · ${r['kelas']}' : ''}', style: Theme.of(context).textTheme.bodySmall),
                                  ]),
                                ),
                                if (superadmin) IconButton(onPressed: () => _ubahPengguna(r), icon: const Icon(Icons.edit_outlined), tooltip: 'Ubah'),
                                IconButton(onPressed: () => _editPassword(r), icon: const Icon(Icons.key_outlined), tooltip: 'Ganti password'),
                                if (superadmin) IconButton(onPressed: () => _buatPasswordBaru(r), icon: const Icon(Icons.visibility_outlined), tooltip: 'Buat & lihat password baru'),
                                if (superadmin) IconButton(onPressed: () => _hapus(r), icon: const Icon(Icons.delete_outline, color: AppColors.bad), tooltip: 'Hapus'),
                              ]),
                            ),
                          );
                        },
                      ),
              ),
            ]),
    );
  }
}
