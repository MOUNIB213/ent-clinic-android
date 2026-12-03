/// Attachment model: a file (exam image / document) stored in Firebase
/// Storage and linked to a patient (and optionally a visit).
/// Field names match the web dashboard backup format.
class Attachment {
  const Attachment({
    required this.id,
    required this.patientId,
    this.visitId,
    required this.fileName,
    this.mimeType = '',
    this.storagePath = '',
    this.downloadUrl = '',
    this.sizeBytes = 0,
    this.createdAt = '',
  });

  /// Firestore document id.
  final String id;

  final String patientId;

  /// Nullable visit id.
  final String? visitId;

  final String fileName;
  final String mimeType;

  /// Firebase Storage path, e.g. `attachments/<patientId>/<fileName>`.
  final String storagePath;

  final String downloadUrl;
  final int sizeBytes;

  /// ISO-8601 creation timestamp string.
  final String createdAt;

  factory Attachment.fromMap(Map<String, dynamic> map, String id) {
    return Attachment(
      id: id,
      patientId: map['patientId'] as String? ?? '',
      visitId: map['visitId'] as String?,
      fileName: map['fileName'] as String? ?? '',
      mimeType: map['mimeType'] as String? ?? '',
      storagePath: map['storagePath'] as String? ?? '',
      downloadUrl: map['downloadUrl'] as String? ?? '',
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      createdAt: map['createdAt'] as String? ?? '',
    );
  }

  factory Attachment.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    return Attachment.fromMap(json, id is String ? id : '');
  }

  Map<String, dynamic> toMap() {
    return {
      'patientId': patientId,
      'visitId': visitId,
      'fileName': fileName,
      'mimeType': mimeType,
      'storagePath': storagePath,
      'downloadUrl': downloadUrl,
      'sizeBytes': sizeBytes,
      'createdAt': createdAt,
    };
  }

  Map<String, dynamic> toJson() => {'id': id, ...toMap()};

  Attachment copyWith({
    String? id,
    String? patientId,
    String? visitId,
    String? fileName,
    String? mimeType,
    String? storagePath,
    String? downloadUrl,
    int? sizeBytes,
    String? createdAt,
  }) {
    return Attachment(
      id: id ?? this.id,
      patientId: patientId ?? this.patientId,
      visitId: visitId ?? this.visitId,
      fileName: fileName ?? this.fileName,
      mimeType: mimeType ?? this.mimeType,
      storagePath: storagePath ?? this.storagePath,
      downloadUrl: downloadUrl ?? this.downloadUrl,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
