import 'package:csv/csv.dart';

import '../../core/utils/date_utils.dart';
import '../../models/payment.dart';

/// Periods for the payments list filter.
enum PaymentPeriod { today, week, month, custom }

/// Arabic labels for the period selector.
const Map<PaymentPeriod, String> paymentPeriodLabels = {
  PaymentPeriod.today: 'اليوم',
  PaymentPeriod.week: 'هذا الأسبوع',
  PaymentPeriod.month: 'هذا الشهر',
  PaymentPeriod.custom: 'فترة مخصصة',
};

/// Arabic label for a payment method value ('cash' | 'card' | 'transfer').
String paymentMethodLabel(String method) {
  switch (method) {
    case 'card':
      return 'بطاقة';
    case 'transfer':
      return 'تحويل';
    case 'cash':
    default:
      return 'نقداً';
  }
}

/// Inclusive [from, to] date range (`YYYY-MM-DD`) for a [period].
///
/// * today: today only.
/// * week: Monday → Sunday of the current week.
/// * month: first → last day of the current month.
/// * custom: [customFrom] → [customTo] (defaults to today when omitted).
({String from, String to}) paymentPeriodRange(
  PaymentPeriod period, {
  DateTime? now,
  DateTime? customFrom,
  DateTime? customTo,
}) {
  final ref = now ?? DateTime.now();
  final today = DateTime(ref.year, ref.month, ref.day);
  switch (period) {
    case PaymentPeriod.today:
      return (from: formatDate(today), to: formatDate(today));
    case PaymentPeriod.week:
      final monday = today.subtract(Duration(days: today.weekday - 1));
      final sunday = monday.add(const Duration(days: 6));
      return (from: formatDate(monday), to: formatDate(sunday));
    case PaymentPeriod.month:
      final first = DateTime(today.year, today.month, 1);
      final last = DateTime(today.year, today.month + 1, 0);
      return (from: formatDate(first), to: formatDate(last));
    case PaymentPeriod.custom:
      final from = customFrom ?? today;
      final to = customTo ?? today;
      return (from: formatDate(from), to: formatDate(to));
  }
}

/// Payments whose [Payment.date] falls inside the inclusive range.
List<Payment> filterPaymentsByPeriod(
  List<Payment> payments,
  String from,
  String to,
) {
  return payments
      .where((p) => p.date.compareTo(from) >= 0 && p.date.compareTo(to) <= 0)
      .toList();
}

/// Sum of [Payment.amount] for the given payments.
num totalPayments(List<Payment> payments) =>
    payments.fold<num>(0, (sum, p) => sum + p.amount);

/// Builds the CSV text for exporting [payments].
///
/// Columns (Arabic headers): التاريخ، المريض، الخدمة، طريقة الدفع، المبلغ،
/// ملاحظة. [patientNames] / [serviceNames] map ids to display names;
/// unknown ids render as an empty cell. The caller is responsible for
/// writing the text to a file (prepend a UTF-8 BOM so Excel shows Arabic
/// correctly).
String buildPaymentsCsv(
  List<Payment> payments, {
  Map<String, String> patientNames = const {},
  Map<String, String> serviceNames = const {},
}) {
  final rows = <List<Object?>>[
    ['التاريخ', 'المريض', 'الخدمة', 'طريقة الدفع', 'المبلغ', 'ملاحظة'],
    for (final p in payments)
      [
        p.date,
        p.patientId == null ? '' : (patientNames[p.patientId] ?? ''),
        p.serviceId == null ? '' : (serviceNames[p.serviceId] ?? ''),
        paymentMethodLabel(p.method),
        p.amount,
        p.note,
      ],
  ];
  return const ListToCsvConverter().convert(rows);
}
