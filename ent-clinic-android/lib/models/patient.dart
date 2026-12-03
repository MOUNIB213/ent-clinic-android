/// Patient model.
///
/// Field names match the web dashboard's backup format exactly so backup
/// import works: the dashboard backup uses integer `id`s — on import the
/// dashboard `id` maps to [fileNumber] and a new Firestore document id is
/// generated for [id].
class Patient {
  const Patient({
    required this.id,
    required this.fileNumber,
    required this.fullName,
    this.phone = '',
    this.birthDate = '',
    this.bloodType = '',
    this.gender = 'male',
    this.allergies = '',
    this.address = '',
    this.chronicNotes = '',
    this.createdAt = '',
  });

  /// Firestore document id.
  final String id;

  /// Dashboard file number (the dashboard backup `id`).
  final int fileNumber;

  final String fullName;
  final String phone;

  /// Birth date as `YYYY-MM-DD` (may be empty).
  final String birthDate;

  final String bloodType;

  /// 'male' or 'female'.
  final String gender;

  final String allergies;
  final String address;
  final String chronicNotes;

  /// Creation timestamp as an ISO-8601 string (set on creation in the
  /// patients repository). Empty for patients created before this field
  /// existed — those are not counted as "new patients" in monthly reports.
  final String createdAt;

  /// Reads a creation timestamp stored as an ISO string, a [DateTime], or a
  /// Firestore Timestamp (via its `toDate()`), without importing Firestore
  /// into this pure model.
  static String _createdAtFrom(dynamic value) {
    if (value is String) return value;
    if (value is DateTime) return value.toIso8601String();
    if (value != null) {
      try {
        final date = (value as dynamic).toDate();
        if (date is DateTime) return date.toIso8601String();
      } catch (_) {
        // Not a Timestamp-like value; fall through to ''.
      }
    }
    return '';
  }

  factory Patient.fromMap(Map<String, dynamic> map, String id) {
    return Patient(
      id: id,
      fileNumber: (map['fileNumber'] as num?)?.toInt() ?? 0,
      fullName: map['fullName'] as String? ?? '',
      phone: map['phone'] as String? ?? '',
      birthDate: map['birthDate'] as String? ?? '',
      bloodType: map['bloodType'] as String? ?? '',
      gender: map['gender'] as String? ?? 'male',
      allergies: map['allergies'] as String? ?? '',
      address: map['address'] as String? ?? '',
      chronicNotes: map['chronicNotes'] as String? ?? '',
      createdAt: _createdAtFrom(map['createdAt']),
    );
  }

  factory Patient.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    return Patient.fromMap(json, id is String ? id : '');
  }

  Map<String, dynamic> toMap() {
    return {
      'fileNumber': fileNumber,
      'fullName': fullName,
      'phone': phone,
      'birthDate': birthDate,
      'bloodType': bloodType,
      'gender': gender,
      'allergies': allergies,
      'address': address,
      'chronicNotes': chronicNotes,
      'createdAt': createdAt,
    };
  }

  Map<String, dynamic> toJson() => {'id': id, ...toMap()};

  Patient copyWith({
    String? id,
    int? fileNumber,
    String? fullName,
    String? phone,
    String? birthDate,
    String? bloodType,
    String? gender,
    String? allergies,
    String? address,
    String? chronicNotes,
    String? createdAt,
  }) {
    return Patient(
      id: id ?? this.id,
      fileNumber: fileNumber ?? this.fileNumber,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      birthDate: birthDate ?? this.birthDate,
      bloodType: bloodType ?? this.bloodType,
      gender: gender ?? this.gender,
      allergies: allergies ?? this.allergies,
      address: address ?? this.address,
      chronicNotes: chronicNotes ?? this.chronicNotes,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
