import 'package:supabase_flutter/supabase_flutter.dart';
import '../../auth/data/password_sign_in.dart';
import '../../auth/domain/application_access_policy.dart';

enum DesktopAudience { patient, staff }

class DesktopSession {
  const DesktopSession({
    required this.userId,
    required this.email,
    this.membership,
    this.activationRequired = false,
  });
  final String userId, email;
  final AccountMembership? membership;
  final bool activationRequired;
}

/// Uses the same credentials, policies and activation service as both APKs.
class DesktopAccessRepository {
  DesktopAccessRepository(this.client);
  final SupabaseClient client;
  Stream<void> get signedOut => client.auth.onAuthStateChange
      .where((event) => event.event == AuthChangeEvent.signedOut)
      .map((_) {});

  Future<void> signIn(
    String email,
    String password, {
    bool windowsPrompt = false,
  }) async {
    await signInCriphWithPassword(
      email: email,
      password: password,
      useWindowsPrompt: windowsPrompt,
    );
  }

  Future<DesktopSession> resolve(DesktopAudience audience) async {
    if (client.auth.currentSession?.isExpired == true)
      await client.auth.refreshSession();
    final user = (await client.auth.getUser()).user;
    if (user == null)
      throw const ApplicationAccessDenied('Inicia sesión de nuevo.');
    if (await client.rpc('portal_activacion_pendiente') == true) {
      if (audience != DesktopAudience.patient) {
        throw const ApplicationAccessDenied(
          'Esta cuenta es de paciente. Selecciona «Paciente» para activar tu acceso.',
        );
      }
      return DesktopSession(
        userId: user.id,
        email: user.email ?? '',
        activationRequired: true,
      );
    }
    final rows = await client
        .from('membresias')
        .select('organizacion_id, rol, activa')
        .eq('usuario_id', user.id);
    final memberships = rows.map(AccountMembership.fromJson).toList();
    late final AccountMembership membership;
    try {
      membership = audience == DesktopAudience.patient
          ? ApplicationAccessPolicy.patient(memberships)
          : ApplicationAccessPolicy.staff(memberships);
    } on ApplicationAccessDenied catch (error) {
      throw ApplicationAccessDenied(
        error.message
            .replaceAll(
              'Esta es CRIPH Pacientes. Para tu cuenta de personal utiliza CRIPH Profesional.',
              'Esta cuenta es de personal. Selecciona «Personal» e ingresa con contraseña.',
            )
            .replaceAll(
              'CRIPH Profesional requiere',
              'El acceso de Personal requiere',
            )
            .replaceAll('utiliza CRIPH Pacientes.', 'selecciona «Paciente».'),
      );
    }
    // A sign-out or a second authentication must not publish a stale account.
    if (client.auth.currentUser?.id != user.id)
      throw const ApplicationAccessDenied('La sesión cambió. Vuelve a entrar.');
    return DesktopSession(
      userId: user.id,
      email: user.email ?? '',
      membership: membership,
    );
  }

  Future<void> signOut() => client.auth.signOut(scope: SignOutScope.local);
}
