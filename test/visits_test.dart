import 'package:ent_clinic/core/pdf/prescription_pdf.dart';
import 'package:ent_clinic/core/utils/date_utils.dart';
import 'package:ent_clinic/features/visits/visit_form_screen.dart';
import 'package:ent_clinic/models/appointment.dart';
import 'package:ent_clinic/models/clinic_settings.dart';
import 'package:ent_clinic/models/patient.dart';
import 'package:ent_clinic/models/visit.dart';
import 'package:ent_clinic/repositories/appointments_repository.dart';
import 'package:ent_clinic/repositories/patients_repository.dart';
import 'package:ent_clinic/repositories/visits_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

// ---------- In-memory fakes (no Firestore, no fake production data) ----------

class FakePatientsRepository implements PatientsRepository {
  FakePatientsRepository(this.patients);

  final List<Patient> patients;

  @override
  Future<List<Patient>> getAll() async => List.of(patients);

  @override
  Future<Patient?> getById(String id) async =>
      patients.where((p) => p.id == id).firstOrNull;

  @override
  Future<Patient?> getByFileNumber(int fileNumber) async =>
      patients.where((p) => p.fileNumber == fileNumber).firstOrNull;

  @override
  Future<int> getNextFileNumber() async {
    if (patients.isEmpty) return 1;
    return patients.map((p) => p.fileNumber).reduce((a, b) => a > b ? a : b) +
        1;
  }

  @override
  Future<PatientRecordCounts> countLinkedRecords(String patientId) async =>
      const PatientRecordCounts();

  @override
  Future<void> setWithId(String id, Patient patient) async {
    patients.removeWhere((p) => p.id == id);
    patients.add(patient.copyWith(id: id));
  }

  @override
  Future<void> deleteCascade(String patientId) async {
    patients.removeWhere((p) => p.id == patientId);
  }

  @override
  Stream<List<Patient>> watchAll() => Stream.value(List.of(patients));

  @override
  Future<String> add(Patient patient) async {
    patients.add(patient);
    return patient.id;
  }

  @override
  Future<void> update(Patient patient) async {}

  @override
  Future<void> delete(String id) async {
    patients.removeWhere((p) => p.id == id);
  }
}

class FakeVisitsRepository implements VisitsRepository {
  FakeVisitsRepository([List<Visit>? visits])
      : visits = visits ?? <Visit>[];

  final List<Visit> visits;

  @override
  Future<List<Visit>> getAll() async {
    final sorted = List<Visit>.of(visits);
    sorted.sort((a, b) => b.date.compareTo(a.date));
    return sorted;
  }

  @override
  Future<List<Visit>> getByPatient(String patientId) async =>
      visits.where((v) => v.patientId == patientId).toList();

  @override
  Future<List<Visit>> getByDateRange(String fromDate, String toDate) async =>
      visits
          .where((v) =>
              v.date.compareTo(fromDate) >= 0 && v.date.compareTo(toDate) <= 0)
          .toList();

  @override
  Future<void> setWithId(String id, Visit visit) async {
    visits.removeWhere((v) => v.id == id);
    visits.add(visit.copyWith(id: id));
  }

  @override
  Future<List<Visit>> getByDate(String date) async =>
      visits.where((v) => v.date == date).toList();

  @override
  Future<Visit?> getById(String id) async =>
      visits.where((v) => v.id == id).firstOrNull;

  @override
  Stream<List<Visit>> watchAll() => Stream.value(List.of(visits));

  @override
  Stream<List<Visit>> watchByPatient(String patientId) =>
      Stream.value(getByPatientSync(patientId));

  List<Visit> getByPatientSync(String patientId) =>
      visits.where((v) => v.patientId == patientId).toList();

  @override
  Future<String> add(Visit visit) async {
    final id = 'v${visits.length + 1}';
    visits.add(visit.copyWith(id: id));
    return id;
  }

  @override
  Future<void> update(Visit visit) async {
    final index = visits.indexWhere((v) => v.id == visit.id);
    if (index >= 0) visits[index] = visit;
  }

  @override
  Future<void> delete(String id) async {
    visits.removeWhere((v) => v.id == id);
  }
}

class FakeAppointmentsRepository implements AppointmentsRepository {
  FakeAppointmentsRepository(this.appointments);

  final List<Appointment> appointments;

  @override
  Future<List<Appointment>> getAll() async => List.of(appointments);

  @override
  Future<List<Appointment>> getByPatient(String patientId) async =>
      appointments.where((a) => a.patientId == patientId).toList();

  @override
  Future<List<Appointment>> getByDateRange(
          String fromDate, String toDate) async =>
      appointments
          .where((a) =>
              a.date.compareTo(fromDate) >= 0 && a.date.compareTo(toDate) <= 0)
          .toList();

  @override
  Future<List<Appointment>> getByService(String serviceId) async =>
      appointments.where((a) => a.serviceId == serviceId).toList();

  @override
  Stream<List<Appointment>> watchByPatient(String patientId) =>
      Stream.value(
        appointments.where((a) => a.patientId == patientId).toList(),
      );

  @override
  Future<void> setWithId(String id, Appointment appointment) async {
    appointments.removeWhere((a) => a.id == id);
    appointments.add(appointment.copyWith(id: id));
  }

  @override
  Future<void> setStatus(String id, String status) async {
    final index = appointments.indexWhere((a) => a.id == id);
    if (index >= 0) {
      appointments[index] = appointments[index].copyWith(status: status);
    }
  }

  @override
  Future<int> countWaiting(String date) async => appointments
      .where((a) =>
          a.date == date &&
          (a.status == 'arrived' || a.status == 'in_consult'))
      .length;

  @override
  Future<List<Appointment>> getByDate(String date) async =>
      appointments.where((a) => a.date == date).toList();

  @override
  Future<Appointment?> getById(String id) async =>
      appointments.where((a) => a.id == id).firstOrNull;

  @override
  Stream<List<Appointment>> watchByDate(String date) =>
      Stream.value(
        appointments.where((a) => a.date == date).toList(),
      );

  @override
  Future<String> add(Appointment appointment) async {
    appointments.add(appointment);
    return appointment.id;
  }

  @override
  Future<void> update(Appointment appointment) async {
    final index = appointments.indexWhere((a) => a.id == appointment.id);
    if (index >= 0) appointments[index] = appointment;
  }

  @override
  Future<void> delete(String id) async {
    appointments.removeWhere((a) => a.id == id);
  }
}

// ---------- Test fixtures ----------

const _patient = Patient(
  id: 'p1',
  fileNumber: 12,
  fullName: 'أحمد بن يوسف',
  phone: '0550123456',
  birthDate: '1990-05-12',
  allergies: 'البنسلين',
);

const _patientNoAllergy = Patient(
  id: 'p2',
  fileNumber: 13,
  fullName: 'فاطمة زهراء',
  birthDate: '2000-01-01',
);

const _settings = ClinicSettings(
  clinicName: 'عيادة الأنف والأذن والحنجرة',
  doctorName: 'محمد الطبيب',
  phone: '0550112233',
  address: 'شارع الاستقلال',
);

const _visit = Visit(
  id: 'v1',
  patientId: 'p1',
  date: '2026-12-02',
  area: 'ear',
  complaint: 'ألم في الأذن',
  diagnosis: 'التهاب الأذن الوسطى',
  treatment: 'راحة وتجنب الماء',
  prescription: 'أموكسيسيلين 500 ملغ — حبة 3 مرات يومياً\nباراسيتامول 1غ — عند الحاجة',
  notes: 'مراجعة بعد أسبوع',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('splitPrescriptionLines', () {
    test('one line per medicine, empty lines dropped, trimmed', () {
      expect(
        splitPrescriptionLines(
          'أموكسيسيلين 500 ملغ\n\n  باراسيتامول 1غ  \n',
        ),
        ['أموكسيسيلين 500 ملغ', 'باراسيتامول 1غ'],
      );
    });

    test('handles CRLF line endings', () {
      expect(
        splitPrescriptionLines('دواء أ\r\nدواء ب\r\n'),
        ['دواء أ', 'دواء ب'],
      );
    });

    test('empty prescription yields an empty list', () {
      expect(splitPrescriptionLines(''), isEmpty);
      expect(splitPrescriptionLines('   \n  \n'), isEmpty);
    });
  });

  group('prescriptionFileName', () {
    test('follows the وصفة-<fileNumber>-<date>.pdf pattern', () {
      expect(
        prescriptionFileName(12, '2026-12-02'),
        'وصفة-12-2026-12-02.pdf',
      );
    });
  });

  group('visitAreaLabel', () {
    test('maps every area code to Arabic', () {
      expect(visitAreaLabel('ear'), 'الأذن');
      expect(visitAreaLabel('nose'), 'الأنف');
      expect(visitAreaLabel('throat'), 'الحنجرة');
      expect(visitAreaLabel('general'), 'عام');
      expect(visitAreaLabel('unknown'), 'عام');
    });
  });

  group('buildPrescriptionText', () {
    test('contains patient, diagnosis and numbered medicines', () {
      final text = buildPrescriptionText(
        settings: _settings,
        patient: _patient,
        visit: _visit,
      );
      expect(text, contains('أحمد بن يوسف'));
      expect(text, contains('رقم الملف: 12'));
      expect(text, contains('التهاب الأذن الوسطى'));
      expect(text, contains('1. أموكسيسيلين 500 ملغ'));
      expect(text, contains('2. باراسيتامول 1غ'));
      expect(text, contains('تنبيه — حساسية: البنسلين'));
    });

    test('omits the allergy alert when the patient has none', () {
      final text = buildPrescriptionText(
        settings: _settings,
        patient: _patientNoAllergy,
        visit: _visit,
      );
      expect(text, isNot(contains('حساسية')));
    });
  });

  group('prescription PDF', () {
    test('buildPrescriptionPdf returns non-empty bytes starting with %PDF',
        () async {
      final bytes = await buildPrescriptionPdf(
        settings: _settings,
        patient: _patient,
        visit: _visit,
      );
      expect(bytes.isNotEmpty, isTrue);
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test('buildPrescriptionPdfBytes works with injected fonts', () async {
      final regularData =
          await rootBundle.load('assets/fonts/Amiri-Regular.ttf');
      final boldData = await rootBundle.load('assets/fonts/Amiri-Bold.ttf');
      final bytes = await buildPrescriptionPdfBytes(
        settings: _settings,
        patient: _patientNoAllergy,
        visit: _visit.copyWith(prescription: ''),
        regularFont: pw.Font.ttf(regularData),
        boldFont: pw.Font.ttf(boldData),
      );
      expect(bytes.isNotEmpty, isTrue);
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });
  });

  group('VisitFormScreen widget', () {
    Future<void> pumpForm(
      WidgetTester tester, {
      required FakeVisitsRepository visits,
      required FakePatientsRepository patients,
      required FakeAppointmentsRepository appointments,
      Visit? visit,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: VisitFormScreen(
              visit: visit,
              visitsRepository: visits,
              patientsRepository: patients,
              appointmentsRepository: appointments,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows the form fields and the default date', (tester) async {
      final visits = FakeVisitsRepository();
      await pumpForm(
        tester,
        visits: visits,
        patients: FakePatientsRepository([_patient]),
        appointments: FakeAppointmentsRepository([]),
      );

      expect(find.text('استشارة جديدة'), findsOneWidget);
      expect(find.text('الشكوى'), findsOneWidget);
      expect(find.text('التشخيص'), findsOneWidget);
      // Lower fields are built lazily by the ListView: scroll them into
      // view before asserting on them.
      await tester.scrollUntilVisible(
        find.text('الوصفة (دواء في كل سطر)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('الوصفة (دواء في كل سطر)'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('حفظ الاستشارة'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('حفظ الاستشارة'), findsOneWidget);
    });

    testWidgets('refuses to save without a patient', (tester) async {
      final visits = FakeVisitsRepository();
      await pumpForm(
        tester,
        visits: visits,
        patients: FakePatientsRepository([_patient]),
        appointments: FakeAppointmentsRepository([]),
      );

      await tester.scrollUntilVisible(find.text('حفظ الاستشارة'), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('حفظ الاستشارة'));
      // The save shows the success overlay first (auto-dismiss 1600 ms),
      // then the form pops.
      await tester.pump(const Duration(milliseconds: 2000));
      await tester.pumpAndSettle();

      expect(find.text('اختر المريض أولاً.'), findsOneWidget);
      expect(visits.visits, isEmpty);
    });

    testWidgets('picking a patient and saving stores the visit',
        (tester) async {
      final visits = FakeVisitsRepository();
      await pumpForm(
        tester,
        visits: visits,
        patients: FakePatientsRepository([_patient]),
        appointments: FakeAppointmentsRepository([]),
      );

      await tester.tap(find.text('اختيار'));
      await tester.pumpAndSettle();
      expect(find.text('أحمد بن يوسف'), findsWidgets);
      await tester.tap(find.text('أحمد بن يوسف').last);
      await tester.pumpAndSettle();

      // Allergy alert appears for this patient.
      expect(find.textContaining('حساسية: البنسلين'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'التشخيص'),
        'التهاب الأذن الوسطى',
      );
      await tester.scrollUntilVisible(
        find.widgetWithText(TextFormField, 'الوصفة (دواء في كل سطر)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'الوصفة (دواء في كل سطر)'),
        'أموكسيسيلين 500 ملغ',
      );
      await tester.scrollUntilVisible(find.text('حفظ الاستشارة'), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('حفظ الاستشارة'));
      await tester.pump(); // let the save run and the overlay appear
      // The save shows the success overlay first (auto-dismiss 1600 ms),
      // then the form pops.
      await tester.pump(const Duration(milliseconds: 2000));
      await tester.pumpAndSettle();

      expect(visits.visits, hasLength(1));
      expect(visits.visits.first.patientId, 'p1');
      expect(visits.visits.first.diagnosis, 'التهاب الأذن الوسطى');
      // The form popped after a successful save.
      expect(find.text('استشارة جديدة'), findsNothing);
    });

    testWidgets('saving with a linked appointment marks it done',
        (tester) async {
      final visits = FakeVisitsRepository();
      final appointments = FakeAppointmentsRepository([
        Appointment(
          id: 'a1',
          patientId: 'p1',
          date: todayString(),
          time: '10:00',
          reason: 'فحص الأذن',
          status: 'arrived',
        ),
      ]);
      await pumpForm(
        tester,
        visits: visits,
        patients: FakePatientsRepository([_patient]),
        appointments: appointments,
      );

      await tester.tap(find.text('اختيار'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('أحمد بن يوسف').last);
      await tester.pumpAndSettle();

      // The today's appointment is offered for linking: open the dropdown
      // menu (its items are only built while the menu is open).
      await tester.tap(find.text('ربط بموعد (اختياري)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('10:00'), findsOneWidget);
      await tester.tap(find.textContaining('10:00'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('حفظ الاستشارة'), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('حفظ الاستشارة'));
      await tester.pumpAndSettle();

      expect(visits.visits, hasLength(1));
      expect(visits.visits.first.appointmentId, 'a1');
      expect(appointments.appointments.first.status, 'done');
    });

    testWidgets('edit mode keeps a linked appointment visible',
        (tester) async {
      final visits = FakeVisitsRepository();
      final appointments = FakeAppointmentsRepository([
        const Appointment(
          id: 'a1',
          patientId: 'p1',
          date: '2026-12-02',
          time: '10:00',
          reason: 'فحص الأذن',
          status: 'done',
        ),
      ]);
      await pumpForm(
        tester,
        visits: visits,
        patients: FakePatientsRepository([_patient]),
        appointments: appointments,
        visit: _visit.copyWith(appointmentId: 'a1'),
      );

      expect(find.text('تعديل الاستشارة'), findsOneWidget);
      // The done appointment is kept visible because it is the linked one.
      expect(find.textContaining('10:00'), findsOneWidget);
    });

    testWidgets('edit mode pre-fills the existing visit', (tester) async {
      final visits = FakeVisitsRepository([_visit]);
      await pumpForm(
        tester,
        visits: visits,
        patients: FakePatientsRepository([_patient]),
        appointments: FakeAppointmentsRepository([]),
        visit: _visit,
      );

      expect(find.text('تعديل الاستشارة'), findsOneWidget);
      expect(find.text('التهاب الأذن الوسطى'), findsOneWidget);
      // Checked before scrolling: the ListView disposes off-screen tiles.
      // The subtitle is 'name — ملف رقم N', so match by containment.
      expect(find.textContaining('أحمد بن يوسف'), findsOneWidget);
      // The prescription hint text also contains 'أموكسيسيلين', so assert
      // on the field's controller value instead of a text finder.
      await tester.scrollUntilVisible(
        find.widgetWithText(TextFormField, 'الوصفة (دواء في كل سطر)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      final prescriptionField = tester.widget<TextFormField>(
        find.widgetWithText(TextFormField, 'الوصفة (دواء في كل سطر)'),
      );
      expect(prescriptionField.controller?.text, contains('أموكسيسيلين'));
    });
  });
}
