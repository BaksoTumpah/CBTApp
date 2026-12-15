import 'package:supabase_flutter/supabase_flutter.dart';
import '../config.dart';
import '../models.dart';
import 'supa.dart';
import 'keamanan_service.dart';
import 'retry.dart';
import 'sesi_tampilan.dart';

class AuthResult {
  final bool ok;
  final String? pesan;
  final Profil? profil;
  AuthResult.sukses(this.profil) : ok = true, pesan = null;
  AuthResult.gagal(this.pesan) : ok = false, profil = null;
}

class AuthService {
  static Future<AuthResult> login(String nisnNip, String password) async {
    try {
      final email = '${nisnNip.trim()}@${Cfg.authEmailDomain}';
      final res = await Supa.client.auth.signInWithPassword(email: email, password: password);
      final uid = res.user?.id;
      if (uid == null) return AuthResult.gagal('NISN/NIP atau password salah.');
      final row = await retryBackoff(() => Supa.client.from('profil').select().eq('id', uid).maybeSingle());
      if (row == null) {
        await Supa.client.auth.signOut();
        return AuthResult.gagal('Profil pengguna tidak ditemukan.');
      }
      return AuthResult.sukses(Profil.fromJson(row));
    } on AuthException catch (e) {
      return AuthResult.gagal(e.message.contains('Invalid') ? 'NISN/NIP atau password salah.' : e.message);
    } on PostgrestException catch (e) {
      return AuthResult.gagal('Gagal mengambil data profil: ${e.message}');
    } catch (e) {
      return AuthResult.gagal('Tidak dapat terhubung ke server. ($e)');
    }
  }

  static Future<void> logout() async {
    await KeamananService.nonaktifkanModeUjian();
    await Supa.client.auth.signOut();
    SesiTampilan.namaSiswaAktif.value = null;
  }
}
