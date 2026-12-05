import 'package:flutter/material.dart';
import '../../models.dart';
import '../../services/supa.dart';
import '../../widgets/staff_scaffold.dart';

class MapelKelasScreen extends StatefulWidget {
  final Profil profil;
  const MapelKelasScreen({super.key, required this.profil});
  @override
  State<MapelKelasScreen> createState() => _MapelKelasScreenState();
}

class _MapelKelasScreenState extends State<MapelKelasScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String? _err;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() { _loading = true; _err = null; });
    try {
      final r = await Supa.client.from('mata_pelajaran').select().order('created_at', ascending: false);
      setState(() { _rows = List<Map<String, dynamic>>.from(r); _loading = false; });
    } catch (e) {
      setState(() { _err = 'Gagal memuat data.'; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return StaffScaffold(
      profil: widget.profil,
      title: 'Mata Pelajaran & Kelas',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _err != null
              ? Center(child: Text(_err!))
              : RefreshIndicator(
                  onRefresh: _muat,
                  child: _rows.isEmpty
                      ? ListView(children: const [Padding(padding: EdgeInsets.all(32), child: Center(child: Text('Belum ada data.')))])
                      : ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: _rows.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final r = _rows[i];
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [for (final c in ['nama', 'kode']) Text('${r[c] ?? "-"}')],
                                ),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}
