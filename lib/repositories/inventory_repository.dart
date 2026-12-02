import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/inventory_item.dart';
import 'base_repository.dart';

abstract class InventoryRepository {
  Stream<List<InventoryItem>> watchAll();
  Future<List<InventoryItem>> getAll();
  Future<List<InventoryItem>> getLowStock();
  Future<InventoryItem?> getById(String id);
  Future<String> add(InventoryItem item);
  Future<void> update(InventoryItem item);
  Future<void> delete(String id);

  /// Writes the record under the given document id (used by backup
  /// restore to preserve the original ids and therefore cross-collection
  /// references).
  Future<void> setWithId(String id, InventoryItem item);
}

class FirestoreInventoryRepository extends BaseRepository
    implements InventoryRepository {
  FirestoreInventoryRepository({FirebaseFirestore? firestore}) : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _col =>
      _firestore.collection('inventory');

  InventoryItem _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      InventoryItem.fromMap(doc.data() ?? {}, doc.id);

  @override
  Stream<List<InventoryItem>> watchAll() {
    ensureAvailable();
    return _col.orderBy('name').snapshots().map(
          (snap) => snap.docs.map(_fromDoc).toList(),
        );
  }

  @override
  Future<List<InventoryItem>> getAll() async {
    ensureAvailable();
    final snap = await _col.orderBy('name').get();
    return snap.docs.map(_fromDoc).toList();
  }

  @override
  Future<List<InventoryItem>> getLowStock() async {
    ensureAvailable();
    final items = await getAll();
    return items.where((item) => item.isLowStock).toList();
  }

  @override
  Future<InventoryItem?> getById(String id) async {
    ensureAvailable();
    final doc = await _col.doc(id).get();
    if (!doc.exists) return null;
    return _fromDoc(doc);
  }

  @override
  Future<String> add(InventoryItem item) async {
    ensureAvailable();
    final ref = await _col.add(item.toMap());
    return ref.id;
  }

  @override
  Future<void> update(InventoryItem item) async {
    ensureAvailable();
    await _col.doc(item.id).update(item.toMap());
  }

  @override
  Future<void> delete(String id) async {
    ensureAvailable();
    await _col.doc(id).delete();
  }

  @override
  Future<void> setWithId(String id, InventoryItem item) async {
    ensureAvailable();
    await _col.doc(id).set(item.toMap());
  }
}
