import 'package:flutter/material.dart';

/// Presenta las citas ya cargadas sin permitir modificarlas.
class PatientAppointmentsSection<T> extends StatelessWidget {
  const PatientAppointmentsSection({
    super.key,
    required this.appointments,
    required this.appointmentBuilder,
    this.title = 'Mis citas',
    this.emptyMessage = 'No tienes citas programadas.',
  });

  final List<T> appointments;
  final Widget Function(BuildContext context, T appointment) appointmentBuilder;
  final String title;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        if (appointments.isEmpty)
          Text(emptyMessage)
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: appointments.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) =>
                appointmentBuilder(context, appointments[index]),
          ),
      ],
    );
  }
}
