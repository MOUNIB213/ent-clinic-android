import 'package:flutter/material.dart';

import '../../core/utils/error_ui.dart';
import '../../models/appointment.dart';
import '../../repositories/appointments_repository.dart';
import 'appointment_form_screen.dart';
import 'appointment_logic.dart';

/// Bottom sheet with an appointment's details and actions.
///
/// Shows the status-flow buttons for the current status (advance, cancel,
/// no-show), plus edit and delete. Used both by the day view and by the
/// patient file screen. Status changes go through
/// [AppointmentsRepository.setStatus] — the same method the visits feature
/// calls when a consultation finishes.
Future<void> showAppointmentActions(
  BuildContext context, {
  required Appointment appointment,
  required AppointmentsRepository appointmentsRepository,
  required String patientName,
  String? serviceName,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    patientName,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                _StatusChip(status: appointment.status),
              ],
            ),
            const SizedBox(height: 8),
            Text('${appointment.date}  •  ${appointment.time}'),
            if (appointment.reason.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('السبب: ${appointment.reason}'),
              ),
            if (serviceName != null && serviceName.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('الخدمة: $serviceName'),
              ),
            const SizedBox(height: 16),
            ...availableStatusActions(appointment.status).map(
              (action) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: FilledButton(
                  style: action.isDestructive
                      ? FilledButton.styleFrom(
                          backgroundColor: Colors.red.shade700,
                        )
                      : null,
                  onPressed: () async {
                    try {
                      await appointmentsRepository.setStatus(
                        appointment.id,
                        action.targetStatus,
                      );
                      if (context.mounted) {
                        Navigator.of(sheetContext).pop();
                        showSuccessSnackBar(
                          context,
                          'تم تحديث حالة الموعد إلى «${appointmentStatusLabel(action.targetStatus)}»',
                        );
                      }
                    } catch (e) {
                      if (context.mounted) showErrorSnackBar(context, e);
                    }
                  },
                  child: Text(action.label),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => AppointmentFormScreen(
                            existing: appointment,
                            appointmentsRepository: appointmentsRepository,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.edit),
                    label: const Text('تعديل'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                    ),
                    onPressed: () async {
                      final confirmed = await showConfirmDialog(
                        context,
                        title: 'حذف الموعد',
                        message:
                            'سيتم حذف موعد $patientName بتاريخ ${appointment.date} الساعة ${appointment.time} نهائياً.',
                        confirmLabel: 'حذف',
                        destructive: true,
                      );
                      if (!confirmed || !context.mounted) return;
                      try {
                        await appointmentsRepository.delete(appointment.id);
                        if (context.mounted) {
                          Navigator.of(sheetContext).pop();
                          showSuccessSnackBar(context, 'تم حذف الموعد');
                        }
                      } catch (e) {
                        if (context.mounted) showErrorSnackBar(context, e);
                      }
                    },
                    icon: const Icon(Icons.delete),
                    label: const Text('حذف'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

/// Coloured status chip used across the appointments UI.
class AppointmentStatusChip extends StatelessWidget {
  const AppointmentStatusChip({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) => _StatusChip(status: status);
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'booked' => Colors.blue,
      'arrived' => Colors.orange,
      'in_consult' => Colors.purple,
      'done' => Colors.green,
      'cancelled' => Colors.red,
      'no_show' => Colors.grey,
      _ => Colors.grey,
    };
    return Chip(
      label: Text(
        appointmentStatusLabel(status),
        style: const TextStyle(color: Colors.white, fontSize: 12),
      ),
      backgroundColor: color,
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
    );
  }
}
