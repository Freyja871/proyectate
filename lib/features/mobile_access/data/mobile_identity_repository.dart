import 'package:aprendiendo_flutter/features/auth/domain/application_access_policy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:aprendiendo_flutter/features/auth/data/password_sign_in.dart';
import 'package:aprendiendo_flutter/features/mobile_access/domain/mobile_account.dart';

abstract interface class MobileIdentityRepository {
  bool get hasSession;
  Stream<void> get signedOut;
  Future<MobileAccount> account();
  Future<void> signIn(String email, String password);
  Future<void> signOut();
}

class SupabaseMobileIdentityRepository implements MobileIdentityRepository {
  SupabaseMobileIdentityRepository(this.client);
  final SupabaseClient client;

  @override
  bool get hasSession => client.auth.currentSession != null;

  @override
  Stream<void> get signedOut => client.auth.onAuthStateChange
      .where((event) => event.event == AuthChangeEvent.signedOut)
      .map((_) {});

  @override
  Future<void> signIn(String email, String password) async {
    await signInCriphWithPassword(email: email, password: password);
  }

  @override
  Future<void> signOut() => client.auth.signOut(scope: SignOutScope.local);

  @override
  Future<MobileAccount> account() async {
    final auth = client.auth;
    if (auth.currentSession?.isExpired == true) {
      // Supabase Flutter can still be renewing the restored token in the background.
      await auth.refreshSession().timeout(const Duration(seconds: 12));
    }
    final user = (await auth.getUser()).user;
    if (user == null) {
      throw const MobileAccessFailure('Inicia sesión con correo y contraseña.');
    }
    if (await client.rpc('portal_activacion_pendiente') == true) {
      throw const MobileAccessFailure(
        'Elige tu contraseña personal para activar tu cuenta.',
        activationRequired: true,
      );
    }
    final memberships = await client
        .from('membresias')
        .select('organizacion_id, rol, activa')
        .eq('usuario_id', user.id);
    if (memberships.isEmpty) {
      throw const MobileAccessFailure(
        'Tu cuenta no tiene una membresía activa. Contacta a administración.',
      );
    }
    late final AccountMembership selected;
    try {
      selected = ApplicationAccessPolicy.patient(
        memberships.map(AccountMembership.fromJson).toList(),
      );
    } on ApplicationAccessDenied catch (error) {
      throw MobileAccessFailure(error.message, wrongApplication: true);
    }
    return MobileAccount(
      id: user.id,
      email: user.email ?? '',
      organizationId: selected.organizationId,
      role: selected.role,
      patientOnly: true,
    );
  }
}
