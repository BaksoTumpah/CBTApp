import 'package:flutter/material.dart';
import '../theme.dart';
import '../services/supa.dart';

class GantiPasswordScreen extends StatefulWidget {
  const GantiPasswordScreen({super.key});
  @override
  State<GantiPasswordScreen> createState() => _GantiPasswordScreenState();
}

class _GantiPasswordScreenState extends State<GantiPasswordScreen> {
  final _baruCtrl = TextEditingController();
  final _ulangiCtrl = TextEditingController();
  bool _lihat = false;
  bool _menyimpan = false;
  String? _err;

  @override
  void dispose() {
    _baruCtrl.dispose();
    _ulangiCtrl.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    setState(() => _err = null);
    final baru = _baruCtrl.text;
    if (baru.length < 6) {
      setState(() => _err = 'Password minimal 6 karakter.');
      return;
    }
    if (baru != _ulangiCtrl.text) {
      setState(() => _err = 'Konfirmasi password tidak sama.');
      return;
    }
    setState(() => _menyimpan = true);
    try {
      await Supa.client.rpc('ganti_password_sendiri', params: {'p_password_baru': baru});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password berhasil diganti.')));
        Navigator.pop(context);
      }
    } catch (e) {
      setState(() => _err = 'Gagal mengganti password: $e');
    }
    if (mounted) setState(() => _menyimpan = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ganti Password')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _baruCtrl,
            obscureText: !_lihat,
            decoration: InputDecoration(
              labelText: 'Password Baru',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(icon: Icon(_lihat ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => _lihat = !_lihat)),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ulangiCtrl,
            obscureText: !_lihat,
            decoration: const InputDecoration(labelText: 'Ulangi Password Baru', border: OutlineInputBorder()),
          ),
          if (_err != null) ...[
            const SizedBox(height: 10),
            Text(_err!, style: const TextStyle(color: AppColors.bad)),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _menyimpan ? null : _simpan,
              child: _menyimpan ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Simpan Password Baru'),
            ),
          ),
        ],
      ),
    );
  }
}
