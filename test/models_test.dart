import 'package:ent_clinic/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Patient', () {
    test('toMap/fromMap round-trip keeps every field', () {
      const patient = Patient(
        id: 'abc123',
        fileNumber: 42,
        fullName: 'أحمد بن يوسف',
        phone: '0550123456',
        birthDate: '1990-05-12',
        bloodType: 'O+',
        gender: 'male',
        allergies: 'البنسلين',
        address: 'الجزائر العاصمة',
        chronicNotes: 'ضغط الدم',
      );
      final restored = Patient.fromMap(patient.toMap(), patient.id);
      expect(restored.id, 'abc123');
      expect(restored.fileNumber, 42);
      expect(restored.fullName, 'أحمد بن يوسف');
      expect(restored.phone, '0550123456');
      expect(restored.birthDate, '1990-05-12');
      expect(restored.bloodType, 'O+');
      expect(restored.gender, 'male');
      expect(restored.allergies, 'البنسلين');
      expect(restored.address, 'الجزائر العاصمة');
      expect(restored.chronicNotes, 'ضغط الدم');
    });

    test('fromJson/toJson round-trip includes the id', () {
      const patient = Patient(
        id: 'p1',
        fileNumber: 7,
        fullName: 'فاطمة زروقي',
      );
      final restored = Patient.fromJson(patient.toJson());
      expect(restored.id, 'p1');
      expect(restored.fileNumber, 7);
      expect(restored.fullName, 'فاطمة زروقي');
      expect(restored.phone, '');
      expect(restored.birthDate, '');
    });

    test('missing fields fall back to safe defaults', () {
      final patient = Patient.fromMap({}, 'x');
      expect(patient.fileNumber, 0);
      expect(patient.fullName, '');
      expect(patient.gender, 'male');
    });
  });

  group('Appointment', () {
    test('round-trip keeps status and nullable serviceId', () {
      const appt = Appointment(
        id: 'a1',
        patientId: 'p1',
        date: '2026-12-03',
        time: '09:30',
        reason: 'ألم في الأذن',
        serviceId: 's1',
        status: 'arrived',
      );
      final restored = Appointment.fromMap(appt.toMap(), 'a1');
      expect(restored.status, 'arrived');
      expect(restored.serviceId, 's1');
      expect(restored.time, '09:30');

      const noService = Appointment(
        id: 'a2',
        patientId: 'p1',
        date: '2026-12-03',
        time: '10:00',
      );
      final restored2 = Appointment.fromMap(noService.toMap(), 'a2');
      expect(restored2.serviceId, isNull);
      expect(restored2.status, 'booked');
    });
  });

  group('Visit', () {
    test('round-trip keeps area and nullable appointmentId', () {
      const visit = Visit(
        id: 'v1',
        patientId: 'p1',
        date: '2026-12-03',
        area: 'ear',
        complaint: 'طنين',
        diagnosis: 'التهاب الأذن الوسطى',
        treatment: 'قطرات',
        prescription: 'أموكسيسيلين',
        notes: 'مراجعة بعد أسبوع',
        appointmentId: 'a1',
      );
      final restored = Visit.fromMap(visit.toMap(), 'v1');
      expect(restored.area, 'ear');
      expect(restored.diagnosis, 'التهاب الأذن الوسطى');
      expect(restored.appointmentId, 'a1');
    });
  });

  group('Payment', () {
    test('round-trip keeps num amount and method', () {
      const payment = Payment(
        id: 'pay1',
        amount: 1500,
        date: '2026-12-03',
        method: 'cash',
        note: 'استشارة',
        patientId: 'p1',
        serviceId: 's1',
      );
      final restored = Payment.fromMap(payment.toMap(), 'pay1');
      expect(restored.amount, 1500);
      expect(restored.method, 'cash');

      // A double amount survives too.
      final restoredDouble = Payment.fromMap({'amount': 2500.5, 'date': '2026-12-03'}, 'pay2');
      expect(restoredDouble.amount, 2500.5);
    });
  });

  group('Service', () {
    test('default durationMin is 20', () {
      final service = Service.fromMap({'name': 'استشارة', 'price': 2000}, 's1');
      expect(service.durationMin, 20);
      expect(service.price, 2000);

      const custom = Service(id: 's2', name: 'تنظيف', price: 1000, durationMin: 30);
      expect(Service.fromMap(custom.toMap(), 's2').durationMin, 30);
    });
  });

  group('InventoryItem', () {
    test('isLowStock is true at or below minQuantity', () {
      const low = InventoryItem(
        id: 'i1',
        name: 'قطرات',
        quantity: 2,
        minQuantity: 5,
      );
      expect(low.isLowStock, isTrue);
      const ok = InventoryItem(
        id: 'i2',
        name: 'قفازات',
        quantity: 10,
        minQuantity: 5,
      );
      expect(ok.isLowStock, isFalse);
      final restored = InventoryItem.fromMap(low.toMap(), 'i1');
      expect(restored.category, 'supply');
      expect(restored.expiryDate, '');
    });
  });

  group('Attachment', () {
    test('round-trip keeps storage path and size', () {
      const att = Attachment(
        id: 'at1',
        patientId: 'p1',
        visitId: 'v1',
        fileName: 'scan.jpg',
        mimeType: 'image/jpeg',
        storagePath: 'attachments/p1/scan.jpg',
        downloadUrl: 'https://example.com/scan.jpg',
        sizeBytes: 123456,
        createdAt: '2026-12-03T10:00:00.000',
      );
      final restored = Attachment.fromMap(att.toMap(), 'at1');
      expect(restored.storagePath, 'attachments/p1/scan.jpg');
      expect(restored.sizeBytes, 123456);
      expect(restored.visitId, 'v1');
    });
  });

  group('ClinicSettings', () {
    test('defaults: currency د.ج, firebaseConfigured false', () {
      const settings = ClinicSettings();
      expect(settings.currency, 'د.ج');
      expect(settings.firebaseConfigured, isFalse);
      expect(settings.telegramBotToken, '');

      final restored = ClinicSettings.fromMap(settings.toMap());
      expect(restored.currency, 'د.ج');
      expect(restored.workStart, '08:00');
      expect(restored.workEnd, '17:00');
    });
  });

  group('ClinicBackup', () {
    test('top-level keys are exactly the dashboard format', () {
      expect(
        ClinicBackup.topLevelKeys,
        ['patients', 'services', 'appointments', 'visits', 'payments', 'inventory', 'attachments', 'settings'],
      );
      const backup = ClinicBackup(
        patients: [Patient(id: 'p1', fileNumber: 1, fullName: 'أحمد')],
        settings: ClinicSettings(clinicName: 'عيادتي'),
      );
      final json = backup.toJson();
      expect(json.keys.toSet(), ClinicBackup.topLevelKeys.toSet());
      expect((json['patients'] as List).length, 1);
    });

    test('dashboard integer patient id maps to fileNumber on import', () {
      final backup = ClinicBackup.fromJson({
        'patients': [
          {'id': 12, 'fullName': 'أحمد', 'phone': '0550123456'},
        ],
        'services': [],
        'appointments': [],
        'visits': [],
        'payments': [],
        'inventory': [],
        'attachments': [],
        'settings': {'clinicName': 'عيادتي'},
      });
      expect(backup.patients.length, 1);
      expect(backup.patients.first.fileNumber, 12);
      expect(backup.patients.first.id, '');
      expect(backup.patients.first.fullName, 'أحمد');
      expect(backup.settings?.clinicName, 'عيادتي');
    });
  });
}
