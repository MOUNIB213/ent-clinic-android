import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/service.dart';
import 'base_repository.dart';

abstract class ServicesRepository {
  Stream<List<Service>> watchAll();
  Future<List<Service>> getAll();
  Future<Service?> getById(String id);
  Future<String> add(Service service);
  Future<void> update(Service service);
  Future<void> delete(String id);

  /// Writes the record under the given document id (used by backup
  /// restore to preserve the original ids and therefore cross-collection
  /// references).
  Future<void> setWithId(String id, Service service);
}

class FirestoreServicesRepository extends BaseRepository
    implements ServicesRepository {
  FirestoreServicesRepository({FirebaseFirestore? firestore}) : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _col =>
      _firestore.collection('services');

  Service _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      Service.fromMap(doc.data() ?? {}, doc.id);

  @override
  Stream<List<Service>> watchAll() {
    ensureAvailable();
    return _col.orderBy('name').snapshots().map(
          (snap) => snap.docs.map(_fromDoc).toList(),
        );
  }

  @override
  Future<List<Service>> getAll() async {
    ensureAvailable();
    final snap = await _col.orderBy('name').get();
    return snap.docs.map(_fromDoc).toList();
  }

  @override
  Future<Service?> getById(String id) async {
    ensureAvailable();
    final doc = await _col.doc(id).get();
    if (!doc.exists) return null;
    return _fromDoc(doc);
  }

  @override
  Future<String> add(Service service) async {
    ensureAvailable();
    final ref = await _col.add(service.toMap());
    return ref.id;
  }

  @override
  Future<void> update(Service service) async {
    ensureAvailable();
    await _col.doc(service.id).update(service.toMap());
  }

  @override
  Future<void> delete(String id) async {
    ensureAvailable();
    await _col.doc(id).delete();
  }

  @override
  Future<void> setWithId(String id, Service service) async {
    ensureAvailable();
    await _col.doc(id).set(service.toMap());
  }
}
