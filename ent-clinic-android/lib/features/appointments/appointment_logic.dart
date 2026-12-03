import '../../models/appointment.dart';

/// Appointment status flow and labels (Arabic UI).
///
/// Flow: booked → arrived → in_consult → done.
/// From any non-final status the appointment can also be cancelled or
/// marked as no-show. Final statuses: done, cancelled, no_show.

/// All known statuses, in flow order.
const List<String> appointmentStatuses = [
  'booked',
  'arrived',
  'in_consult',
  'done',
  'cancelled',
  'no_show',
];

/// Arabic label for a status value.
String appointmentStatusLabel(String status) {
  switch (status) {
    case 'booked':
      return 'محجوز';
    case 'arrived':
      return 'حضر';
    case 'in_consult':
      return 'عند الطبيب';
    case 'done':
      return 'مكتمل';
    case 'cancelled':
      return 'ملغي';
    case 'no_show':
      return 'لم يحضر';
    default:
      return status;
  }
}

/// True for statuses after which nothing else can happen.
bool isFinalStatus(String status) =>
    status == 'done' || status == 'cancelled' || status == 'no_show';

/// True for statuses that count as "waiting" (patient is in the clinic).
bool isWaitingStatus(String status) =>
    status == 'arrived' || status == 'in_consult';

/// The next status in the main flow, or null when the appointment is in a
/// final status or otherwise cannot advance.
String? nextStatus(String status) {
  switch (status) {
    case 'booked':
      return 'arrived';
    case 'arrived':
      return 'in_consult';
    case 'in_consult':
      return 'done';
    default:
      return null;
  }
}

/// Label of the button that advances the appointment to the next status.
String nextStatusActionLabel(String status) {
  switch (status) {
    case 'booked':
      return 'تأكيد الحضور';
    case 'arrived':
      return 'بدء الكشف';
    case 'in_consult':
      return 'إنهاء الكشف';
    default:
      return '';
  }
}

/// One status-change action offered to the user for an appointment.
class AppointmentStatusAction {
  const AppointmentStatusAction({
    required this.targetStatus,
    required this.label,
    this.isDestructive = false,
  });

  /// Status the appointment moves to when this action is chosen.
  final String targetStatus;

  /// Arabic button label.
  final String label;

  /// True for cancel / no-show (shown in red).
  final bool isDestructive;
}

/// All status actions available from [status], in display order: the
/// advance action first, then cancel / no-show for non-final statuses.
List<AppointmentStatusAction> availableStatusActions(String status) {
  if (isFinalStatus(status)) return const [];
  final actions = <AppointmentStatusAction>[];
  final next = nextStatus(status);
  if (next != null) {
    actions.add(
      AppointmentStatusAction(
        targetStatus: next,
        label: nextStatusActionLabel(status),
      ),
    );
  }
  actions.addAll(const [
    AppointmentStatusAction(targetStatus: 'cancelled', label: 'إلغاء', isDestructive: true),
    AppointmentStatusAction(targetStatus: 'no_show', label: 'لم يحضر', isDestructive: true),
  ]);
  return actions;
}

/// Filters a day's appointments by status; 'all' (or null) keeps all.
List<Appointment> filterAppointmentsByStatus(
  List<Appointment> appointments,
  String? statusFilter,
) {
  if (statusFilter == null || statusFilter == 'all') {
    return List.of(appointments);
  }
  return appointments.where((a) => a.status == statusFilter).toList();
}

/// Keeps only appointments whose date is [date] (`YYYY-MM-DD`).
List<Appointment> appointmentsForDate(
  List<Appointment> appointments,
  String date,
) {
  return appointments.where((a) => a.date == date).toList();
}

/// How many of [appointments] are currently waiting (arrived/in_consult).
int countWaiting(List<Appointment> appointments) =>
    appointments.where((a) => isWaitingStatus(a.status)).length;
