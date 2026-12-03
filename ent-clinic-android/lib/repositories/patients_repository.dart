import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/patient.dart';
import 'base_repository.dart';

abstract class PatientsRepository {
  Stream<List<Patient>> watchAll();
  Future<List<Patient>> getAll();
  Future<Patient?> getById(String id);
  Future<Patient?> getByFileNumber(int fileNumber);

  /// Next free file number: (max existing fileNumber + 1), starting at 1
  /// when the collection is empty.
  Future<int> getNextFileNumber();

  /// How many linked records (appointments / visits / payments) a patient
  /// has. Shown in the delete warning so the user knows what a
  /// cascade-delete will remove.
  Future<PatientRecordCounts> countLinkedRecords(String patientId);

  Future<String> add(Patient patient);
  Future<void> update(Patient patient);
  Future<void> delete(String id);

  /// Writes [patient] under the given document id (used by backup restore
  /// to preserve the original ids and therefore cross-collection references).
  Future<void> setWithId(String id, Patient patient);

  /// Deletes the patient document AND every linked appointment, visit and
  /// payment for that patient.
  ///
  /// Deletion policy (W3 decision, documented here on purpose): cascade
  /// delete with an explicit warning dialog showing the linked-record
  /// counts, instead of refusing the delete. A clinic must be able to
  /// remove an erroneously created file; the warning dialog (see
  /// PatientsScreen) makes the data loss explicit and requires a second
  /// confirmation. The UI must always call [countLinkedRecords] first and
  /// show the counts before calling this.
  Future<void> deleteCascade(String patientId);
}

/// Counts of records linked to one patient (for the delete warning).
class PatientRecordCounts {
  const PatientRecordCounts({
    this.appointments = 0,
    this.visits = 0,
    this.payments = 0,
  });

  final int appointments;
  final int visits;
  final int payments;

  int get total => appointments + visits + payments;
}

class FirestorePatientsRepository extends BaseRepository
    implements PatientsRepository {
  const FirestorePatientsRepository({FirebaseFirestore? firestore}) : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _col =>
      _firestore.collection('patients');

  Patient _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      Patient.fromMap(doc.data() ?? {}, doc.id);

  @override
  Stream<List<Patient>> watchAll() {
    ensureAvailable();
    return _col.orderBy('fileNumber').snapshots().map(
          (snap) => snap.docs.map(_fromDoc).toList(),
        );
  }

  @override
  Future<List<Patient>> getAll() async {
    ensureAvailable();
    final snap = await _col.orderBy('fileNumber').get();
    return snap.docs.map(_fromDoc).toList();
  }

  @override
  Future<Patient?> getById(String id) async {
    ensureAvailable();
    final doc = await _col.doc(id).get();
    if (!doc.exists) return null;
    return _fromDoc(doc);
  }

  @override
  Future<Patient?> getByFileNumber(int fileNumber) async {
    ensureAvailable();
    final snap =
        await _col.where('fileNumber', isEqualTo: fileNumber).limit(1).get();
    if (snap.docs.isEmpty) return null;
    return _fromDoc(snap.docs.first);
  }

  @override
  Future<int> getNextFileNumber() async {
    ensureAvailable();
    final snap = await _col
        .orderBy('fileNumber', descending: true)
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return 1;
    final max = (snap.docs.first.data()['fileNumber'] as num?)?.toInt() ?? 0;
    return max + 1;
  }

  @override
  Future<PatientRecordCounts> countLinkedRecords(String patientId) async {
    ensureAvailable();
    final results = await Future.wait([
      _firestore
          .collection('appointments')
          .where('patientId', isEqualTo: patientId)
          .count()
          .get(),
      _firestore
          .collection('visits')
          .where('patientId', isEqualTo: patientId)
          .count()
          .get(),
      _firestore
          .collection('payments')
          .where('patientId', isEqualTo: patientId)
          .count()
          .get(),
    ]);
    return PatientRecordCounts(
      appointments: results[0].count ?? 0,
      visits: results[1].count ?? 0,
      payments: results[2].count ?? 0,
    );
  }

  @override
  Future<void> deleteCascade(String patientId) async {
    ensureAvailable();
    final batch = _firestore.batch();
    for (final collection in ['appointments', 'visits', 'payments']) {
      final snap = await _firestore
          .collection(collection)
          .where('patientId', isEqualTo: patientId)
          .get();
      for (final doc in snap.docs) {
        batch.delete(doc.reference);
      }
    }
    batch.delete(_col.doc(patientId));
    await batch.commit();
  }

  @override
  Future<String> add(Patient patient) async {
    ensureAvailable();
    // Stamp the creation time when the caller did not provide one, so the
    // monthly report can count new patients per month.
    final toSave = patient.createdAt.isEmpty
        ? patient.copyWith(createdAt: DateTime.now().toIso8601String())
        : patient;
    final ref = await _col.add(toSave.toMap());
    return ref.id;
  }

  @override
  Future<void> setWithId(String id, Patient patient) async {
    ensureAvailable();
    final toSave = patient.createdAt.isEmpty
        ? patient.copyWith(createdAt: DateTime.now().toIso8601String())
        : patient;
    await _col.doc(id).set(toSave.toMap());
  }

  @override
  Future<void> update(Patient patient) async {
    ensureAvailable();
    await _col.doc(patient.id).update(patient.toMap());
  }

  @override
  Future<void> delete(String id) async {
    ensureAvailable();
    await _col.doc(id).delete();
  }
}
