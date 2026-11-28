import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:aprendiendo_flutter/features/admin/presentation/pages/patient_management_page.dart';
import 'package:aprendiendo_flutter/features/medical_record/presentation/pages/medical_record_page.dart';
import 'package:aprendiendo_flutter/features/staff_access/application/staff_access_controller.dart';
import 'package:aprendiendo_flutter/features/staff_access/data/staff_auth_repository.dart';
import 'package:aprendiendo_flutter/features/staff_access/presentation/staff_login_page.dart';

class StaffAccessGate extends StatefulWidget {
  const StaffAccessGate({super.key, this.repository});
  final StaffAuthRepository? repository;
  @override
  State<StaffAccessGate> createState() => _StaffAccessGateState();
}

class _StaffAccessGateState extends State<StaffAccessGate> {
  late final _access = StaffAccessController(
    widget.repository ?? SupabaseStaffAuthRepository(Supabase.instance.client),
  );
  final _navigator = GlobalKey<NavigatorState>();
  @override
  void dispose() {
    _access.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _access,
    builder: (context, _) {
      final account = _access.account;
      final Widget screen = account == null
          ? StaffLoginPage(access: _access)
          : switch (account.role) {
              'admin' => const PatientManagementPage(),
              'medico' => const MedicalRecordPage(),
              'enfermeria' => const MedicalRecordPage(isNurse: true),
              _ => StaffLoginPage(access: _access),
            };
      return NavigatorPopHandler<Object?>(
        onPopWithResult: (_) => _navigator.currentState!.pop(),
        child: Navigator(
          key: _navigator,
          pages: [
            MaterialPage<void>(
              key: ValueKey(
                account == null
                    ? 'staff.entry'
                    : 'staff.${account.userId}.${account.role}',
              ),
              child: screen,
            ),
          ],
          onDidRemovePage: (_) {},
        ),
      );
    },
  );
}
