import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/payment.dart';
import 'base_repository.dart';

abstract class PaymentsRepository {
  Stream<List<Payment>> watchAll();
  Future<List<Payment>> getAll();
  Future<List<Payment>> getByDateRange(String fromDate, String toDate);
  Future<List<Payment>> getByPatient(String patientId);
  Future<List<Payment>> getByService(String serviceId);
  Future<Payment?> getById(String id);
  Future<String> add(Payment payment);
  Future<void> update(Payment payment);
  Future<void> delete(String id);

  /// Writes the record under the given document id (used by backup
  /// restore to preserve the original ids and therefore cross-collection
  /// references).
  Future<void> setWithId(String id, Payment payment);
}

class FirestorePaymentsRepository extends BaseRepository
    implements PaymentsRepository {
  FirestorePaymentsRepository({FirebaseFirestore? firestore}) : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _col =>
      _firestore.collection('payments');

  Payment _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      Payment.fromMap(doc.data() ?? {}, doc.id);

  /// In-memory ordering (newest first). Firestore queries in this app stay
  /// single-field so no composite index is ever required; ordering is done
  /// here, in memory. Dates are `YYYY-MM-DD`, so plain string comparison
  /// orders them chronologically.
  static int compareByDateDesc(Payment a, Payment b) =>
      b.date.compareTo(a.date);

  @override
  Stream<List<Payment>> watchAll() {
    ensureAvailable();
    return _col.orderBy('date', descending: true).snapshots().map(
          (snap) => snap.docs.map(_fromDoc).toList(),
        );
  }

  @override
  Future<List<Payment>> getAll() async {
    ensureAvailable();
    final snap = await _col.orderBy('date', descending: true).get();
    return snap.docs.map(_fromDoc).toList();
  }

  @override
  Future<List<Payment>> getByDateRange(String fromDate, String toDate) async {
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
  Future<List<Payment>> getByPatient(String patientId) async {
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
  Future<List<Payment>> getByService(String serviceId) async {
    ensureAvailable();
    // Single-field query only (where on 'serviceId'); newest first in
    // memory so no composite Firestore index is required.
    final snap =
        await _col.where('serviceId', isEqualTo: serviceId).get();
    final list = snap.docs.map(_fromDoc).toList()
      ..sort(compareByDateDesc);
    return list;
  }

  @override
  Future<Payment?> getById(String id) async {
    ensureAvailable();
    final doc = await _col.doc(id).get();
    if (!doc.exists) return null;
    return _fromDoc(doc);
  }

  @override
  Future<String> add(Payment payment) async {
    ensureAvailable();
    final ref = await _col.add(payment.toMap());
    return ref.id;
  }

  @override
  Future<void> update(Payment payment) async {
    ensureAvailable();
    await _col.doc(payment.id).update(payment.toMap());
  }

  @override
  Future<void> delete(String id) async {
    ensureAvailable();
    await _col.doc(id).delete();
  }

  @override
  Future<void> setWithId(String id, Payment payment) async {
    ensureAvailable();
    await _col.doc(id).set(payment.toMap());
  }
}
