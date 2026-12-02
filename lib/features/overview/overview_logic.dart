import '../../core/utils/date_utils.dart';
import '../../models/appointment.dart';
import '../../models/payment.dart';
import '../../models/visit.dart';
import '../appointments/appointment_logic.dart';

/// Pure overview aggregations (no Firestore access) — unit-tested in
/// test/w7_integration_test.dart. The [OverviewScreen] only loads the raw
/// lists and hands them here.

/// Today's headline numbers for the overview stat cards.
class TodayStats {
  const TodayStats({
    required this.appointmentsCount,
    required this.completedVisits,
    required this.todayRevenue,
    required this.waitingCount,
  });

  /// All of today's appointments (any status except cancelled / no-show
  /// are counted; cancelled and no-show are excluded so the card reflects
  /// the real clinic day).
  final int appointmentsCount;

  /// Visits completed today.
  final int completedVisits;

  /// Sum of today's payments.
  final num todayRevenue;

  /// Today's appointments with status 'arrived' or 'in_consult'.
  final int waitingCount;
}

/// Computes [TodayStats] from today's raw lists.
TodayStats todayStats({
  required List<Appointment> appointments,
  required List<Visit> visits,
  required List<Payment> payments,
}) {
  final active = appointments
      .where((a) => a.status != 'cancelled' && a.status != 'no_show')
      .length;
  return TodayStats(
    appointmentsCount: active,
    completedVisits: visits.length,
    todayRevenue: payments.fold<num>(0, (sum, p) => sum + p.amount),
    waitingCount:
        appointments.where((a) => isWaitingStatus(a.status)).length,
  );
}

/// Minutes a waiting patient has waited: now − [Appointment.arrivedAt].
///
/// Returns null when the arrival time was never recorded (empty
/// [arrivedAt], unparsable, or in the future) — the UI then shows '—'
/// instead of inventing a wait time.
int? waitMinutes(Appointment appointment, [DateTime? now]) {
  if (appointment.arrivedAt.isEmpty) return null;
  final arrived = DateTime.tryParse(appointment.arrivedAt);
  if (arrived == null) return null;
  final minutes = (now ?? DateTime.now()).difference(arrived).inMinutes;
  if (minutes < 0) return null;
  return minutes;
}

/// Today's waiting list: appointments with status 'arrived' or
/// 'in_consult', earliest arrival first (appointments without a recorded
/// arrival time go last, ordered by scheduled time).
List<Appointment> waitingAppointments(List<Appointment> appointments) {
  final waiting =
      appointments.where((a) => isWaitingStatus(a.status)).toList();
  waiting.sort((a, b) {
    final aTime = DateTime.tryParse(a.arrivedAt);
    final bTime = DateTime.tryParse(b.arrivedAt);
    if (aTime != null && bTime != null) return aTime.compareTo(bTime);
    if (aTime != null) return -1;
    if (bTime != null) return 1;
    return a.time.compareTo(b.time);
  });
  return waiting;
}

/// One day of the 7-day revenue chart.
class DayRevenue {
  const DayRevenue({required this.date, required this.amount});

  /// Date as `YYYY-MM-DD`.
  final String date;

  final num amount;
}

/// Revenue per day for the last 7 days including today, oldest first.
/// Days with no payments still appear with amount 0 so the bar chart
/// always has 7 bars.
List<DayRevenue> revenueLast7Days(
  List<Payment> payments, {
  DateTime? now,
}) {
  final ref = now ?? DateTime.now();
  final today = DateTime(ref.year, ref.month, ref.day);
  final days = List<DateTime>.generate(
    7,
    (i) => today.subtract(Duration(days: 6 - i)),
  );
  final byDate = <String, num>{};
  for (final p in payments) {
    byDate[p.date] = (byDate[p.date] ?? 0) + p.amount;
  }
  return days
      .map((d) => DayRevenue(date: formatDate(d), amount: byDate[formatDate(d)] ?? 0))
      .toList();
}
