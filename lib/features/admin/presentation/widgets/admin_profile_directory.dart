import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/widgets/full_width_scroll.dart';
import '../../data/admin_directory_repository.dart';
import 'admin_profile_card.dart';

class AdminProfileDirectory extends StatefulWidget {
  const AdminProfileDirectory({
    super.key,
    required this.organization,
    required this.onEditPatient,
    required this.onPatientAccess,
    required this.onReplaceNfc,
  });
  final Future<String> organization;
  final void Function(AdminDirectoryProfile) onEditPatient,
      onPatientAccess,
      onReplaceNfc;
  @override
  State<AdminProfileDirectory> createState() => AdminProfileDirectoryState();
}

class AdminProfileDirectoryState extends State<AdminProfileDirectory> {
  static const _pageSize = 50;
  final _search = TextEditingController();
  late final _repository = AdminDirectoryRepository(Supabase.instance.client);
  late Future<AdminDirectoryPage> _page;
  String _role = '', _status = 'all';
  int _offset = 0;
  Timer? _debounce;
  @override
  void initState() {
    super.initState();
    _page = _load();
  }

  Future<AdminDirectoryPage> _load() {
    final query = _search.text,
        role = _role,
        active = _status == 'all' ? null : _status == 'active',
        offset = _offset;
    return widget.organization.then(
      (org) => _repository.load(
        organization: org,
        query: query,
        role: role.isEmpty ? null : role,
        active: active,
        offset: offset,
        limit: _pageSize,
      ),
    );
  }

  void refresh({bool resetPage = false}) {
    if (!mounted) return;
    _debounce?.cancel();
    setState(() {
      if (resetPage) _offset = 0;
      _page = _load();
    });
  }

  void showRole(String role) {
    _role = role;
    _status = 'all';
    _search.clear();
    refresh(resetPage: true);
  }

  void _searchNow() {
    refresh(resetPage: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FullWidthListView(
    maxWidth: 1050,
    padding: const EdgeInsets.all(20),
    children: [
      Card(
        color: Theme.of(context).colorScheme.primaryContainer,
        child: const ListTile(
          leading: Icon(Icons.admin_panel_settings_outlined),
          title: Text('Pacientes y personal'),
          subtitle: Text(
            'Consulta los perfiles de tu organización. Las opciones de expediente, acceso de pacientes y NFC aparecen solo en pacientes.',
          ),
        ),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _search,
        maxLength: 200,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _searchNow(),
        onChanged: (_) {
          setState(() {});
          _debounce?.cancel();
          _debounce = Timer(const Duration(milliseconds: 350), _searchNow);
        },
        decoration: InputDecoration(
          labelText: 'Buscar usuarios',
          hintText: 'Nombre, correo, CURP, número de empleado o especialidad',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _search.text.isEmpty
              ? IconButton(
                  tooltip: 'Buscar',
                  onPressed: _searchNow,
                  icon: const Icon(Icons.arrow_forward),
                )
              : IconButton(
                  tooltip: 'Limpiar búsqueda',
                  onPressed: () {
                    _search.clear();
                    _searchNow();
                  },
                  icon: const Icon(Icons.clear),
                ),
        ),
      ),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 270,
            child: DropdownButtonFormField<String>(
              key: ValueKey('role.$_role'),
              initialValue: _role,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Perfil'),
              items: [
                const DropdownMenuItem(
                  value: '',
                  child: Text('Todos los perfiles'),
                ),
                for (final role in adminRoleLabels.entries)
                  DropdownMenuItem(value: role.key, child: Text(role.value)),
              ],
              onChanged: (value) {
                if (value != null) {
                  _role = value;
                  refresh(resetPage: true);
                }
              },
            ),
          ),
          SizedBox(
            width: 230,
            child: DropdownButtonFormField<String>(
              key: ValueKey('status.$_status'),
              initialValue: _status,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Estado'),
              items: const [
                DropdownMenuItem(
                  value: 'all',
                  child: Text('Todos los estados'),
                ),
                DropdownMenuItem(value: 'active', child: Text('Activos')),
                DropdownMenuItem(value: 'inactive', child: Text('Inactivos')),
              ],
              onChanged: (value) {
                if (value != null) {
                  _status = value;
                  refresh(resetPage: true);
                }
              },
            ),
          ),
          IconButton(
            tooltip: 'Actualizar listado',
            onPressed: () => refresh(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      const SizedBox(height: 16),
      FutureBuilder<AdminDirectoryPage>(
        future: _page,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done)
            return const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            );
          if (snapshot.hasError)
            return Card(
              child: ListTile(
                leading: const Icon(Icons.error_outline),
                title: const Text('No se pudo cargar el directorio'),
                subtitle: Text(
                  snapshot.error is AdminDirectoryFailure
                      ? (snapshot.error as AdminDirectoryFailure).message
                      : 'Revisa la conexión y vuelve a intentar.',
                ),
                trailing: IconButton(
                  tooltip: 'Reintentar',
                  onPressed: () => refresh(),
                  icon: const Icon(Icons.refresh),
                ),
              ),
            );
          final page = snapshot.requireData;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  page.total == 0
                      ? '0 perfiles'
                      : 'Mostrando ${page.items.isEmpty ? 0 : _offset + 1}–${_offset + page.items.length} de ${page.total} perfiles',
                ),
              ),
              if (page.items.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No hay perfiles que coincidan. Cambia los filtros o la búsqueda.',
                    ),
                  ),
                ),
              for (final profile in page.items)
                AdminProfileCard(
                  key: ValueKey(profile.id),
                  profile: profile,
                  onEditPatient: () => widget.onEditPatient(profile),
                  onPatientAccess: () => widget.onPatientAccess(profile),
                  onReplaceNfc: () => widget.onReplaceNfc(profile),
                ),
              if (page.total > _pageSize || _offset > 0)
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 16,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _offset == 0
                          ? null
                          : () {
                              _offset = (_offset - _pageSize)
                                  .clamp(0, page.total)
                                  .toInt();
                              refresh();
                            },
                      icon: const Icon(Icons.chevron_left),
                      label: const Text('Anterior'),
                    ),
                    Text('Página ${_offset ~/ _pageSize + 1}'),
                    OutlinedButton.icon(
                      onPressed: _offset + page.items.length >= page.total
                          ? null
                          : () {
                              _offset += _pageSize;
                              refresh();
                            },
                      icon: const Icon(Icons.chevron_right),
                      label: const Text('Siguiente'),
                    ),
                  ],
                ),
            ],
          );
        },
      ),
      const SizedBox(height: 88),
    ],
  );
}
