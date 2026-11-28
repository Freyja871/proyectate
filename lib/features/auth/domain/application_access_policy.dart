class AccountMembership {
  const AccountMembership({
    required this.organizationId,
    required this.role,
    required this.active,
  });
  final String organizationId, role;
  final bool active;

  factory AccountMembership.fromJson(Map<String, dynamic> row) =>
      AccountMembership(
        organizationId: row['organizacion_id'] as String,
        role: row['rol'] as String? ?? '',
        active: row['activa'] == true,
      );
}

class ApplicationAccessDenied implements Exception {
  const ApplicationAccessDenied(this.message);
  final String message;
}

/// Selects an existing membership. Never assigns or changes database roles.
abstract final class ApplicationAccessPolicy {
  static const staffRoles = ['admin', 'medico', 'enfermeria'];

  static AccountMembership patient(List<AccountMembership> memberships) {
    final active = memberships.where((m) => m.active).toList();
    if (active.isEmpty) {
      throw const ApplicationAccessDenied(
        'Tu cuenta no tiene una membresía activa. Contacta a administración.',
      );
    }
    if (active.any((m) => m.role != 'paciente')) {
      throw const ApplicationAccessDenied(
        'Esta es CRIPH Pacientes. Para tu cuenta de personal utiliza CRIPH Profesional.',
      );
    }
    return active.first;
  }

  static AccountMembership staff(List<AccountMembership> memberships) {
    final candidates = memberships
        .where((m) => m.active && staffRoles.contains(m.role))
        .toList();
    if (candidates.isEmpty) {
      throw const ApplicationAccessDenied(
        'CRIPH Profesional requiere una cuenta activa de administración, medicina o enfermería. Si eres paciente, utiliza CRIPH Pacientes.',
      );
    }
    // Existing portal_es_paciente_en() also considers inactive patient memberships.
    // Respect that restrictive policy rather than opening a portal that RLS blocks.
    final eligible = candidates
        .where(
          (candidate) => !memberships.any(
            (m) =>
                m.organizationId == candidate.organizationId &&
                m.role == 'paciente',
          ),
        )
        .toList();
    if (eligible.isEmpty) {
      throw const ApplicationAccessDenied(
        'Esta cuenta combina una membresía de paciente y de personal en la misma organización. Contacta a administración para separar sus accesos.',
      );
    }
    for (final role in staffRoles) {
      for (final membership in eligible) {
        if (membership.role == role) return membership;
      }
    }
    throw const ApplicationAccessDenied(
      'No se encontró una membresía de personal habilitada.',
    );
  }
}
