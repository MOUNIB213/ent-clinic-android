/// Visit (consultation) model. Field names match the web dashboard backup.
class Visit {
  const Visit({
    required this.id,
    required this.patientId,
    required this.date,
    this.area = 'general',
    this.complaint = '',
    this.diagnosis = '',
    this.treatment = '',
    this.prescription = '',
    this.notes = '',
    this.appointmentId,
  });

  /// Firestore document id.
  final String id;

  final String patientId;

  /// Date as `YYYY-MM-DD`.
  final String date;

  /// 'ear' | 'nose' | 'throat' | 'general'.
  final String area;

  final String complaint;
  final String diagnosis;
  final String treatment;
  final String prescription;
  final String notes;

  /// Nullable originating appointment id.
  final String? appointmentId;

  factory Visit.fromMap(Map<String, dynamic> map, String id) {
    return Visit(
      id: id,
      patientId: map['patientId'] as String? ?? '',
      date: map['date'] as String? ?? '',
      area: map['area'] as String? ?? 'general',
      complaint: map['complaint'] as String? ?? '',
      diagnosis: map['diagnosis'] as String? ?? '',
      treatment: map['treatment'] as String? ?? '',
      prescription: map['prescription'] as String? ?? '',
      notes: map['notes'] as String? ?? '',
      appointmentId: map['appointmentId'] as String?,
    );
  }

  factory Visit.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    return Visit.fromMap(json, id is String ? id : '');
  }

  Map<String, dynamic> toMap() {
    return {
      'patientId': patientId,
      'date': date,
      'area': area,
      'complaint': complaint,
      'diagnosis': diagnosis,
      'treatment': treatment,
      'prescription': prescription,
      'notes': notes,
      'appointmentId': appointmentId,
    };
  }

  Map<String, dynamic> toJson() => {'id': id, ...toMap()};

  Visit copyWith({
    String? id,
    String? patientId,
    String? date,
    String? area,
    String? complaint,
    String? diagnosis,
    String? treatment,
    String? prescription,
    String? notes,
    String? appointmentId,
  }) {
    return Visit(
      id: id ?? this.id,
      patientId: patientId ?? this.patientId,
      date: date ?? this.date,
      area: area ?? this.area,
      complaint: complaint ?? this.complaint,
      diagnosis: diagnosis ?? this.diagnosis,
      treatment: treatment ?? this.treatment,
      prescription: prescription ?? this.prescription,
      notes: notes ?? this.notes,
      appointmentId: appointmentId ?? this.appointmentId,
    );
  }
}
