import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/visit.dart';
import 'base_repository.dart';

abstract class VisitsRepository {
  Stream<List<Visit>> watchAll();
  Future<List<Visit>> getAll();
  Stream<List<Visit>> watchByPatient(String patientId);
  Future<List<Visit>> getByPatient(String patientId);
  Future<List<Visit>> getByDateRange(String fromDate, String toDate);
  Future<List<Visit>> getByDate(String date);
  Future<Visit?> getById(String id);
  Future<String> add(Visit visit);
  Future<void> update(Visit visit);
  Future<void> delete(String id);

  /// Writes the record under the given document id (used by backup
  /// restore to preserve the original ids and therefore cross-collection
  /// references).
  Future<void> setWithId(String id, Visit visit);
}

class FirestoreVisitsRepository extends BaseRepository
    implements VisitsRepository {
  const FirestoreVisitsRepository({FirebaseFirestore? firestore}) : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _col =>
      _firestore.collection('visits');

  Visit _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      Visit.fromMap(doc.data() ?? {}, doc.id);

  /// In-memory ordering (newest first). Firestore queries in this app stay
  /// single-field so no composite index is ever required; ordering is done
  /// here, in memory. Dates are `YYYY-MM-DD`, so plain string comparison
  /// orders them chronologically.
  static int compareByDateDesc(Visit a, Visit b) =>
      b.date.compareTo(a.date);

  @override
  Stream<List<Visit>> watchAll() {
    ensureAvailable();
    return _col
        .orderBy('date', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(_fromDoc).toList());
  }

  @override
  Future<List<Visit>> getAll() async {
    ensureAvailable();
    final snap = await _col.orderBy('date', descending: true).get();
    return snap.docs.map(_fromDoc).toList();
  }

  @override
  Stream<List<Visit>> watchByPatient(String patientId) {
    ensureAvailable();
    // Single-field query only (where on 'patientId'); newest first in
    // memory so no composite Firestore index is required.
    return _col.where('patientId', isEqualTo: patientId).snapshots().map(
      (snap) {
        final list = snap.docs.map(_fromDoc).toList()
          ..sort(compareByDateDesc);
        return list;
      },
    );
  }

  @override
  Future<List<Visit>> getByPatient(String patientId) async {
    ensureAvailable();
    // Single-field query only (where on 'patientId'); newest first in
    // memory so no composite Firestore index is required.
    final snap =
        await _col.where('patientId', isEqualTo: patientId).get();
    final list = snap.docs.map(_fromDoc).toList()
      ..sort(compareByDateDesc);
    return list;
  }

  @override
  Future<List<Visit>> getByDateRange(String fromDate, String toDate) async {
    ensureAvailable();
    // Range filter + orderBy on the SAME field ('date'): no composite
    // index is required, so this query stays as it is.
    final snap = await _col
        .where('date', isGreaterThanOrEqualTo: fromDate)
        .where('date', isLessThanOrEqualTo: toDate)
        .orderBy('date')
        .get();
    return snap.docs.map(_fromDoc).toList();
  }

  @override
  Future<List<Visit>> getByDate(String date) async {
    ensureAvailable();
    final snap = await _col.where('date', isEqualTo: date).get();
    return snap.docs.map(_fromDoc).toList();
  }

  @override
  Future<Visit?> getById(String id) async {
    ensureAvailable();
    final doc = await _col.doc(id).get();
    if (!doc.exists) return null;
    return _fromDoc(doc);
  }

  @override
  Future<String> add(Visit visit) async {
    ensureAvailable();
    final ref = await _col.add(visit.toMap());
    return ref.id;
  }

  @override
  Future<void> update(Visit visit) async {
    ensureAvailable();
    await _col.doc(visit.id).update(visit.toMap());
  }

  @override
  Future<void> delete(String id) async {
    ensureAvailable();
    await _col.doc(id).delete();
  }

  @override
  Future<void> setWithId(String id, Visit visit) async {
    ensureAvailable();
    await _col.doc(id).set(visit.toMap());
  }
}
