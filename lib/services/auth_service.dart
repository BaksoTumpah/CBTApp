import 'package:supabase_flutter/supabase_flutter.dart';
import '../config.dart';
import '../models.dart';
import 'supa.dart';

class AuthResult {
  final bool ok;
  final String? pesan;
  final Profil? profil;
  AuthResult.sukses(this.profil) : ok = true, pesan = null;
  AuthResult.gagal(this.pesan) : ok = false, profil = null;
}

/// Login memakai NISN/NIP + password. Supabase Auth mensyaratkan email, jadi dipetakan
/// ke email sintetis "{nisn_nip}@cbtsmansa.local" (dibuat saat akun dibuat lewat setup_supabase.sql
/// atau menu Pengguna oleh superadmin). Peran & profil dibaca dari tabel `profil` (dibatasi RLS).
class AuthService {
  static Future<AuthResult> login(String nisnNip, String password) async {
    try {
      final email = '${nisnNip.trim()}@${Cfg.authEmailDomain}';
      final res = await Supa.client.auth.signInWithPassword(email: email, password: password);
      final uid = res.user?.id;
      if (uid == null) return AuthResult.gagal('NISN/NIP atau password salah.');
      final row = await Supa.client.from('profil').select().eq('id', uid).maybeSingle();
      if (row == null) {
        await Supa.client.auth.signOut();
        return AuthResult.gagal('Profil pengguna tidak ditemukan.');
      }
      return AuthResult.sukses(Profil.fromJson(row));
    } on AuthException catch (e) {
      return AuthResult.gagal(e.message.contains('Invalid') ? 'NISN/NIP atau password salah.' : e.message);
    } catch (_) {
      return AuthResult.gagal('Tidak dapat terhubung ke server.');
    }
  }

  static Future<void> logout() => Supa.client.auth.signOut();
}
