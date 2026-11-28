class MobileAccount {
  const MobileAccount({
    required this.id,
    required this.email,
    required this.organizationId,
    required this.role,
    required this.patientOnly,
  });

  final String id, email, organizationId, role;
  final bool patientOnly;
}

class MobileAccessFailure implements Exception {
  const MobileAccessFailure(
    this.message, {
    this.wrongApplication = false,
    this.activationRequired = false,
  });
  final bool wrongApplication;
  final bool activationRequired;
  final String message;
}
