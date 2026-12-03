import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../models/attachment.dart';
import 'base_repository.dart';

abstract class AttachmentsRepository {
  Stream<List<Attachment>> watchByPatient(String patientId);
  Future<List<Attachment>> getAll();
  Future<List<Attachment>> getByPatient(String patientId);
  Future<List<Attachment>> getByVisit(String visitId);
  Future<Attachment?> getById(String id);

  /// Uploads file bytes to Firebase Storage and creates the Firestore record.
  ///
  /// [onProgress] (0.0–1.0) is called as the upload advances, so the UI can
  /// show a real progress bar instead of an indeterminate spinner.
  Future<Attachment> uploadFile({
    required String patientId,
    String? visitId,
    required String fileName,
    required String mimeType,
    required Uint8List bytes,
    void Function(double progress)? onProgress,
  });

  /// Writes an attachment record (metadata only, no Storage upload).
  /// Used by backup restore; normal creation goes through [uploadFile].
  Future<String> add(Attachment attachment);

  Future<void> delete(String id);

  /// Writes the record under the given document id (used by backup
  /// restore to preserve the original ids). The Storage file itself is
  /// NOT copied — only the metadata / storagePath / downloadUrl.
  Future<void> setWithId(String id, Attachment attachment);
}

class FirestoreAttachmentsRepository extends BaseRepository
    implements AttachmentsRepository {
  FirestoreAttachmentsRepository({
    FirebaseFirestore? firestore,
    FirebaseStorage? storage,
  })  : _firestoreOverride = firestore,
        _storageOverride = storage;

  final FirebaseFirestore? _firestoreOverride;
  final FirebaseStorage? _storageOverride;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;
  FirebaseStorage get _storage =>
      _storageOverride ?? FirebaseStorage.instance;

  CollectionReference<Map<String, dynamic>> get _col =>
      _firestore.collection('attachments');

  Attachment _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      Attachment.fromMap(doc.data() ?? {}, doc.id);

  /// In-memory ordering (newest first). Firestore queries in this app stay
  /// single-field so no composite index is ever required; ordering is done
  /// here, in memory. createdAt is an ISO-8601 string, so plain string
  /// comparison orders it chronologically.
  static int compareByCreatedAtDesc(Attachment a, Attachment b) =>
      b.createdAt.compareTo(a.createdAt);

  @override
  Stream<List<Attachment>> watchByPatient(String patientId) {
    ensureAvailable();
    // Single-field query only (where on 'patientId'); newest first in
    // memory so no composite Firestore index is required.
    return _col.where('patientId', isEqualTo: patientId).snapshots().map(
      (snap) {
        final list = snap.docs.map(_fromDoc).toList()
          ..sort(compareByCreatedAtDesc);
        return list;
      },
    );
  }

  @override
  Future<List<Attachment>> getAll() async {
    ensureAvailable();
    final snap = await _col.orderBy('createdAt', descending: true).get();
    return snap.docs.map(_fromDoc).toList();
  }

  @override
  Future<List<Attachment>> getByPatient(String patientId) async {
    ensureAvailable();
    // Single-field query only (where on 'patientId'); newest first in
    // memory so no composite Firestore index is required.
    final snap =
        await _col.where('patientId', isEqualTo: patientId).get();
    final list = snap.docs.map(_fromDoc).toList()
      ..sort(compareByCreatedAtDesc);
    return list;
  }

  @override
  Future<List<Attachment>> getByVisit(String visitId) async {
    ensureAvailable();
    final snap = await _col.where('visitId', isEqualTo: visitId).get();
    return snap.docs.map(_fromDoc).toList();
  }

  @override
  Future<Attachment?> getById(String id) async {
    ensureAvailable();
    final doc = await _col.doc(id).get();
    if (!doc.exists) return null;
    return _fromDoc(doc);
  }

  @override
  Future<Attachment> uploadFile({
    required String patientId,
    String? visitId,
    required String fileName,
    required String mimeType,
    required Uint8List bytes,
    void Function(double progress)? onProgress,
  }) async {
    ensureAvailable();
    final storagePath = 'attachments/$patientId/$fileName';
    final ref = _storage.ref().child(storagePath);
    final task = ref.putData(bytes, SettableMetadata(contentType: mimeType));
    if (onProgress != null) {
      await for (final snapshot in task.snapshotEvents) {
        final total = snapshot.totalBytes;
        if (total > 0) {
          onProgress(snapshot.bytesTransferred / total);
        }
      }
    }
    await task;
    final downloadUrl = await ref.getDownloadURL();
    final attachment = Attachment(
      id: '',
      patientId: patientId,
      visitId: visitId,
      fileName: fileName,
      mimeType: mimeType,
      storagePath: storagePath,
      downloadUrl: downloadUrl,
      sizeBytes: bytes.length,
      createdAt: DateTime.now().toIso8601String(),
    );
    final docRef = await _col.add(attachment.toMap());
    return attachment.copyWith(id: docRef.id);
  }

  @override
  Future<void> setWithId(String id, Attachment attachment) async {
    ensureAvailable();
    await _col.doc(id).set(attachment.toMap());
  }

  @override
  Future<String> add(Attachment attachment) async {
    ensureAvailable();
    final ref = await _col.add(attachment.toMap());
    return ref.id;
  }

  @override
  Future<void> delete(String id) async {
    ensureAvailable();
    final doc = await _col.doc(id).get();
    final data = doc.data();
    if (data != null) {
      final storagePath = data['storagePath'] as String?;
      if (storagePath != null && storagePath.isNotEmpty) {
        await _storage.ref().child(storagePath).delete();
      }
    }
    await _col.doc(id).delete();
  }
}
