import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/clinic_settings.dart';
import 'base_repository.dart';

abstract class SettingsRepository {
  Future<ClinicSettings> get();
  Stream<ClinicSettings> watch();
  Future<void> save(ClinicSettings settings);
}

class FirestoreSettingsRepository extends BaseRepository
    implements SettingsRepository {
  const FirestoreSettingsRepository({FirebaseFirestore? firestore}) : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> get _doc =>
      _firestore.collection('settings').doc('clinic');

  @override
  Future<ClinicSettings> get() async {
    ensureAvailable();
    final doc = await _doc.get();
    if (!doc.exists || doc.data() == null) {
      return const ClinicSettings();
    }
    return ClinicSettings.fromMap(doc.data()!);
  }

  @override
  Stream<ClinicSettings> watch() {
    ensureAvailable();
    return _doc.snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) {
        return const ClinicSettings();
      }
      return ClinicSettings.fromMap(doc.data()!);
    });
  }

  @override
  Future<void> save(ClinicSettings settings) async {
    ensureAvailable();
    await _doc.set(settings.toMap(), SetOptions(merge: true));
  }
}
