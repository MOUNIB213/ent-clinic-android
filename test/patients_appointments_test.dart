import 'package:ent_clinic/features/appointments/appointment_actions.dart';
import 'package:ent_clinic/features/appointments/appointment_form_screen.dart';
import 'package:ent_clinic/features/appointments/appointment_logic.dart';
import 'package:ent_clinic/features/patients/patient_form_screen.dart';
import 'package:ent_clinic/features/patients/patient_logic.dart';
import 'package:ent_clinic/models/appointment.dart';
import 'package:ent_clinic/models/patient.dart';
import 'package:ent_clinic/models/service.dart';
import 'package:ent_clinic/repositories/appointments_repository.dart';
import 'package:ent_clinic/repositories/patients_repository.dart';
import 'package:ent_clinic/repositories/services_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// ---------------------------------------------------------------------------
// In-memory fakes (no Firebase involved).
// ---------------------------------------------------------------------------

class FakePatientsRepository implements PatientsRepository {
  final List<Patient> patients = [];
  Patient? added;
  int _seq = 0;

  @override
  Stream<List<Patient>> watchAll() => Stream.value(List.of(patients));

  @override
  Future<List<Patient>> getAll() async => List.of(patients);

  @override
  Future<Patient?> getById(String id) async =>
      patients.where((p) => p.id == id).firstOrNull;

  @override
  Future<Patient?> getByFileNumber(int fileNumber) async => patients
      .where((p) => p.fileNumber == fileNumber)
      .firstOrNull;

  @override
  Future<int> getNextFileNumber() async => nextFileNumber(patients);

  @override
  Future<PatientRecordCounts> countLinkedRecords(String patientId) async =>
      const PatientRecordCounts();

  @override
  Future<String> add(Patient patient) async {
    final id = 'p${++_seq}';
    added = patient.copyWith(id: id);
    patients.add(added!);
    return id;
  }

  @override
  Future<void> update(Patient patient) async {
    final index = patients.indexWhere((p) => p.id == patient.id);
    if (index >= 0) patients[index] = patient;
  }

  @override
  Future<void> setWithId(String id, Patient patient) async {
    final withId = patient.copyWith(id: id);
    final index = patients.indexWhere((p) => p.id == id);
    if (index >= 0) {
      patients[index] = withId;
    } else {
      patients.add(withId);
    }
  }

  @override
  Future<void> delete(String id) async {
    patients.removeWhere((p) => p.id == id);
  }

  @override
  Future<void> deleteCascade(String patientId) async => delete(patientId);
}

class FakeAppointmentsRepository implements AppointmentsRepository {
  final List<Appointment> appointments = [];
  Appointment? added;
  int _seq = 0;

  @override
  Stream<List<Appointment>> watchByDate(String date) =>
      Stream.value(_byDate(date));

  @override
  Future<List<Appointment>> getAll() async => List.of(appointments);

  @override
  Future<List<Appointment>> getByDate(String date) async => _byDate(date);

  @override
  Future<List<Appointment>> getByDateRange(
    String fromDate,
    String toDate,
  ) async =>
      appointments
          .where((a) => a.date.compareTo(fromDate) >= 0 && a.date.compareTo(toDate) <= 0)
          .toList();

  List<Appointment> _byDate(String date) {
    final list =
        appointments.where((a) => a.date == date).toList()
          ..sort((a, b) => a.time.compareTo(b.time));
    return list;
  }

  @override
  Future<List<Appointment>> getByPatient(String patientId) async =>
      appointments.where((a) => a.patientId == patientId).toList();

  @override
  Stream<List<Appointment>> watchByPatient(String patientId) =>
      Stream.value(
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
    final id = 'a${++_seq}';
    added = appointment.copyWith(id: id);
    appointments.add(added!);
    return id;
  }

  @override
  Future<void> update(Appointment appointment) async {
    final index = appointments.indexWhere((a) => a.id == appointment.id);
    if (index >= 0) appointments[index] = appointment;
  }

  @override
  Future<void> setWithId(String id, Appointment appointment) async {
    final withId = appointment.copyWith(id: id);
    final index = appointments.indexWhere((a) => a.id == id);
    if (index >= 0) {
      appointments[index] = withId;
    } else {
      appointments.add(withId);
    }
  }

  @override
  Future<void> delete(String id) async {
    appointments.removeWhere((a) => a.id == id);
  }

  @override
  Future<void> setStatus(String id, String status) async {
    final appointment = await getById(id);
    if (appointment != null) {
      await update(appointment.copyWith(status: status));
    }
  }

  @override
  Future<int> countWaiting(String date) async {
    // Same rule as the top-level helper (arrived / in_consult), computed
    // inline here because the method name shadows the imported function.
    final day = _byDate(date);
    return day
        .where((a) => a.status == 'arrived' || a.status == 'in_consult')
        .length;
  }
}

class FakeServicesRepository implements ServicesRepository {
  final List<Service> services = [];

  @override
  Stream<List<Service>> watchAll() => Stream.value(List.of(services));

  @override
  Future<List<Service>> getAll() async => List.of(services);

  @override
  Future<Service?> getById(String id) async =>
      services.where((s) => s.id == id).firstOrNull;

  @override
  Future<String> add(Service service) async => service.id;

  @override
  Future<void> update(Service service) async {}

  @override
  Future<void> setWithId(String id, Service service) async {}

  @override
  Future<void> delete(String id) async {}
}

Patient _patient({
  String id = 'p1',
  int fileNumber = 1,
  String name = 'أحمد بن علي',
  String phone = '0550123456',
}) =>
    Patient(id: id, fileNumber: fileNumber, fullName: name, phone: phone);

/// Taps a button that may sit below the fold of a scrollable form: scroll
/// it into view first, then tap.
Future<void> _tapButton(WidgetTester tester, String text) async {
  // A focused text field scrolls itself back into view on the next frame,
  // which can push the button off-screen again — unfocus first.
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
  final finder = find.text(text, skipOffstage: false);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

Appointment _appointment({
  String id = 'a1',
  String date = '2026-12-02',
  String time = '09:00',
  String status = 'booked',
}) =>
    Appointment(
      id: id,
      patientId: 'p1',
      date: date,
      time: time,
      status: status,
    );

// ---------------------------------------------------------------------------
// Unit tests: file numbers, search, status flow, date filtering.
// ---------------------------------------------------------------------------

void main() {
  group('nextFileNumber', () {
    test('starts at 1 when there are no patients', () {
      expect(nextFileNumber([]), 1);
    });

    test('is max existing fileNumber + 1', () {
      final patients = [
        _patient(fileNumber: 1),
        _patient(id: 'p2', fileNumber: 3),
        _patient(id: 'p3', fileNumber: 2),
      ];
      expect(nextFileNumber(patients), 4);
    });

    test('ignores gaps and does not reuse deleted numbers', () {
      expect(nextFileNumber([_patient(fileNumber: 7)]), 8);
    });
  });

  group('filterPatients', () {
    final patients = [
      _patient(name: 'أحمد بن علي', phone: '0550123456'),
      _patient(id: 'p2', fileNumber: 2, name: 'فاطمة زهراء', phone: '0661234567'),
      _patient(id: 'p3', fileNumber: 3, name: 'محمد أمين', phone: '0777654321'),
    ];

    test('empty query returns all patients', () {
      expect(filterPatients(patients, ''), hasLength(3));
    });

    test('matches by name substring', () {
      final result = filterPatients(patients, 'فاطمة');
      expect(result, hasLength(1));
      expect(result.first.fullName, 'فاطمة زهراء');
    });

    test('matches by phone substring', () {
      final result = filterPatients(patients, '0661');
      expect(result, hasLength(1));
      expect(result.first.fullName, 'فاطمة زهراء');
    });

    test('no match returns an empty list', () {
      expect(filterPatients(patients, 'غير موجود'), isEmpty);
    });
  });

  group('appointment status flow', () {
    test('labels are Arabic', () {
      expect(appointmentStatusLabel('booked'), 'محجوز');
      expect(appointmentStatusLabel('arrived'), 'حضر');
      expect(appointmentStatusLabel('in_consult'), 'عند الطبيب');
      expect(appointmentStatusLabel('done'), 'مكتمل');
      expect(appointmentStatusLabel('cancelled'), 'ملغي');
      expect(appointmentStatusLabel('no_show'), 'لم يحضر');
    });

    test('main flow advances booked -> arrived -> in_consult -> done', () {
      expect(nextStatus('booked'), 'arrived');
      expect(nextStatus('arrived'), 'in_consult');
      expect(nextStatus('in_consult'), 'done');
      expect(nextStatus('done'), isNull);
      expect(nextStatus('cancelled'), isNull);
      expect(nextStatus('no_show'), isNull);
    });

    test('final statuses have no actions; others offer advance + cancel + no-show', () {
      expect(availableStatusActions('done'), isEmpty);
      expect(availableStatusActions('cancelled'), isEmpty);
      expect(availableStatusActions('no_show'), isEmpty);

      final bookedActions = availableStatusActions('booked');
      expect(
        bookedActions.map((a) => a.targetStatus),
        ['arrived', 'cancelled', 'no_show'],
      );
      expect(bookedActions.first.label, 'تأكيد الحضور');
      expect(availableStatusActions('arrived').first.label, 'بدء الكشف');
      expect(availableStatusActions('in_consult').first.label, 'إنهاء الكشف');
    });

    test('waiting statuses are arrived and in_consult only', () {
      expect(isWaitingStatus('arrived'), isTrue);
      expect(isWaitingStatus('in_consult'), isTrue);
      expect(isWaitingStatus('booked'), isFalse);
      expect(isWaitingStatus('done'), isFalse);
      expect(isFinalStatus('done'), isTrue);
      expect(isFinalStatus('cancelled'), isTrue);
      expect(isFinalStatus('booked'), isFalse);
    });
  });

  group('appointment date filtering', () {
    final appointments = [
      _appointment(id: 'a1', date: '2026-12-02', time: '09:00'),
      _appointment(id: 'a2', date: '2026-12-02', time: '10:00', status: 'arrived'),
      _appointment(id: 'a3', date: '2026-12-03', time: '09:00', status: 'done'),
    ];

    test('appointmentsForDate keeps only that day', () {
      final result = appointmentsForDate(appointments, '2026-12-02');
      expect(result.map((a) => a.id), ['a1', 'a2']);
      expect(appointmentsForDate(appointments, '2026-12-04'), isEmpty);
    });

    test('filterAppointmentsByStatus keeps all for "all" and filters otherwise', () {
      expect(filterAppointmentsByStatus(appointments, 'all'), hasLength(3));
      expect(filterAppointmentsByStatus(appointments, null), hasLength(3));
      final booked = filterAppointmentsByStatus(appointments, 'booked');
      expect(booked.map((a) => a.id), ['a1']);
    });

    test('countWaiting counts arrived and in_consult only', () {
      expect(countWaiting(appointments), 1);
      expect(
        countWaiting([
          _appointment(status: 'arrived'),
          _appointment(id: 'a9', status: 'in_consult'),
          _appointment(id: 'a8', status: 'booked'),
        ]),
        2,
      );
    });
  });

  // -------------------------------------------------------------------------
  // Widget tests.
  // -------------------------------------------------------------------------

  group('PatientFormScreen', () {
    testWidgets('empty name shows a validation error and saves nothing',
        (tester) async {
      final repo = FakePatientsRepository();
      await tester.pumpWidget(
        MaterialApp(home: PatientFormScreen(patientsRepository: repo)),
      );
      await tester.pumpAndSettle();

      await _tapButton(tester, 'إضافة المريض');

      // The error renders inside the name field, which may have scrolled
      // off-screen after scrolling the save button into view.
      expect(
        find.text('الاسم الكامل مطلوب', skipOffstage: false),
        findsOneWidget,
      );
      expect(repo.added, isNull);
    });

    testWidgets('valid form assigns fileNumber 1 and saves the patient',
        (tester) async {
      final repo = FakePatientsRepository();
      await tester.pumpWidget(
        MaterialApp(home: PatientFormScreen(patientsRepository: repo)),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, 'أحمد بن علي');
      await _tapButton(tester, 'إضافة المريض');

      expect(repo.added, isNotNull);
      expect(repo.added!.fullName, 'أحمد بن علي');
      expect(repo.added!.fileNumber, 1);
    });

    testWidgets('second patient gets fileNumber 2', (tester) async {
      final repo = FakePatientsRepository();
      repo.patients.add(_patient(fileNumber: 1));
      await tester.pumpWidget(
        MaterialApp(home: PatientFormScreen(patientsRepository: repo)),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, 'فاطمة زهراء');
      await _tapButton(tester, 'إضافة المريض');

      expect(repo.added!.fileNumber, 2);
    });
  });

  group('AppointmentFormScreen', () {
    testWidgets('booking without a patient shows an error and saves nothing',
        (tester) async {
      final appointments = FakeAppointmentsRepository();
      final patients = FakePatientsRepository();
      await tester.pumpWidget(
        MaterialApp(
          home: AppointmentFormScreen(
            appointmentsRepository: appointments,
            patientsRepository: patients,
            servicesRepository: FakeServicesRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _tapButton(tester, 'حجز الموعد');

      expect(find.text('يرجى اختيار المريض أولاً'), findsOneWidget);
      expect(appointments.added, isNull);
    });

    testWidgets('booking with patient and time saves a booked appointment',
        (tester) async {
      final appointments = FakeAppointmentsRepository();
      final patients = FakePatientsRepository();
      patients.patients.add(_patient());
      await tester.pumpWidget(
        MaterialApp(
          home: AppointmentFormScreen(
            appointmentsRepository: appointments,
            patientsRepository: patients,
            servicesRepository: FakeServicesRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Pick the patient from the searchable picker.
      await tester.tap(find.text('اختيار المريض *'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('أحمد بن علي'));
      await tester.pumpAndSettle();

      // Pick a time (default 09:00) and confirm the time picker.
      await tester.tap(find.text('اختيار الوقت *'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await _tapButton(tester, 'حجز الموعد');

      expect(appointments.added, isNotNull);
      expect(appointments.added!.patientId, 'p1');
      expect(appointments.added!.status, 'booked');
      expect(appointments.added!.time, '09:00');
    });
  });

  group('appointment actions sheet', () {
    testWidgets('booked appointment advances to arrived via the sheet',
        (tester) async {
      final repo = FakeAppointmentsRepository();
      final appointment = _appointment(status: 'booked');
      repo.appointments.add(appointment);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => showAppointmentActions(
                  context,
                  appointment: appointment,
                  appointmentsRepository: repo,
                  patientName: 'أحمد بن علي',
                ),
                child: const Text('فتح'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('فتح'));
      await tester.pumpAndSettle();

      expect(find.text('تأكيد الحضور'), findsOneWidget);
      expect(find.text('إلغاء'), findsOneWidget);
      expect(find.text('لم يحضر'), findsOneWidget);

      await tester.tap(find.text('تأكيد الحضور'));
      await tester.pumpAndSettle();

      expect(repo.appointments.first.status, 'arrived');
    });

    testWidgets('done appointment offers no status actions', (tester) async {
      final repo = FakeAppointmentsRepository();
      final appointment = _appointment(status: 'done');
      repo.appointments.add(appointment);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => showAppointmentActions(
                  context,
                  appointment: appointment,
                  appointmentsRepository: repo,
                  patientName: 'أحمد بن علي',
                ),
                child: const Text('فتح'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('فتح'));
      await tester.pumpAndSettle();

      expect(find.text('تأكيد الحضور'), findsNothing);
      expect(find.text('إلغاء'), findsNothing);
      expect(find.text('مكتمل'), findsOneWidget);
    });
  });
}
