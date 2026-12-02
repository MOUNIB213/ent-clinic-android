import 'dart:convert';

import '../../models/backup.dart';
import '../../repositories/repositories.dart';

/// Thrown when a backup file fails validation, with an Arabic message safe
/// to show directly to the user.
class BackupValidationException implements Exception {
  BackupValidationException(this.message);

  final String message;

  @override
  String toString() => 'BackupValidationException: $message';
}

/// Exports the whole clinic database to one JSON object and restores it.
///
/// The JSON schema is the web dashboard's backup format: top-level keys
/// `patients`, `services`, `appointments`, `visits`, `payments`,
/// `inventory`, `attachments`, `settings`, plus `version` (currently 1)
/// and `exportedAt`.
///
/// Attachment entries carry metadata + `storagePath` / `downloadUrl` only —
/// the files themselves stay in Firebase Storage and are NOT included in
/// the JSON. A restore therefore re-links the metadata; it does not copy
/// the files. This is stated in the UI as well.
class BackupService {
  BackupService({
    required PatientsRepository patients,
    required ServicesRepository services,
    required AppointmentsRepository appointments,
    required VisitsRepository visits,
    required PaymentsRepository payments,
    required InventoryRepository inventory,
    required AttachmentsRepository attachments,
    required SettingsRepository settings,
  })  : _patients = patients,
        _services = services,
        _appointments = appointments,
        _visits = visits,
        _payments = payments,
        _inventory = inventory,
        _attachments = attachments,
        _settings = settings;

  final PatientsRepository _patients;
  final ServicesRepository _services;
  final AppointmentsRepository _appointments;
  final VisitsRepository _visits;
  final PaymentsRepository _payments;
  final InventoryRepository _inventory;
  final AttachmentsRepository _attachments;
  final SettingsRepository _settings;

  static const int currentVersion = 1;

  /// Builds the export JSON object for [backup] (pure, unit-testable).
  static Map<String, dynamic> buildExportJson(
    ClinicBackup backup, {
    DateTime? now,
  }) {
    return {
      'version': currentVersion,
      'exportedAt': (now ?? DateTime.now()).toIso8601String(),
      ...backup.toJson(),
    };
  }

  /// Validates a decoded backup JSON object and parses it.
  ///
  /// Throws [BackupValidationException] (Arabic message) when the version
  /// is not 1, a top-level key is missing, or a list is not a list.
  static ClinicBackup validateAndParse(Map<String, dynamic> json) {
    final version = json['version'];
    if (version != currentVersion) {
      throw BackupValidationException(
        'إصدار النسخة الاحتياطية غير مدعوم (الإصدار: ${version ?? 'غير معروف'}). '
        'هذا التطبيق يستورد فقط نسخ الإصدار $currentVersion.',
      );
    }
    final missing = <String>[];
    for (final key in ClinicBackup.topLevelKeys) {
      if (!json.containsKey(key)) missing.add(key);
    }
    if (missing.isNotEmpty) {
      throw BackupValidationException(
        'ملف النسخة الاحتياطية ناقص: الحقول التالية مفقودة: ${missing.join('، ')}.',
      );
    }
    for (final key in ClinicBackup.topLevelKeys) {
      if (key == 'settings') continue;
      if (json[key] is! List) {
        throw BackupValidationException(
          'ملف النسخة الاحتياطية غير صالح: الحقل "$key" يجب أن يكون قائمة.',
        );
      }
    }
    if (json['settings'] != null && json['settings'] is! Map) {
      throw BackupValidationException(
        'ملف النسخة الاحتياطية غير صالح: الحقل "settings" يجب أن يكون كائناً.',
      );
    }
    return ClinicBackup.fromJson(json);
  }

  /// Gathers every collection + settings and returns the export JSON text.
  Future<String> exportJson() async {
    final backup = ClinicBackup(
      patients: await _patients.getAll(),
      services: await _services.getAll(),
      appointments: await _appointments.getAll(),
      visits: await _visits.getAll(),
      payments: await _payments.getAll(),
      inventory: await _inventory.getAll(),
      attachments: await _attachments.getAll(),
      settings: await _settings.get(),
    );
    return jsonEncode(buildExportJson(backup));
  }

  /// Restores [backup] (already validated) by WIPING every collection and
  /// then writing the backup contents.
  ///
  /// Records that carry their original Firestore document id are written
  /// back under that id (via `setWithId`) so cross-collection references
  /// (e.g. an appointment's `patientId`) keep working. Dashboard records
  /// with integer ids get fresh document ids; a patient's integer id is
  /// preserved as its `fileNumber` (see [ClinicBackup.fromJson]).
  /// Settings from the backup replace the current settings; when the
  /// backup has no settings, the current settings are kept untouched.
  Future<void> restore(ClinicBackup backup) async {
    await _replaceAll(
      getAll: _patients.getAll,
      delete: _patients.delete,
      write: (p) => p.id.isEmpty
          ? _patients.add(p)
          : _patients.setWithId(p.id, p),
      items: backup.patients,
    );
    await _replaceAll(
      getAll: _services.getAll,
      delete: _services.delete,
      write: (s) =>
          s.id.isEmpty ? _services.add(s) : _services.setWithId(s.id, s),
      items: backup.services,
    );
    await _replaceAll(
      getAll: _appointments.getAll,
      delete: _appointments.delete,
      write: (a) => a.id.isEmpty
          ? _appointments.add(a)
          : _appointments.setWithId(a.id, a),
      items: backup.appointments,
    );
    await _replaceAll(
      getAll: _visits.getAll,
      delete: _visits.delete,
      write: (v) =>
          v.id.isEmpty ? _visits.add(v) : _visits.setWithId(v.id, v),
      items: backup.visits,
    );
    await _replaceAll(
      getAll: _payments.getAll,
      delete: _payments.delete,
      write: (p) =>
          p.id.isEmpty ? _payments.add(p) : _payments.setWithId(p.id, p),
      items: backup.payments,
    );
    await _replaceAll(
      getAll: _inventory.getAll,
      delete: _inventory.delete,
      write: (i) =>
          i.id.isEmpty ? _inventory.add(i) : _inventory.setWithId(i.id, i),
      items: backup.inventory,
    );
    await _replaceAll(
      getAll: _attachments.getAll,
      delete: _attachments.delete,
      write: (a) => a.id.isEmpty
          ? _attachments.add(a)
          : _attachments.setWithId(a.id, a),
      items: backup.attachments,
    );
    if (backup.settings != null) {
      await _settings.save(backup.settings!);
    }
  }

  /// Deletes every existing document of one collection, then writes [items].
  static Future<void> _replaceAll<T>({
    required Future<List<T>> Function() getAll,
    required Future<void> Function(String id) delete,
    required Future<dynamic> Function(T item) write,
    required List<T> items,
  }) async {
    final existing = await getAll();
    for (final item in existing) {
      final id = (item as dynamic).id as String;
      await delete(id);
    }
    for (final item in items) {
      await write(item);
    }
  }
}
