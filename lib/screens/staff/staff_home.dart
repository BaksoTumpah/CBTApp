import 'package:flutter/material.dart';
import '../../theme.dart';
import '../../models.dart';
import '../../services/supa.dart';
import '../../widgets/staff_scaffold.dart';

class StaffHome extends StatefulWidget {
  final Profil profil;
  const StaffHome({super.key, required this.profil});
  @override
  State<StaffHome> createState() => _StaffHomeState();
}

class _StaffHomeState extends State<StaffHome> {
  Map<String, dynamic>? _d;
  String? _err;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    try {
      final r = await Supa.client.rpc('dasbor_staff');
      setState(() => _d = Map<String, dynamic>.from(r));
    } catch (e) {
      setState(() => _err = 'Tidak dapat memuat dasbor.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = widget.profil.peran == 'admin' || widget.profil.isSuperadmin;
    return StaffScaffold(
      profil: widget.profil,
      title: admin ? 'Dasbor Admin' : 'Dasbor',
      body: _err != null
          ? Center(child: Text(_err!))
          : _d == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _muat,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(admin ? 'SMA Negeri 1 Negara' : 'Ringkasan bank soal dan jadwal ujian Anda', style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 14),
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 1.7,
                        children: ((_d!['kartu'] as List?) ?? [])
                            .map((k) => _StatCard(label: k['label'], value: '${k['nilai']}'))
                            .toList()
                            .cast<Widget>(),
                      ),
                    ],
                  ),
                ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  const _StatCard({required this.label, required this.value});
  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.ink)),
        ]),
      ),
    );
  }
}
