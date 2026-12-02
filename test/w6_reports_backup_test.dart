import 'dart:convert';

import 'package:ent_clinic/core/backup/backup_service.dart';
import 'package:ent_clinic/core/utils/format_utils.dart';
import 'package:ent_clinic/features/reports/monthly_report.dart';
import 'package:ent_clinic/features/reports/reminders.dart';
import 'package:ent_clinic/features/reports/report_export.dart';
import 'package:ent_clinic/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('computeMonthlyReport', () {
    final payments = [
      const Payment(id: 'p1', amount: 1500, date: '2026-12-03'),
      const Payment(id: 'p2', amount: 2500.5, date: '2026-12-20'),
      const Payment(id: 'p3', amount: 9999, date: '2026-11-30'),
    ];
    final patients = [
      const Patient(
        id: 'a',
        fileNumber: 1,
        fullName: 'أحمد',
        createdAt: '2026-12-01T09:00:00.000',
      ),
      const Patient(
        id: 'b',
        fileNumber: 2,
        fullName: 'فاطمة',
        createdAt: '2026-11-15T09:00:00.000',
      ),
      // Created before the createdAt field existed: not counted.
      const Patient(id: 'c', fileNumber: 3, fullName: 'قديم'),
    ];
    final visits = [
      const Visit(
        id: 'v1',
        patientId: 'a',
        date: '2026-12-03',
        diagnosis: 'التهاب الأذن الوسطى',
      ),
      const Visit(
        id: 'v2',
        patientId: 'a',
        date: '2026-12-03',
        diagnosis: 'التهاب الأذن الوسطى',
      ),
      const Visit(
        id: 'v3',
        patientId: 'b',
        date: '2026-12-04',
        diagnosis: 'حساسية الأنف',
      ),
      const Visit(
        id: 'v4',
        patientId: 'b',
        date: '2026-12-04',
        diagnosis: '',
      ),
      const Visit(
        id: 'v5',
        patientId: 'b',
        date: '2026-11-30',
        diagnosis: 'التهاب الأذن الوسطى',
      ),
    ];
    final appointments = [
      const Appointment(
        id: 'ap1',
        patientId: 'a',
        date: '2026-12-03',
        time: '09:00',
      ),
      const Appointment(
        id: 'ap2',
        patientId: 'b',
        date: '2026-12-04',
        time: '10:00',
      ),
      const Appointment(
        id: 'ap3',
        patientId: 'b',
        date: '2026-11-01',
        time: '10:00',
      ),
    ];

    test('sums only this month and counts new patients by createdAt', () {
      final report = computeMonthlyReport(
        month: '2026-12',
        payments: payments,
        patients: patients,
        visits: visits,
        appointments: appointments,
      );
      expect(report.revenue, 4000.5);
      expect(report.newPatients, 1);
      expect(report.visitsCount, 4);
      expect(report.appointmentsCount, 2);
    });

    test('top diagnoses counts non-empty diagnoses, most frequent first',
        () {
      final report = computeMonthlyReport(
        month: '2026-12',
        payments: payments,
        patients: patients,
        visits: visits,
        appointments: appointments,
      );
      expect(report.topDiagnoses.length, 2);
      expect(report.topDiagnoses.first.diagnosis, 'التهاب الأذن الوسطى');
      expect(report.topDiagnoses.first.count, 2);
      expect(report.topDiagnoses.last.diagnosis, 'حساسية الأنف');
    });

    test('busiest days combine appointments and visits', () {
      final report = computeMonthlyReport(
        month: '2026-12',
        payments: payments,
        patients: patients,
        visits: visits,
        appointments: appointments,
      );
      // 2026-12-03: 2 visits + 1 appointment = 3; 2026-12-04: 2 + 1 = 3.
      expect(report.busiestDays.length, 2);
      expect(report.busiestDays.first.count, 3);
      expect(report.busiestDays.first.date, '2026-12-03');
      expect(report.busiestDays.last.date, '2026-12-04');
    });

    test('empty month reports zeros', () {
      final report = computeMonthlyReport(
        month: '2027-01',
        payments: payments,
        patients: patients,
        visits: visits,
        appointments: appointments,
      );
      expect(report.revenue, 0);
      expect(report.newPatients, 0);
      expect(report.topDiagnoses, isEmpty);
      expect(report.busiestDays, isEmpty);
    });

    test('month helpers', () {
      expect(monthBounds('2026-12').first, '2026-12-01');
      expect(monthBounds('2026-12').last, '2026-12-31');
      expect(monthBounds('2026-02').last, '2026-02-28');
      expect(previousMonth('2026-01'), '2025-12');
      expect(nextMonth('2026-12'), '2027-01');
      expect(monthLabel('2026-12'), 'ديسمبر 2026');
    });
  });

  group('report CSV export', () {
    test('contains Arabic headers, figures and a BOM', () {
      final report = computeMonthlyReport(
        month: '2026-12',
        payments: [
          const Payment(id: 'p1', amount: 1500, date: '2026-12-03'),
        ],
        patients: const [],
        visits: [
          const Visit(
            id: 'v1',
            patientId: 'a',
            date: '2026-12-03',
            diagnosis: 'التهاب الأذن الوسطى',
          ),
        ],
        appointments: const [],
      );
      final csv = buildMonthlyReportCsv(
        report,
        clinicName: 'عيادتي',
        currency: 'د.ج',
      );
      expect(csv.startsWith('\uFEFF'), isTrue);
      expect(csv, contains('تقرير شهري'));
      expect(csv, contains('ديسمبر 2026'));
      expect(csv, contains('التهاب الأذن الوسطى'));
      expect(csv, contains('عيادتي'));
    });
  });

  group('reminders', () {
    test('tomorrowAppointments keeps only tomorrow, excludes cancelled',
        () {
      final now = DateTime(2026, 12, 2, 10);
      final list = [
        const Appointment(
          id: 'a1',
          patientId: 'p1',
          date: '2026-12-03',
          time: '10:00',
        ),
        const Appointment(
          id: 'a2',
          patientId: 'p1',
          date: '2026-12-03',
          time: '09:00',
          status: 'cancelled',
        ),
        const Appointment(
          id: 'a3',
          patientId: 'p1',
          date: '2026-12-03',
          time: '11:00',
          status: 'no_show',
        ),
        const Appointment(
          id: 'a4',
          patientId: 'p1',
          date: '2026-12-02',
          time: '09:00',
        ),
      ];
      final rows = tomorrowAppointments(list, now);
      expect(rows.map((a) => a.id), ['a1']);
      expect(tomorrowDateString(now), '2026-12-03');
    });

    test('reminder message and WhatsApp link use international phone', () {
      final message = reminderMessage(
        clinicName: 'عيادة النور',
        time: '09:30',
      );
      expect(
        message,
        'تذكير: لديك موعد غداً في عيادة عيادة النور على الساعة 09:30',
      );
      final url = reminderWhatsAppUrl(
        phone: '0550 12 34 56',
        clinicName: 'عيادة النور',
        time: '09:30',
      );
      expect(url.startsWith('https://wa.me/213550123456?text='), isTrue);
      expect(url, contains(Uri.encodeComponent(message)));
      // No phone -> empty link (button stays disabled in the UI).
      expect(
        reminderWhatsAppUrl(phone: '', clinicName: 'x', time: '09:30'),
        '',
      );
    });

    test('phoneToInternational handles local, spaced and +213 numbers', () {
      expect(phoneToInternational('0550123456'), '213550123456');
      expect(phoneToInternational('0550 12 34 56'), '213550123456');
      expect(phoneToInternational('+213550123456'), '213550123456');
      expect(phoneToInternational('213550123456'), '213550123456');
      expect(phoneToInternational(''), '');
    });
  });

  group('Patient.createdAt', () {
    test('round-trips through toMap/fromMap', () {
      const patient = Patient(
        id: 'p1',
        fileNumber: 5,
        fullName: 'أحمد',
        createdAt: '2026-12-01T09:00:00.000',
      );
      final restored = Patient.fromMap(patient.toMap(), 'p1');
      expect(restored.createdAt, '2026-12-01T09:00:00.000');
      expect(restored.copyWith(createdAt: '2026-12-02').createdAt, '2026-12-02');
    });

    test('accepts a DateTime value and defaults to empty', () {
      final fromDateTime = Patient.fromMap(
        {'fullName': 'x', 'createdAt': DateTime(2026, 12, 1, 9)},
        'p1',
      );
      expect(fromDateTime.createdAt, startsWith('2026-12-01'));
      expect(Patient.fromMap({}, 'p1').createdAt, '');
    });
  });

  group('backup JSON', () {
    const dashboardJson = {
      'version': 1,
      'exportedAt': '2026-12-02T10:00:00.000',
      'patients': [
        {
          'id': 7,
          'fullName': 'أحمد بن يوسف',
          'phone': '0550123456',
          'createdAt': '2026-12-01T09:00:00.000',
        },
      ],
      'services': [
        {'id': 's1', 'name': 'استشارة', 'price': 2000},
      ],
      'appointments': [
        {
          'id': 'a1',
          'patientId': 7,
          'date': '2026-12-03',
          'time': '09:30',
          'status': 'booked',
        },
      ],
      'visits': [],
      'payments': [
        {'id': 'pay1', 'amount': 2000, 'date': '2026-12-03', 'patientId': 7},
      ],
      'inventory': [],
      'attachments': [],
      'settings': {'clinicName': 'عيادتي', 'currency': 'د.ج'},
    };

    test('dashboard int ids map to fileNumber and int refs to strings', () {
      final backup = BackupService.validateAndParse(
        Map<String, dynamic>.from(dashboardJson),
      );
      expect(backup.patients.length, 1);
      expect(backup.patients.first.fileNumber, 7);
      expect(backup.patients.first.id, '');
      expect(backup.patients.first.createdAt, '2026-12-01T09:00:00.000');
      expect(backup.appointments.first.patientId, '7');
      expect(backup.payments.first.patientId, '7');
      expect(backup.settings?.clinicName, 'عيادتي');
    });

    test('export round-trip preserves every collection', () {
      final original = ClinicBackup(
        patients: [
          const Patient(
            id: 'p1',
            fileNumber: 1,
            fullName: 'أحمد',
            createdAt: '2026-12-01T09:00:00.000',
          ),
        ],
        services: [const Service(id: 's1', name: 'استشارة', price: 2000)],
        appointments: [
          const Appointment(
            id: 'a1',
            patientId: 'p1',
            date: '2026-12-03',
            time: '09:30',
          ),
        ],
        visits: [
          const Visit(
            id: 'v1',
            patientId: 'p1',
            date: '2026-12-03',
            diagnosis: 'التهاب الأذن الوسطى',
          ),
        ],
        payments: [
          const Payment(id: 'pay1', amount: 2000, date: '2026-12-03'),
        ],
        inventory: [
          const InventoryItem(id: 'i1', name: 'قفازات', quantity: 10),
        ],
        attachments: [
          const Attachment(
            id: 'at1',
            patientId: 'p1',
            fileName: 'scan.jpg',
            storagePath: 'attachments/p1/scan.jpg',
            downloadUrl: 'https://example.com/scan.jpg',
          ),
        ],
        settings: const ClinicSettings(clinicName: 'عيادتي'),
      );
      final exported = BackupService.buildExportJson(
        original,
        now: DateTime(2026, 12, 2, 10),
      );
      expect(exported['version'], 1);
      expect(exported['exportedAt'], '2026-12-02T10:00:00.000');
      final decoded =
          jsonDecode(jsonEncode(exported)) as Map<String, dynamic>;
      final restored = BackupService.validateAndParse(decoded);
      expect(restored.patients.first.fullName, 'أحمد');
      expect(restored.patients.first.createdAt, '2026-12-01T09:00:00.000');
      expect(restored.services.first.price, 2000);
      expect(restored.visits.first.diagnosis, 'التهاب الأذن الوسطى');
      expect(restored.attachments.first.storagePath, 'attachments/p1/scan.jpg');
      expect(restored.settings?.clinicName, 'عيادتي');
      expect(ClinicBackup.topLevelKeys.length, 8);
    });

    test('validation rejects a wrong version', () {
      final bad = Map<String, dynamic>.from(dashboardJson)..['version'] = 2;
      expect(
        () => BackupService.validateAndParse(bad),
        throwsA(
          isA<BackupValidationException>().having(
            (e) => e.message,
            'message',
            contains('غير مدعوم'),
          ),
        ),
      );
      final missingVersion = Map<String, dynamic>.from(dashboardJson)
        ..remove('version');
      expect(
        () => BackupService.validateAndParse(missingVersion),
        throwsA(isA<BackupValidationException>()),
      );
    });

    test('validation rejects missing top-level keys and bad list types', () {
      final missing = Map<String, dynamic>.from(dashboardJson)
        ..remove('payments');
      expect(
        () => BackupService.validateAndParse(missing),
        throwsA(
          isA<BackupValidationException>().having(
            (e) => e.message,
            'message',
            contains('payments'),
          ),
        ),
      );
      final badType = Map<String, dynamic>.from(dashboardJson)
        ..['visits'] = {'not': 'a list'};
      expect(
        () => BackupService.validateAndParse(badType),
        throwsA(isA<BackupValidationException>()),
      );
    });
  });
}
