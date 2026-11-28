import '../../../../core/widgets/full_width_scroll.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/admin_patient_repository.dart';

/// Administración vincula cuentas existentes; nunca solicita su contraseña.
class PatientPortalAccessPage extends StatefulWidget {
  final String organizationId;
  final String patientId;
  final String patientName;

  const PatientPortalAccessPage({
    super.key,
    required this.organizationId,
    required this.patientId,
    required this.patientName,
  });

  @override
  State<PatientPortalAccessPage> createState() =>
      _PatientPortalAccessPageState();
}

class _PatientPortalAccessPageState extends State<PatientPortalAccessPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _number = TextEditingController();
  final _repository = AdminPatientRepository(Supabase.instance.client);
  Map<String, dynamic>? _access;
  String? _error;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _email.dispose();
    _number.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _repository.loadPortalAccess(
        organizationId: widget.organizationId,
        patientId: widget.patientId,
      );
      if (mounted) setState(() => _access = result);
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _link() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await _repository.linkPortalAccess(
        organizationId: widget.organizationId,
        patientId: widget.patientId,
        email: _email.text,
        membershipNumber: _number.text,
      );
      if (!mounted) return;
      _number.clear();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cuenta vinculada al expediente.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_message(error))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _unlink() async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Quitar acceso al expediente'),
        content: const Text(
          'La cuenta dejará de consultar este expediente. Los datos médicos se conservarán.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Quitar acceso'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await _repository.unlinkPortalAccess(
        organizationId: widget.organizationId,
        patientId: widget.patientId,
      );
      if (!mounted) return;
      _email.clear();
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_message(error))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reactivate() async {
    final email = _access?['correo'] as String?;
    if (_busy || email == null) return;
    setState(() => _busy = true);
    try {
      await _repository.linkPortalAccess(
        organizationId: widget.organizationId,
        patientId: widget.patientId,
        email: email,
      );
      if (mounted) await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_message(error))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _message(Object error) {
    if (error is PostgrestException) {
      if (error.code == 'PGRST202' || error.code == '42883') {
        return 'El acceso para pacientes todavía no está habilitado en el servidor.';
      }
      if (error.code == '42501') {
        return 'Se requiere una membresía activa de administración.';
      }
      if (error.code == '22P02' || error.code == '22003') {
        return 'El número de acceso no tiene un formato válido.';
      }
      if (error.code == '23505') {
        return 'La cuenta, el expediente o el número de acceso ya están vinculados. Revisa la vinculación existente.';
      }
      if (error.code == 'P0001') return error.message;
    }
    return 'No se pudo completar la operación. Revisa la conexión e intenta de nuevo.';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Acceso del paciente')),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : FullWidthListView(
            maxWidth: 650,
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                widget.patientName,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              const Text(
                'Vincula la cuenta del paciente para que pueda consultar su expediente y sus citas.',
              ),
              const SizedBox(height: 20),
              if (_error != null) ...[
                Text(_error!),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reintentar'),
                ),
              ] else if (_access != null) ...[
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.verified_user_outlined),
                    title: Text(
                      _access!['correo']?.toString() ?? 'Cuenta vinculada',
                    ),
                    subtitle: Text(
                      _access!['activa'] == true
                          ? 'Acceso de paciente activo'
                          : 'Membresía inactiva: requiere reactivación',
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (_access!['activa'] != true)
                  FilledButton.icon(
                    onPressed: _busy ? null : _reactivate,
                    icon: const Icon(Icons.verified_user_outlined),
                    label: const Text('Reactivar acceso'),
                  ),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _unlink,
                  icon: const Icon(Icons.link_off),
                  label: const Text('Quitar acceso al expediente'),
                ),
              ] else
                Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _email,
                        enabled: !_busy,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'Correo de la cuenta del paciente',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                        validator: (value) =>
                            RegExp(
                              r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                            ).hasMatch(value?.trim() ?? '')
                            ? null
                            : 'Escribe un correo válido.',
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _number,
                        enabled: !_busy,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Número de acceso',
                          helperText:
                              'Obligatorio solo si esta cuenta aún no tiene acceso de paciente.',
                          helperMaxLines: 2,
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _busy ? null : _link,
                        icon: const Icon(Icons.link),
                        label: Text(
                          _busy ? 'Vinculando...' : 'Vincular cuenta',
                        ),
                      ),
                    ],
                  ),
                ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(top: 20),
                  child: LinearProgressIndicator(),
                ),
            ],
          ),
  );
}
