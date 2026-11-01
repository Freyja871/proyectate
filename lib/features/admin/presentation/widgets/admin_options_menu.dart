import 'package:flutter/material.dart';

enum AdminDestination { patients, backups, appearance, signOut }

class AdminOptionsMenu extends StatelessWidget {
  final AdminDestination current;
  final ValueChanged<AdminDestination> onSelected;

  const AdminOptionsMenu({
    super.key,
    required this.current,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<AdminDestination>(
      tooltip: 'Opciones de administración',
      icon: const Icon(Icons.menu),
      onSelected: onSelected,
      itemBuilder: (context) => [
        PopupMenuItem(
          value: AdminDestination.patients,
          child: _MenuItem(
            icon: Icons.people_alt_outlined,
            label: 'Pacientes',
            selected: current == AdminDestination.patients,
          ),
        ),
        PopupMenuItem(
          value: AdminDestination.backups,
          child: _MenuItem(
            icon: Icons.backup_outlined,
            label: 'Respaldos y cambios',
            selected: current == AdminDestination.backups,
          ),
        ),
        const PopupMenuItem(
          value: AdminDestination.appearance,
          child: _MenuItem(
            icon: Icons.tune,
            label: 'Apariencia',
            selected: false,
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: AdminDestination.signOut,
          child: _MenuItem(
            icon: Icons.logout,
            label: 'Cerrar sesión',
            selected: false,
          ),
        ),
      ],
    );
  }
}

class _MenuItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;

  const _MenuItem({
    required this.icon,
    required this.label,
    required this.selected,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon),
      const SizedBox(width: 12),
      Expanded(child: Text(label)),
      if (selected) const Icon(Icons.check, size: 18),
    ],
  );
}
