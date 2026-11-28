import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:aprendiendo_flutter/features/auth/data/password_sign_in.dart';
import 'package:aprendiendo_flutter/features/auth/domain/application_access_policy.dart';
import 'package:aprendiendo_flutter/features/staff_access/domain/staff_account.dart';

abstract interface class StaffAuthRepository {
  Stream<void> get signedOut;
  Future<StaffAccount> signIn(String email, String password);
  Future<void> signOut();
}

class SupabaseStaffAuthRepository implements StaffAuthRepository {
  SupabaseStaffAuthRepository(this.client);
  final SupabaseClient client;
  @override
  Stream<void> get signedOut => client.auth.onAuthStateChange
      .where((event) => event.event == AuthChangeEvent.signedOut)
      .map((_) {});

  @override
  Future<StaffAccount> signIn(String email, String password) async {
    final response = await signInCriphWithPassword(
      email: email,
      password: password,
    );
    final user = response.user;
    if (user == null) {
      throw const ApplicationAccessDenied(
        'No se pudo confirmar la cuenta. Inicia sesión de nuevo.',
      );
    }
    final rows = await client
        .from('membresias')
        .select('organizacion_id, rol, activa')
        .eq('usuario_id', user.id);
    final membership = ApplicationAccessPolicy.staff(
      rows.map(AccountMembership.fromJson).toList(),
    );
    return StaffAccount(
      userId: user.id,
      email: user.email ?? email,
      organizationId: membership.organizationId,
      role: membership.role,
    );
  }

  @override
  Future<void> signOut() => client.auth.signOut(scope: SignOutScope.local);
}
