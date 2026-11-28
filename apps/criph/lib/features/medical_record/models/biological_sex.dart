enum BiologicalSex {
  female('F', 'Femenino'),
  male('M', 'Masculino'),
  intersex('X', 'Intersexual'),
  unspecified('ND', 'No especificado');

  const BiologicalSex(this.code, this.label);
  final String code;
  final String label;

  /// Accepts stored codes and labels used by previous forms.
  static BiologicalSex? fromValue(String? value) {
    final normalized = value?.trim().toUpperCase();
    for (final option in values) {
      if (normalized == option.code ||
          normalized == option.label.toUpperCase()) {
        return option;
      }
    }
    return null;
  }

  static String? toDatabase(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final sex = fromValue(value);
    if (sex == null) {
      throw ArgumentError('Selecciona un sexo biológico de la lista.');
    }
    return sex.code;
  }

  static String display(String? value) =>
      fromValue(value)?.label ??
      (value == null || value.trim().isEmpty ? 'Sin dato' : value.trim());
}
