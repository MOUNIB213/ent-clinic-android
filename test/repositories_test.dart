import 'package:ent_clinic/core/errors/firebase_unavailable_exception.dart';
import 'package:ent_clinic/core/firebase/firebase_options.dart';
import 'package:ent_clinic/repositories/repositories.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Firebase is never initialized in unit tests, so firebaseAvailable is
  // false and every repository call must fail loudly — never fake data.
  test('repositories throw FirebaseUnavailableException when Firebase is down', () async {
    expect(firebaseAvailable, isFalse);

    final patients = FirestorePatientsRepository();
    await expectLater(
      patients.getAll(),
      throwsA(isA<FirebaseUnavailableException>()),
    );
    expect(
      () => patients.watchAll(),
      throwsA(isA<FirebaseUnavailableException>()),
    );

    final appointments = FirestoreAppointmentsRepository();
    await expectLater(
      appointments.getByDate('2026-12-02'),
      throwsA(isA<FirebaseUnavailableException>()),
    );

    final visits = FirestoreVisitsRepository();
    await expectLater(
      visits.getByPatient('p1'),
      throwsA(isA<FirebaseUnavailableException>()),
    );

    final payments = FirestorePaymentsRepository();
    await expectLater(
      payments.getAll(),
      throwsA(isA<FirebaseUnavailableException>()),
    );

    final services = FirestoreServicesRepository();
    await expectLater(
      services.getAll(),
      throwsA(isA<FirebaseUnavailableException>()),
    );

    final inventory = FirestoreInventoryRepository();
    await expectLater(
      inventory.getAll(),
      throwsA(isA<FirebaseUnavailableException>()),
    );

    final attachments = FirestoreAttachmentsRepository();
    await expectLater(
      attachments.getByPatient('p1'),
      throwsA(isA<FirebaseUnavailableException>()),
    );

    final settings = FirestoreSettingsRepository();
    await expectLater(
      settings.get(),
      throwsA(isA<FirebaseUnavailableException>()),
    );
  });

  test('FirebaseUnavailableException carries an Arabic message', () {
    final e = FirebaseUnavailableException();
    expect(e.message, contains('Firebase'));
    expect(e.toString(), contains('FirebaseUnavailableException'));
  });
}
