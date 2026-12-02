import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/appointment.dart';
import 'base_repository.dart';

abstract class AppointmentsRepository {
  Stream<List<Appointment>> watchByDate(String date);
  Future<List<Appointment>> getAll();
  Future<List<Appointment>> getByDate(String date);
  Future<List<Appointment>> getByDateRange(String fromDate, String toDate);
  Future<List<Appointment>> getByPatient(String patientId);
  Future<List<Appointment>> getByService(String serviceId);

  /// Live stream of one patient's appointments (newest first), used by the
  /// patient file screen.
  Stream<List<Appointment>> watchByPatient(String patientId);

  Future<Appointment?> getById(String id);
  Future<String> add(Appointment appointment);
  Future<void> update(Appointment appointment);
  Future<void> delete(String id);

  /// Writes the record under the given document id (used by backup
  /// restore to preserve the original ids and therefore cross-collection
  /// references).
  Future<void> setWithId(String id, Appointment appointment);

  /// Persists a status change for one appointment. This is the method the
  /// visits feature calls when a consultation finishes (sets the linked
  /// appointment to 'done'); the appointments UI also uses it for its
  /// status-flow buttons.
  Future<void> setStatus(String id, String status);

  /// Number of appointments on [date] with status 'arrived' or
  /// 'in_consult' — i.e. patients currently waiting. Reused by the
  /// overview screen's waiting indicator.
  Future<int> countWaiting(String date);
}

class FirestoreAppointmentsRepository extends BaseRepository
    implements AppointmentsRepository {
  const FirestoreAppointmentsRepository({FirebaseFirestore? firestore}) : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _col =>
      _firestore.collection('appointments');

  Appointment _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      Appointment.fromMap(doc.data() ?? {}, doc.id);

  @override
  Stream<List<Appointment>> watchByDate(String date) {
    ensureAvailable();
    return _col
        .where('date', isEqualTo: date)
        .orderBy('time')
        .snapshots()
        .map((snap) => snap.docs.map(_fromDoc).toList());
  }

  @override
  Future<List<Appointment>> getAll() async {
    ensureAvailable();
    final snap = await _col.orderBy('date').orderBy('time').get();
    return snap.docs.map(_fromDoc).toList();
  }

  @override
  Future<List<Appointment>> getByDate(String date) async {
    ensureAvailable();
    final snap =
        await _col.where('date', isEqualTo: date).orderBy('time').get();
    return snap.docs.map(_fromDoc).toList();
  }

  @override
  Future<List<Appointment>> getByDateRange(String fromDate, String toDate) async {
    ensureAvailable();
    final snap = await _col
        .where('date', isGreaterThanOrEqualTo: fromDate)
        .where('date', isLessThanOrEqualTo: toDate)
        .orderBy('date')
        .orderBy('time')
        .get();
    return snap.docs.map(_fromDoc).toList();
  }

  @override
  Future<List<Appointment>> getByPatient(String patientId) async {
    ensureAvailable();
    final snap = await _col
        .where('patientId', isEqualTo: patientId)
        .orderBy('date', descending: true)
        .get();
    return snap.docs.map(_fromDoc).toList();
  }

  @override
  Future<List<Appointment>> getByService(String serviceId) async {
    ensureAvailable();
    final snap = await _col
        .where('serviceId', isEqualTo: serviceId)
        .orderBy('date', descending: true)
        .get();
    return snap.docs.map(_fromDoc).toList();
  }

  @override
  Stream<List<Appointment>> watchByPatient(String patientId) {
    ensureAvailable();
    return _col
        .where('patientId', isEqualTo: patientId)
        .orderBy('date', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(_fromDoc).toList());
  }

  @override
  Future<Appointment?> getById(String id) async {
    ensureAvailable();
    final doc = await _col.doc(id).get();
    if (!doc.exists) return null;
    return _fromDoc(doc);
  }

  @override
  Future<String> add(Appointment appointment) async {
    ensureAvailable();
    final ref = await _col.add(appointment.toMap());
    return ref.id;
  }

  @override
  Future<void> update(Appointment appointment) async {
    ensureAvailable();
    await _col.doc(appointment.id).update(appointment.toMap());
  }

  @override
  Future<void> delete(String id) async {
    ensureAvailable();
    await _col.doc(id).delete();
  }

  @override
  Future<void> setWithId(String id, Appointment appointment) async {
    ensureAvailable();
    await _col.doc(id).set(appointment.toMap());
  }

  @override
  Future<void> setStatus(String id, String status) async {
    ensureAvailable();
    // Stamping the arrival time is what makes the overview waiting list
    // able to show a real wait time (now − arrivedAt). Re-arriving
    // overwrites the stamp with the new arrival time.
    final update = <String, Object>{'status': status};
    if (status == 'arrived') {
      update['arrivedAt'] = DateTime.now().toIso8601String();
    }
    await _col.doc(id).update(update);
  }

  @override
  Future<int> countWaiting(String date) async {
    // Filter in memory (instead of a whereIn query) so no composite
    // Firestore index is required.
    final day = await getByDate(date);
    return day
        .where((a) => a.status == 'arrived' || a.status == 'in_consult')
        .length;
  }
}
