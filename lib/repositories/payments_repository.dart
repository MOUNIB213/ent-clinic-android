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
    final snap = await _col
        .where('patientId', isEqualTo: patientId)
        .orderBy('date', descending: true)
        .get();
    return snap.docs.map(_fromDoc).toList();
  }

  @override
  Future<List<Payment>> getByService(String serviceId) async {
    ensureAvailable();
    final snap = await _col
        .where('serviceId', isEqualTo: serviceId)
        .orderBy('date', descending: true)
        .get();
    return snap.docs.map(_fromDoc).toList();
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
