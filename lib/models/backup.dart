import 'appointment.dart';
import 'attachment.dart';
import 'clinic_settings.dart';
import 'inventory_item.dart';
import 'patient.dart';
import 'payment.dart';
import 'service.dart';
import 'visit.dart';

/// Backup JSON format (shared with the web dashboard).
///
/// Top-level keys (all arrays except `settings`, which is a single object):
/// `patients`, `services`, `appointments`, `visits`, `payments`,
/// `inventory`, `attachments`, `settings`.
///
/// Dashboard backup ids are ints: on import, a dashboard `id` maps to the
/// patient's [Patient.fileNumber] (and is dropped for other collections,
/// where a new Firestore document id is generated).
class ClinicBackup {
  const ClinicBackup({
    this.patients = const [],
    this.services = const [],
    this.appointments = const [],
    this.visits = const [],
    this.payments = const [],
    this.inventory = const [],
    this.attachments = const [],
    this.settings,
  });

  final List<Patient> patients;
  final List<Service> services;
  final List<Appointment> appointments;
  final List<Visit> visits;
  final List<Payment> payments;
  final List<InventoryItem> inventory;
  final List<Attachment> attachments;
  final ClinicSettings? settings;

  static const List<String> topLevelKeys = [
    'patients',
    'services',
    'appointments',
    'visits',
    'payments',
    'inventory',
    'attachments',
    'settings',
  ];

  Map<String, dynamic> toJson() {
    return {
      'patients': patients.map((e) => e.toJson()).toList(),
      'services': services.map((e) => e.toJson()).toList(),
      'appointments': appointments.map((e) => e.toJson()).toList(),
      'visits': visits.map((e) => e.toJson()).toList(),
      'payments': payments.map((e) => e.toJson()).toList(),
      'inventory': inventory.map((e) => e.toJson()).toList(),
      'attachments': attachments.map((e) => e.toJson()).toList(),
      'settings': settings?.toJson(),
    };
  }

  /// Parses a backup produced by the web dashboard or by [toJson].
  ///
  /// Dashboard patient entries carry an integer `id`: it becomes
  /// [Patient.fileNumber] and the Firestore doc id is left empty (a new one
  /// is generated on import).
  factory ClinicBackup.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> listOf(String key) {
      final raw = json[key];
      if (raw is! List) return const [];
      return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }

    T docId<T>(Map<String, dynamic> map, T Function(Map<String, dynamic>, String) build) {
      final id = map['id'];
      return build(map, id is String ? id : '');
    }

    // Dashboard backups store cross-collection references as ints
    // (e.g. a visit's patientId); this app's models expect strings.
    void normalizeRefs(Map<String, dynamic> m) {
      for (final key in ['patientId', 'serviceId', 'appointmentId', 'visitId']) {
        final value = m[key];
        if (value is int) m[key] = value.toString();
      }
    }

    return ClinicBackup(
      patients: listOf('patients').map((m) {
        // Dashboard backup: integer id -> fileNumber.
        if (m['id'] is int && m['fileNumber'] == null) {
          m['fileNumber'] = m['id'];
        }
        return docId(m, Patient.fromMap);
      }).toList(),
      services: listOf('services').map((m) => docId(m, Service.fromMap)).toList(),
      appointments: listOf('appointments').map((m) {
        normalizeRefs(m);
        return docId(m, Appointment.fromMap);
      }).toList(),
      visits: listOf('visits').map((m) {
        normalizeRefs(m);
        return docId(m, Visit.fromMap);
      }).toList(),
      payments: listOf('payments').map((m) {
        normalizeRefs(m);
        return docId(m, Payment.fromMap);
      }).toList(),
      inventory:
          listOf('inventory').map((m) => docId(m, InventoryItem.fromMap)).toList(),
      attachments: listOf('attachments').map((m) {
        normalizeRefs(m);
        return docId(m, Attachment.fromMap);
      }).toList(),
      settings: json['settings'] is Map
          ? ClinicSettings.fromMap(Map<String, dynamic>.from(json['settings'] as Map))
          : null,
    );
  }
}
