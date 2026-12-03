import 'package:ent_clinic/core/services/session_service.dart';
import 'package:ent_clinic/core/utils/date_utils.dart';
import 'package:ent_clinic/features/attachments/attachments_logic.dart';
import 'package:ent_clinic/features/auth/auth_service.dart';
import 'package:ent_clinic/features/overview/overview_logic.dart';
import 'package:ent_clinic/features/overview/overview_screen.dart';
import 'package:ent_clinic/models/appointment.dart';
import 'package:ent_clinic/models/patient.dart';
import 'package:ent_clinic/models/payment.dart';
import 'package:ent_clinic/models/service.dart';
import 'package:ent_clinic/models/visit.dart';
import 'package:ent_clinic/repositories/appointments_repository.dart';
import 'package:ent_clinic/repositories/patients_repository.dart';
import 'package:ent_clinic/repositories/payments_repository.dart';
import 'package:ent_clinic/repositories/services_repository.dart';
import 'package:ent_clinic/repositories/visits_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

// ---------------------------------------------------------------------------
// In-memory stand-in for the flutter_secure_storage platform channel
// (same pattern as test/auth_test.dart).
// ---------------------------------------------------------------------------
final Map<String, String> _secureStore = {};

void _installSecureStorageMock() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
    (MethodCall call) async {
      final args = (call.arguments as Map?)?.cast<String, dynamic>() ?? {};
      final key = args['key'] as String?;
      switch (call.method) {
        case 'read':
          return _secureStore[key];
        case 'write':
          _secureStore[key!] = args['value'] as String;
          return null;
        case 'delete':
          _secureStore.remove(key);
          return null;
        case 'deleteAll':
          _secureStore.clear();
          return null;
        case 'readAll':
          return Map<String, String>.from(_secureStore);
        case 'containsKey':
          return _secureStore.containsKey(key);
        default:
          return null;
      }
    },
  );
}

// ---------------------------------------------------------------------------
// Minimal in-memory fakes for the overview widget test.
// ---------------------------------------------------------------------------
class _FakeAppointmentsRepository implements AppointmentsRepository {
  _FakeAppointmentsRepository(this.appointments);

  final List<Appointment> appointments;

  @override
  Stream<List<Appointment>> watchByDate(String date) => Stream.value(
        appointments.where((a) => a.date == date).toList(),
      );

  @override
  Future<List<Appointment>> getByDate(String date) async =>
      appointments.where((a) => a.date == date).toList();

  @override
  Future<List<Appointment>> getAll() async => List.of(appointments);

  @override
  Future<List<Appointment>> getByDateRange(String from, String to) async =>
      appointments
          .where((a) => a.date.compareTo(from) >= 0 && a.date.compareTo(to) <= 0)
          .toList();

  @override
  Future<List<Appointment>> getByPatient(String patientId) async =>
      appointments.where((a) => a.patientId == patientId).toList();

  @override
  Stream<List<Appointment>> watchByPatient(String patientId) => Stream.value(
        appointments.where((a) => a.patientId == patientId).toList(),
      );

  @override
  Future<List<Appointment>> getByService(String serviceId) async =>
      appointments.where((a) => a.serviceId == serviceId).toList();

  @override
  Future<Appointment?> getById(String id) async =>
      appointments.where((a) => a.id == id).firstOrNull;

  @override
  Future<String> add(Appointment appointment) async {
    appointments.add(appointment);
    return appointment.id;
  }

  @override
  Future<void> update(Appointment appointment) async {}

  @override
  Future<void> delete(String id) async {
    appointments.removeWhere((a) => a.id == id);
  }

  @override
  Future<void> setWithId(String id, Appointment appointment) async {}

  @override
  Future<void> setStatus(String id, String status) async {
    final index = appointments.indexWhere((a) => a.id == id);
    if (index >= 0) {
      // Mirror the Firestore implementation: moving to 'arrived' stamps
      // the arrival time, which the waiting list uses for wait minutes.
      final arrivedAt = status == 'arrived'
          ? DateTime.now().toIso8601String()
          : appointments[index].arrivedAt;
      appointments[index] = appointments[index].copyWith(
        status: status,
        arrivedAt: arrivedAt,
      );
    }
  }

  @override
  Future<int> countWaiting(String date) async => appointments
      .where((a) =>
          a.date == date &&
          (a.status == 'arrived' || a.status == 'in_consult'))
      .length;
}

class _FakePatientsRepository implements PatientsRepository {
  _FakePatientsRepository(this.patients);

  final List<Patient> patients;

  @override
  Future<List<Patient>> getAll() async => List.of(patients);

  @override
  Stream<List<Patient>> watchAll() => Stream.value(List.of(patients));

  @override
  Future<Patient?> getById(String id) async =>
      patients.where((p) => p.id == id).firstOrNull;

  @override
  Future<Patient?> getByFileNumber(int fileNumber) async =>
      patients.where((p) => p.fileNumber == fileNumber).firstOrNull;

  @override
  Future<int> getNextFileNumber() async => patients.length + 1;

  @override
  Future<PatientRecordCounts> countLinkedRecords(String patientId) async =>
      const PatientRecordCounts();

  @override
  Future<String> add(Patient patient) async {
    patients.add(patient);
    return patient.id;
  }

  @override
  Future<void> update(Patient patient) async {}

  @override
  Future<void> delete(String id) async {}

  @override
  Future<void> setWithId(String id, Patient patient) async {}

  @override
  Future<void> deleteCascade(String patientId) async {}
}

class _FakeVisitsRepository implements VisitsRepository {
  _FakeVisitsRepository(this.visits);

  final List<Visit> visits;

  @override
  Future<List<Visit>> getByDate(String date) async =>
      visits.where((v) => v.date == date).toList();

  @override
  Future<List<Visit>> getByDateRange(String from, String to) async =>
      visits
          .where((v) => v.date.compareTo(from) >= 0 && v.date.compareTo(to) <= 0)
          .toList();

  @override
  Stream<List<Visit>> watchAll() => Stream.value(List.of(visits));

  @override
  Future<List<Visit>> getAll() async => List.of(visits);

  @override
  Stream<List<Visit>> watchByPatient(String patientId) => Stream.value(
        visits.where((v) => v.patientId == patientId).toList(),
      );

  @override
  Future<List<Visit>> getByPatient(String patientId) async =>
      visits.where((v) => v.patientId == patientId).toList();

  @override
  Future<Visit?> getById(String id) async =>
      visits.where((v) => v.id == id).firstOrNull;

  @override
  Future<String> add(Visit visit) async {
    visits.add(visit);
    return visit.id;
  }

  @override
  Future<void> update(Visit visit) async {}

  @override
  Future<void> delete(String id) async {}

  @override
  Future<void> setWithId(String id, Visit visit) async {}
}

class _FakePaymentsRepository implements PaymentsRepository {
  _FakePaymentsRepository(this.payments);

  final List<Payment> payments;

  @override
  Future<List<Payment>> getByDateRange(String from, String to) async =>
      payments
          .where((p) => p.date.compareTo(from) >= 0 && p.date.compareTo(to) <= 0)
          .toList();

  @override
  Stream<List<Payment>> watchAll() => Stream.value(List.of(payments));

  @override
  Future<List<Payment>> getAll() async => List.of(payments);

  @override
  Future<List<Payment>> getByPatient(String patientId) async =>
      payments.where((p) => p.patientId == patientId).toList();

  @override
  Future<List<Payment>> getByService(String serviceId) async =>
      payments.where((p) => p.serviceId == serviceId).toList();

  @override
  Future<Payment?> getById(String id) async =>
      payments.where((p) => p.id == id).firstOrNull;

  @override
  Future<String> add(Payment payment) async {
    payments.add(payment);
    return payment.id;
  }

  @override
  Future<void> update(Payment payment) async {}

  @override
  Future<void> delete(String id) async {}

  @override
  Future<void> setWithId(String id, Payment payment) async {}
}

class _FakeServicesRepository implements ServicesRepository {
  @override
  Future<List<Service>> getAll() async => const [];

  @override
  Stream<List<Service>> watchAll() => Stream.value(const []);

  @override
  Future<Service?> getById(String id) async => null;

  @override
  Future<String> add(Service service) async => service.id;

  @override
  Future<void> update(Service service) async {}

  @override
  Future<void> delete(String id) async {}

  @override
  Future<void> setWithId(String id, Service service) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  _installSecureStorageMock();

  setUp(() => _secureStore.clear());

  group('Admin username — single source of truth (W2 + W6 seam)', () {
    test('changing the username in Settings changes the login username',
        () async {
      const storage = FlutterSecureStorage();
      final sessions = SessionService(storage: storage);
      final auth = AuthService(sessions: sessions);

      // First-run setup as 'admin'.
      await auth.setupAdmin(username: 'admin', password: 's3cret');
      expect(
        await auth.loginAdmin(username: 'admin', password: 's3cret'),
        isTrue,
      );

      // The Settings change-credentials flow: verify current password,
      // then setAdminPassword + setAdminUsername (same code path as
      // SettingsScreen._changeAdminCredentials).
      expect(await sessions.verifyAdminPassword('s3cret'), isTrue);
      await sessions.setAdminPassword('new-pass');
      await sessions.setAdminUsername('dr-ahmed');

      // Old username stops working; new username works with new password.
      expect(
        await auth.loginAdmin(username: 'admin', password: 'new-pass'),
        isFalse,
      );
      expect(
        await auth.loginAdmin(username: 'dr-ahmed', password: 'new-pass'),
        isTrue,
      );
      expect(await sessions.adminUsername, 'dr-ahmed');
    });

    test('setAdminUsername alone changes the login username', () async {
      const storage = FlutterSecureStorage();
      final sessions = SessionService(storage: storage);
      await sessions.setAdminCredentials(username: 'first', password: 'pw1234');
      await sessions.setAdminUsername('second');
      expect(
        await sessions.verifyAdminCredentials(
          username: 'first',
          password: 'pw1234',
        ),
        isFalse,
      );
      expect(
        await sessions.verifyAdminCredentials(
          username: 'second',
          password: 'pw1234',
        ),
        isTrue,
      );
    });
  });

  group('Appointment.arrivedAt', () {
    test('round-trips through toMap/fromMap and copyWith', () {
      const appointment = Appointment(
        id: 'a1',
        patientId: 'p1',
        date: '2026-12-02',
        time: '09:30',
        status: 'arrived',
        arrivedAt: '2026-12-02T09:31:00.000',
      );
      final restored = Appointment.fromMap(appointment.toMap(), 'a1');
      expect(restored.arrivedAt, '2026-12-02T09:31:00.000');
      expect(restored.status, 'arrived');
      // Old records without the field default to '' (wait time unknown).
      final legacy = Appointment.fromMap({
        'patientId': 'p1',
        'date': '2026-12-02',
        'time': '09:30',
        'status': 'booked',
      }, 'a2');
      expect(legacy.arrivedAt, '');
      expect(
        appointment.copyWith(status: 'in_consult').arrivedAt,
        '2026-12-02T09:31:00.000',
      );
    });

    test('fake setStatus stamps arrivedAt on arrival (mirrors Firestore)',
        () async {
      final repo = _FakeAppointmentsRepository([
        const Appointment(id: 'a1', patientId: 'p1', date: '2026-12-02', time: '09:30'),
      ]);
      await repo.setStatus('a1', 'arrived');
      final after = await repo.getById('a1');
      expect(after!.status, 'arrived');
      expect(after.arrivedAt, isNotEmpty);
      expect(DateTime.tryParse(after.arrivedAt), isNotNull);
    });
  });

  group('Overview aggregations', () {
    final now = DateTime(2026, 12, 2, 10, 0);
    const today = '2026-12-02';

    List<Appointment> appointments() => [
          Appointment(
            id: 'a1',
            patientId: 'p1',
            date: today,
            time: '09:00',
            status: 'arrived',
            arrivedAt: '2026-12-02T09:35:00',
          ),
          Appointment(
            id: 'a2',
            patientId: 'p2',
            date: today,
            time: '09:30',
            status: 'in_consult',
            arrivedAt: '2026-12-02T09:30:00',
          ),
          const Appointment(
            id: 'a3',
            patientId: 'p3',
            date: today,
            time: '11:00',
            status: 'booked',
          ),
          const Appointment(
            id: 'a4',
            patientId: 'p1',
            date: today,
            time: '08:00',
            status: 'cancelled',
          ),
          const Appointment(
            id: 'a5',
            patientId: 'p1',
            date: today,
            time: '08:30',
            status: 'no_show',
          ),
          const Appointment(
            id: 'a6',
            patientId: 'p1',
            date: today,
            time: '12:00',
            status: 'done',
          ),
        ];

    test('todayStats counts active appointments, visits, revenue, waiting',
        () {
      final stats = todayStats(
        appointments: appointments(),
        visits: const [
          Visit(id: 'v1', patientId: 'p1', date: today),
          Visit(id: 'v2', patientId: 'p2', date: today),
        ],
        payments: const [
          Payment(id: 'pay1', amount: 1500, date: today),
          Payment(id: 'pay2', amount: 2000, date: today),
        ],
      );
      // 6 appointments minus cancelled + no-show = 4 active.
      expect(stats.appointmentsCount, 4);
      expect(stats.completedVisits, 2);
      expect(stats.todayRevenue, 3500);
      // arrived + in_consult.
      expect(stats.waitingCount, 2);
    });

    test('waitMinutes is now minus arrivedAt; null when unknown', () {
      final arrived = appointments().first;
      expect(waitMinutes(arrived, now), 25);
      const neverArrived = Appointment(
        id: 'a9',
        patientId: 'p1',
        date: today,
        time: '09:00',
        status: 'arrived',
      );
      expect(waitMinutes(neverArrived, now), isNull);
      const future = Appointment(
        id: 'a8',
        patientId: 'p1',
        date: today,
        time: '09:00',
        status: 'arrived',
        arrivedAt: '2026-12-02T11:00:00',
      );
      expect(waitMinutes(future, now), isNull);
    });

    test('waitingAppointments: waiting only, earliest arrival first', () {
      final waiting = waitingAppointments(appointments());
      expect(waiting.map((a) => a.id).toList(), ['a2', 'a1']);
      // Appointments without a recorded arrival time go last.
      final mixed = [
        const Appointment(
          id: 'b1',
          patientId: 'p1',
          date: today,
          time: '09:00',
          status: 'arrived',
        ),
        Appointment(
          id: 'b2',
          patientId: 'p1',
          date: today,
          time: '09:10',
          status: 'arrived',
          arrivedAt: '2026-12-02T09:05:00',
        ),
      ];
      expect(
        waitingAppointments(mixed).map((a) => a.id).toList(),
        ['b2', 'b1'],
      );
    });

    test('revenueLast7Days always returns 7 days, oldest first', () {
      final payments = [
        Payment(id: 'p1', amount: 1000, date: '2026-12-02'),
        Payment(id: 'p2', amount: 500, date: '2026-12-02'),
        Payment(id: 'p3', amount: 2000, date: '2026-11-30'),
        // Outside the window: must not leak in.
        Payment(id: 'p4', amount: 9999, date: '2026-11-20'),
      ];
      final days = revenueLast7Days(payments, now: now);
      expect(days.length, 7);
      expect(days.first.date, '2026-11-26');
      expect(days.last.date, '2026-12-02');
      expect(days.last.amount, 1500);
      expect(days[4].date, '2026-11-30');
      expect(days[4].amount, 2000);
      expect(days[0].amount, 0);
      expect(days.map((d) => d.amount).fold<num>(0, (a, b) => a + b), 3500);
    });

    test('empty inputs give zero stats and a zero chart', () {
      final stats = todayStats(appointments: [], visits: [], payments: []);
      expect(stats.appointmentsCount, 0);
      expect(stats.completedVisits, 0);
      expect(stats.todayRevenue, 0);
      expect(stats.waitingCount, 0);
      expect(waitingAppointments([]), isEmpty);
      expect(revenueLast7Days([], now: now).length, 7);
    });
  });

  group('Attachments logic', () {
    test('10 MB limit: exactly 10 MB allowed, one byte more rejected', () {
      expect(isAttachmentTooLarge(10 * 1024 * 1024), isFalse);
      expect(isAttachmentTooLarge(10 * 1024 * 1024 + 1), isTrue);
      expect(isAttachmentTooLarge(0), isFalse);
      expect(
        attachmentTooLargeMessage(11 * 1024 * 1024),
        contains('10 م.ب'),
      );
    });

    test('formatFileSize uses Arabic units', () {
      expect(formatFileSize(500), '500 ب');
      expect(formatFileSize(2048), '2.0 ك.ب');
      expect(formatFileSize(1536 * 1024), '1.5 م.ب');
    });

    test('mimeTypeForFileName maps common extensions', () {
      expect(mimeTypeForFileName('scan.jpg'), 'image/jpeg');
      expect(mimeTypeForFileName('x.PNG'), 'image/png');
      expect(mimeTypeForFileName('report.pdf'), 'application/pdf');
      expect(mimeTypeForFileName('notes.txt'), 'text/plain');
      expect(mimeTypeForFileName('weird.xyz'), 'application/octet-stream');
    });

    test('sanitizeFileName strips directories', () {
      expect(sanitizeFileName('folder/sub/file.pdf'), 'file.pdf');
      expect(sanitizeFileName('  report.pdf  '), 'report.pdf');
      expect(sanitizeFileName(''), 'ملف');
    });
  });

  group('Overview screen wiring (widget test with fake repositories)', () {
    testWidgets('shows today stats, waiting list and chart section',
        (tester) async {
      // Tall viewport so the whole ListView builds at once (no scrolling).
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      final today = todayString();
      final arrivedAt = DateTime.now()
          .subtract(const Duration(minutes: 25))
          .toIso8601String();
      await tester.pumpWidget(
        MaterialApp(
          home: OverviewScreen(
            appointmentsRepository: _FakeAppointmentsRepository([
              Appointment(
                id: 'a1',
                patientId: 'p1',
                date: today,
                time: '09:00',
                status: 'arrived',
                arrivedAt: arrivedAt,
              ),
              Appointment(
                id: 'a2',
                patientId: 'p2',
                date: today,
                time: '11:00',
                status: 'booked',
              ),
            ]),
            patientsRepository: _FakePatientsRepository([
              const Patient(id: 'p1', fileNumber: 1, fullName: 'أحمد بن يوسف'),
              const Patient(id: 'p2', fileNumber: 2, fullName: 'فاطمة زهراء'),
            ]),
            visitsRepository: _FakeVisitsRepository([
              Visit(id: 'v1', patientId: 'p1', date: today),
            ]),
            paymentsRepository: _FakePaymentsRepository([
              Payment(id: 'pay1', amount: 1500, date: today, patientId: 'p1'),
            ]),
            servicesRepository: _FakeServicesRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Stat cards.
      // 'مواعيد اليوم' appears twice: the stat card and the day list title.
      expect(find.text('مواعيد اليوم'), findsWidgets);
      expect(find.text('مرضى تمت معاينتهم'), findsOneWidget);
      expect(find.text('مداخيل اليوم'), findsOneWidget);
      expect(find.text('في الانتظار'), findsOneWidget);
      // Waiting list: patient name + wait time.
      expect(find.text('قائمة الانتظار الآن'), findsOneWidget);
      expect(find.text('أحمد بن يوسف'), findsWidgets);
      expect(find.text('25 د'), findsOneWidget);
      // Chart, quick actions, reminders link.
      expect(find.text('مداخيل آخر 7 أيام'), findsOneWidget);
      expect(find.text('تذكير مواعيد الغد'), findsOneWidget);
      expect(find.text('مريض جديد'), findsOneWidget);
      expect(find.text('موعد جديد'), findsOneWidget);
      expect(find.text('استشارة جديدة'), findsOneWidget);
      expect(find.text('دفعة جديدة'), findsOneWidget);
      expect(find.text('تذكير مواعيد الغد'), findsOneWidget);
    });

    testWidgets('empty day shows honest empty states', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        MaterialApp(
          home: OverviewScreen(
            appointmentsRepository: _FakeAppointmentsRepository([]),
            patientsRepository: _FakePatientsRepository([]),
            visitsRepository: _FakeVisitsRepository([]),
            paymentsRepository: _FakePaymentsRepository([]),
            servicesRepository: _FakeServicesRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('لا يوجد مرضى في الانتظار حالياً.'), findsOneWidget);
      expect(find.text('لا توجد مواعيد اليوم.'), findsOneWidget);
    });
  });
}
