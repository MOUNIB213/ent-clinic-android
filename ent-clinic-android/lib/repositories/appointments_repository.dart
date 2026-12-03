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

  /// In-memory ordering. Firestore queries in this app stay single-field
  /// (a where() only, or a single orderBy() only) so no composite index
  /// is ever required; multi-field ordering is done here, in memory.
  /// Dates are `YYYY-MM-DD` and times `HH:MM`, so plain string
  /// comparison orders them chronologically.
  static int compareByDateTime(Appointment a, Appointment b) {
    final byDate = a.date.compareTo(b.date);
    if (byDate != 0) return byDate;
    return a.time.compareTo(b.time);
  }

  /// Newest first; within one day, latest time first.
  static int compareByDateTimeDesc(Appointment a, Appointment b) =>
      compareByDateTime(b, a);

  static int compareByTime(Appointment a, Appointment b) =>
      a.time.compareTo(b.time);

  @override
  Stream<List<Appointment>> watchByDate(String date) {
    ensureAvailable();
    // Single-field query only (where on 'date'); ordered by time in
    // memory so no composite Firestore index is required.
    return _col.where('date', isEqualTo: date).snapshots().map(
      (snap) {
        final list = snap.docs.map(_fromDoc).toList()
          ..sort(compareByTime);
        return list;
      },
    );
  }

  @override
  Future<List<Appointment>> getAll() async {
    ensureAvailable();
    // Single orderBy on 'date'; the (date, time) ordering is finished in
    // memory so no composite index is required.
    final snap = await _col.orderBy('date').get();
    final list = snap.docs.map(_fromDoc).toList()
      ..sort(compareByDateTime);
    return list;
  }

  @override
  Future<List<Appointment>> getByDate(String date) async {
    ensureAvailable();
    // Single-field query only (where on 'date'); ordered by time in
    // memory so no composite Firestore index is required.
    final snap = await _col.where('date', isEqualTo: date).get();
    final list = snap.docs.map(_fromDoc).toList()
      ..sort(compareByTime);
    return list;
  }

  @override
  Future<List<Appointment>> getByDateRange(String fromDate, String toDate) async {
    ensureAvailable();
    // Range filter + orderBy on the SAME field ('date') needs no
    // composite index; the time ordering within a day is done in memory.
    final snap = await _col
        .where('date', isGreaterThanOrEqualTo: fromDate)
        .where('date', isLessThanOrEqualTo: toDate)
        .orderBy('date')
        .get();
    final list = snap.docs.map(_fromDoc).toList()
      ..sort(compareByDateTime);
    return list;
  }

  @override
  Future<List<Appointment>> getByPatient(String patientId) async {
    ensureAvailable();
    // Single-field query only (where on 'patientId'); newest first in
    // memory so no composite Firestore index is required.
    final snap =
        await _col.where('patientId', isEqualTo: patientId).get();
    final list = snap.docs.map(_fromDoc).toList()
      ..sort(compareByDateTimeDesc);
    return list;
  }

  @override
  Future<List<Appointment>> getByService(String serviceId) async {
    ensureAvailable();
    // Single-field query only (where on 'serviceId'); newest first in
    // memory so no composite Firestore index is required.
    final snap =
        await _col.where('serviceId', isEqualTo: serviceId).get();
    final list = snap.docs.map(_fromDoc).toList()
      ..sort(compareByDateTimeDesc);
    return list;
  }

  @override
  Stream<List<Appointment>> watchByPatient(String patientId) {
    ensureAvailable();
    // Single-field query only (where on 'patientId'); newest first in
    // memory so no composite Firestore index is required.
    return _col.where('patientId', isEqualTo: patientId).snapshots().map(
      (snap) {
        final list = snap.docs.map(_fromDoc).toList()
          ..sort(compareByDateTimeDesc);
        return list;
      },
    );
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
