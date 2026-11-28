import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/widgets/full_width_scroll.dart';
import '../../data/staff_registration_repository.dart';

class StaffRegistrationPage extends StatefulWidget {
  const StaffRegistrationPage({
    super.key,
    required this.organizationId,
    required this.role,
  });
  final String organizationId;
  final StaffRegistrationRole role;
  @override
  State<StaffRegistrationPage> createState() => _StaffRegistrationPageState();
}

class _StaffRegistrationPageState extends State<StaffRegistrationPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(),
      _email = TextEditingController(),
      _employee = TextEditingController(),
      _license = TextEditingController(),
      _specialty = TextEditingController(),
      _password = TextEditingController(),
      _confirmation = TextEditingController();
  final _request = StaffRegistrationRepository.requestId();
  bool _busy = false,
      _done = false,
      _showPassword = false,
      _credentialsLocked = false;
  String? _error;
  @override
  void dispose() {
    for (final c in [
      _name,
      _email,
      _employee,
      _license,
      _specialty,
      _password,
      _confirmation,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _credentialsLocked = true;
      _error = null;
    });
    try {
      await StaffRegistrationRepository(Supabase.instance.client).create(
        requestId: _request,
        organizationId: widget.organizationId,
        role: widget.role,
        fullName: _name.text,
        email: _email.text,
        employeeNumber: _employee.text,
        password: _password.text,
        license: _license.text,
        specialty: _specialty.text,
      );
      if (mounted)
        setState(() {
          _done = true;
          _password.clear();
          _confirmation.clear();
        });
    } on StaffRegistrationFailure catch (error) {
      if (mounted)
        setState(() {
          _error = error.message;
          if (error.allowCredentialsEdit) _credentialsLocked = false;
        });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    TextEditingController controller,
    String label,
    IconData icon,
    int max, {
    bool isRequired = false,
    bool email = false,
    bool credentials = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: controller,
      enabled: !_busy && (!credentials || !_credentialsLocked),
      maxLength: max,
      keyboardType: email ? TextInputType.emailAddress : TextInputType.text,
      autocorrect: !email,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (isRequired && text.isEmpty) return 'Completa este dato.';
        if (email && !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(text))
          return 'Escribe un correo válido.';
        return null;
      },
    ),
  );
  Widget _passwordField(
    TextEditingController controller,
    String label, {
    bool confirmation = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: controller,
      enabled: !_busy && !_credentialsLocked,
      obscureText: !_showPassword,
      autocorrect: false,
      enableSuggestions: false,
      maxLength: 128,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          tooltip: _showPassword ? 'Ocultar contraseña' : 'Mostrar contraseña',
          onPressed: () => setState(() => _showPassword = !_showPassword),
          icon: Icon(_showPassword ? Icons.visibility_off : Icons.visibility),
        ),
      ),
      validator: (value) => confirmation
          ? (value != _password.text ? 'Las contraseñas no coinciden.' : null)
          : ((value?.length ?? 0) < 12 ? 'Usa al menos 12 caracteres.' : null),
    ),
  );
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: Text('Agregar ${widget.role.label.toLowerCase()}')),
      body: FullWidthScroll(
        maxWidth: 620,
        child: _done
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.check_circle_outline,
                    size: 72,
                    color: Colors.green,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Cuenta de personal creada',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '${_name.text}\n${_email.text.trim().toLowerCase()}\nPerfil: ${widget.role.label}\nNúmero de empleado: ${_employee.text}',
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Ya puede entrar en CRIPH desde Personal con su correo y la contraseña inicial que asignaste. No necesita una tarjeta NFC ni acceso al panel de Supabase.',
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Volver a administración'),
                  ),
                ],
              )
            : Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      widget.role == StaffRegistrationRole.doctor
                          ? Icons.medical_services_outlined
                          : Icons.health_and_safety_outlined,
                      size: 64,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Nuevo perfil de ${widget.role.label.toLowerCase()}',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Asigna los datos de acceso y entrega la contraseña al trabajador. Se crea una cuenta del sistema dentro de tu organización.',
                    ),
                    const SizedBox(height: 24),
                    _field(
                      _name,
                      'Nombre completo',
                      Icons.person_outline,
                      160,
                      isRequired: true,
                    ),
                    _field(
                      _email,
                      'Correo',
                      Icons.email_outlined,
                      254,
                      isRequired: true,
                      email: true,
                      credentials: true,
                    ),
                    _field(
                      _employee,
                      'Número de empleado',
                      Icons.badge_outlined,
                      30,
                      isRequired: true,
                    ),
                    _field(
                      _license,
                      'Cédula profesional (opcional)',
                      Icons.verified_outlined,
                      30,
                    ),
                    _field(
                      _specialty,
                      'Especialidad o área (opcional)',
                      Icons.work_outline,
                      120,
                    ),
                    _passwordField(_password, 'Contraseña inicial'),
                    _passwordField(
                      _confirmation,
                      'Confirmar contraseña',
                      confirmation: true,
                    ),
                    if (_credentialsLocked)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 16),
                        child: Text(
                          'Se conservan el correo y la contraseña del primer intento para completar la misma cuenta al reintentar.',
                        ),
                      ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            _error!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      ),
                    FilledButton.icon(
                      onPressed: _busy ? null : _save,
                      icon: const Icon(Icons.person_add_alt_1),
                      label: Text(
                        _busy ? 'Creando cuenta…' : 'Crear cuenta de personal',
                      ),
                    ),
                    if (_busy)
                      const Padding(
                        padding: EdgeInsets.only(top: 16),
                        child: LinearProgressIndicator(),
                      ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
      ),
    ),
  );
}
