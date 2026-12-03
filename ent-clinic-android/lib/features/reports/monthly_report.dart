import '../../models/appointment.dart';
import '../../models/patient.dart';
import '../../models/payment.dart';
import '../../models/visit.dart';

/// One diagnosis with how many visits in the month carried it.
class DiagnosisCount {
  const DiagnosisCount(this.diagnosis, this.count);

  final String diagnosis;
  final int count;
}

/// One day with how many appointments + visits it had.
class DayCount {
  const DayCount(this.date, this.count);

  final String date;
  final int count;
}

/// Aggregated monthly report. Pure data — computed by
/// [computeMonthlyReport] from plain model lists, so it is unit-testable
/// without Firebase.
class MonthlyReportData {
  const MonthlyReportData({
    required this.month,
    required this.revenue,
    required this.newPatients,
    required this.visitsCount,
    required this.appointmentsCount,
    required this.topDiagnoses,
    required this.busiestDays,
  });

  /// Month key as `YYYY-MM`.
  final String month;

  /// Sum of payment amounts dated in the month.
  final num revenue;

  /// Patients whose `createdAt` falls in the month. Patients created before
  /// the `createdAt` field existed have an empty value and are not counted.
  final int newPatients;

  final int visitsCount;
  final int appointmentsCount;

  /// Up to 8 most frequent non-empty diagnoses, most frequent first.
  final List<DiagnosisCount> topDiagnoses;

  /// Up to 5 days with the most appointments + visits, busiest first.
  final List<DayCount> busiestDays;
}

/// Arabic month names for the report title (index 1 = January).
const List<String> arabicMonthNames = [
  '',
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

/// Human label for a `YYYY-MM` month key, e.g. `ديسمبر 2026`.
String monthLabel(String monthKey) {
  final parts = monthKey.split('-');
  if (parts.length != 2) return monthKey;
  final month = int.tryParse(parts[1]) ?? 0;
  if (month < 1 || month > 12) return monthKey;
  return '${arabicMonthNames[month]} ${parts[0]}';
}

/// First and last `YYYY-MM-DD` dates of a `YYYY-MM` month key.
({String first, String last}) monthBounds(String monthKey) {
  final parts = monthKey.split('-');
  final year = int.tryParse(parts[0]) ?? DateTime.now().year;
  final month = parts.length > 1 ? int.tryParse(parts[1]) ?? 1 : 1;
  final first = DateTime(year, month, 1);
  final last = DateTime(year, month + 1, 0);
  String ymd(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  return (first: ymd(first), last: ymd(last));
}

/// Previous `YYYY-MM` month key.
String previousMonth(String monthKey) {
  final parts = monthKey.split('-');
  final year = int.tryParse(parts[0]) ?? DateTime.now().year;
  final month = parts.length > 1 ? int.tryParse(parts[1]) ?? 1 : 1;
  final d = DateTime(year, month - 1, 1);
  return '${d.year}-${d.month.toString().padLeft(2, '0')}';
}

/// Next `YYYY-MM` month key.
String nextMonth(String monthKey) {
  final parts = monthKey.split('-');
  final year = int.tryParse(parts[0]) ?? DateTime.now().year;
  final month = parts.length > 1 ? int.tryParse(parts[1]) ?? 1 : 1;
  final d = DateTime(year, month + 1, 1);
  return '${d.year}-${d.month.toString().padLeft(2, '0')}';
}

/// Computes the monthly report from already-fetched lists.
///
/// Only records dated in [month] (`YYYY-MM` prefix match on the
/// `YYYY-MM-DD` date / ISO `createdAt` strings) contribute.
MonthlyReportData computeMonthlyReport({
  required String month,
  required List<Payment> payments,
  required List<Patient> patients,
  required List<Visit> visits,
  required List<Appointment> appointments,
}) {
  num revenue = 0;
  for (final payment in payments) {
    if (payment.date.startsWith(month)) revenue += payment.amount;
  }

  var newPatients = 0;
  for (final patient in patients) {
    if (patient.createdAt.startsWith(month)) newPatients++;
  }

  final monthVisits = visits.where((v) => v.date.startsWith(month)).toList();
  final monthAppointments =
      appointments.where((a) => a.date.startsWith(month)).toList();

  final diagnosisCounts = <String, int>{};
  for (final visit in monthVisits) {
    final diagnosis = visit.diagnosis.trim();
    if (diagnosis.isEmpty) continue;
    diagnosisCounts[diagnosis] = (diagnosisCounts[diagnosis] ?? 0) + 1;
  }
  final topDiagnoses = diagnosisCounts.entries
      .map((e) => DiagnosisCount(e.key, e.value))
      .toList()
    ..sort((a, b) {
      final byCount = b.count.compareTo(a.count);
      return byCount != 0 ? byCount : a.diagnosis.compareTo(b.diagnosis);
    });

  final dayCounts = <String, int>{};
  for (final visit in monthVisits) {
    dayCounts[visit.date] = (dayCounts[visit.date] ?? 0) + 1;
  }
  for (final appointment in monthAppointments) {
    dayCounts[appointment.date] = (dayCounts[appointment.date] ?? 0) + 1;
  }
  final busiestDays = dayCounts.entries
      .map((e) => DayCount(e.key, e.value))
      .toList()
    ..sort((a, b) {
      final byCount = b.count.compareTo(a.count);
      return byCount != 0 ? byCount : a.date.compareTo(b.date);
    });

  return MonthlyReportData(
    month: month,
    revenue: revenue,
    newPatients: newPatients,
    visitsCount: monthVisits.length,
    appointmentsCount: monthAppointments.length,
    topDiagnoses: topDiagnoses.take(8).toList(),
    busiestDays: busiestDays.take(5).toList(),
  );
}
