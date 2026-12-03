import 'package:ent_clinic/features/payments/payment_form.dart';
import 'package:ent_clinic/features/payments/payments_helpers.dart';
import 'package:ent_clinic/models/patient.dart';
import 'package:ent_clinic/models/payment.dart';
import 'package:ent_clinic/models/service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final payments = [
    const Payment(id: 'p1', amount: 2000, date: '2026-12-01', method: 'cash'),
    const Payment(id: 'p2', amount: 1500, date: '2026-12-02', method: 'card'),
    const Payment(
      id: 'p3',
      amount: 1000,
      date: '2026-11-25',
      method: 'transfer',
      note: 'متابعة',
    ),
  ];

  group('paymentPeriodRange', () {
    // Wednesday 2026-12-02.
    test('today is a single day', () {
      final range = paymentPeriodRange(
        PaymentPeriod.today,
        now: DateTime(2026, 12, 2),
      );
      expect((range.from, range.to), ('2026-12-02', '2026-12-02'));
    });

    test('week is Monday to Sunday', () {
      final range = paymentPeriodRange(
        PaymentPeriod.week,
        now: DateTime(2026, 12, 2),
      );
      expect((range.from, range.to), ('2026-11-30', '2026-12-06'));
    });

    test('month is first to last day', () {
      final range = paymentPeriodRange(
        PaymentPeriod.month,
        now: DateTime(2026, 12, 2),
      );
      expect((range.from, range.to), ('2026-12-01', '2026-12-31'));
    });

    test('custom uses the given dates', () {
      final range = paymentPeriodRange(
        PaymentPeriod.custom,
        customFrom: DateTime(2026, 11, 1),
        customTo: DateTime(2026, 11, 30),
      );
      expect((range.from, range.to), ('2026-11-01', '2026-11-30'));
    });
  });

  group('filterPaymentsByPeriod + totalPayments', () {
    test('keeps only payments inside the inclusive range', () {
      final filtered = filterPaymentsByPeriod(
        payments,
        '2026-12-01',
        '2026-12-31',
      );
      expect(filtered.map((p) => p.id), ['p1', 'p2']);
      expect(totalPayments(filtered), 3500);
    });

    test('total is 0 for an empty list', () {
      expect(totalPayments([]), 0);
    });

    test('boundaries are inclusive', () {
      final filtered = filterPaymentsByPeriod(
        payments,
        '2026-12-02',
        '2026-12-02',
      );
      expect(filtered.map((p) => p.id), ['p2']);
    });
  });

  group('paymentMethodLabel', () {
    test('maps the three methods to Arabic', () {
      expect(paymentMethodLabel('cash'), 'نقداً');
      expect(paymentMethodLabel('card'), 'بطاقة');
      expect(paymentMethodLabel('transfer'), 'تحويل');
    });
  });

  group('buildPaymentsCsv', () {
    test('has Arabic headers and one row per payment', () {
      final csv = buildPaymentsCsv(
        payments.sublist(0, 2),
        patientNames: const {'pat1': 'أحمد'},
        serviceNames: const {'svc1': 'كشف أولي'},
      );
      final lines = csv.split('\n').where((l) => l.trim().isNotEmpty).toList();
      expect(lines.first, contains('التاريخ'));
      expect(lines.first, contains('المريض'));
      expect(lines.first, contains('الخدمة'));
      expect(lines.first, contains('طريقة الدفع'));
      expect(lines.first, contains('المبلغ'));
      expect(lines.first, contains('ملاحظة'));
      expect(lines.length, 3);
      expect(lines[1], contains('2026-12-01'));
      expect(lines[1], contains('2000'));
      expect(lines[2], contains('بطاقة'));
    });

    test('empty list still has the header row', () {
      final csv = buildPaymentsCsv([]);
      expect(csv.trim(), contains('التاريخ'));
      expect(csv.split('\n').where((l) => l.trim().isNotEmpty).length, 1);
    });
  });

  group('PaymentForm widget', () {
    const patients = [
      Patient(id: 'pat1', fileNumber: 1, fullName: 'أحمد بن علي'),
    ];
    const services = [
      Service(id: 'svc1', name: 'كشف أولي', price: 2000, durationMin: 30),
    ];

    Future<void> pumpForm(
      WidgetTester tester, {
      Payment? initial,
      required void Function(Payment) onSubmit,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          home: Scaffold(
            body: PaymentForm(
              initial: initial,
              patients: patients,
              services: services,
              onSubmit: onSubmit,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows a validation error for a zero amount', (tester) async {
      var submitted = false;
      await pumpForm(tester, onSubmit: (_) => submitted = true);
      await tester.enterText(
        find.byKey(const ValueKey('amountField')),
        '0',
      );
      await tester.tap(find.text('حفظ'));
      await tester.pump();
      expect(find.text('أدخل مبلغاً صحيحاً أكبر من صفر'), findsOneWidget);
      expect(submitted, isFalse);
    });

    testWidgets('shows a validation error for an empty amount', (tester) async {
      var submitted = false;
      await pumpForm(tester, onSubmit: (_) => submitted = true);
      await tester.tap(find.text('حفظ'));
      await tester.pump();
      expect(find.text('أدخل مبلغاً صحيحاً أكبر من صفر'), findsOneWidget);
      expect(submitted, isFalse);
    });

    testWidgets('submits a valid payment with amount, method and date',
        (tester) async {
      Payment? submitted;
      await pumpForm(tester, onSubmit: (p) => submitted = p);
      await tester.enterText(
        find.byKey(const ValueKey('amountField')),
        '1500',
      );
      await tester.tap(find.text('حفظ'));
      await tester.pump();
      expect(submitted, isNotNull);
      expect(submitted!.amount, 1500);
      expect(submitted!.method, 'cash');
      expect(submitted!.date, isNotEmpty);
    });

    testWidgets('prefills the amount when editing', (tester) async {
      await pumpForm(
        tester,
        initial: const Payment(
          id: 'p9',
          amount: 2500,
          date: '2026-12-02',
          method: 'card',
        ),
        onSubmit: (_) {},
      );
      final field = tester.widget<TextFormField>(
        find.byKey(const ValueKey('amountField')),
      );
      expect(field.controller?.text, '2500');
      expect(find.text('التاريخ: 2026-12-02'), findsOneWidget);
    });
  });
}
