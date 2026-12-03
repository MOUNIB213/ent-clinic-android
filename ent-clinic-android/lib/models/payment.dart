/// Payment model. Field names match the web dashboard backup format.
class Payment {
  const Payment({
    required this.id,
    required this.amount,
    required this.date,
    this.method = 'cash',
    this.note = '',
    this.patientId,
    this.serviceId,
  });

  /// Firestore document id.
  final String id;

  final num amount;

  /// Date as `YYYY-MM-DD`.
  final String date;

  /// 'cash' | 'card' | 'transfer'.
  final String method;

  final String note;

  /// Nullable patient id.
  final String? patientId;

  /// Nullable service id.
  final String? serviceId;

  factory Payment.fromMap(Map<String, dynamic> map, String id) {
    return Payment(
      id: id,
      amount: map['amount'] as num? ?? 0,
      date: map['date'] as String? ?? '',
      method: map['method'] as String? ?? 'cash',
      note: map['note'] as String? ?? '',
      patientId: map['patientId'] as String?,
      serviceId: map['serviceId'] as String?,
    );
  }

  factory Payment.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    return Payment.fromMap(json, id is String ? id : '');
  }

  Map<String, dynamic> toMap() {
    return {
      'amount': amount,
      'date': date,
      'method': method,
      'note': note,
      'patientId': patientId,
      'serviceId': serviceId,
    };
  }

  Map<String, dynamic> toJson() => {'id': id, ...toMap()};

  Payment copyWith({
    String? id,
    num? amount,
    String? date,
    String? method,
    String? note,
    String? patientId,
    String? serviceId,
  }) {
    return Payment(
      id: id ?? this.id,
      amount: amount ?? this.amount,
      date: date ?? this.date,
      method: method ?? this.method,
      note: note ?? this.note,
      patientId: patientId ?? this.patientId,
      serviceId: serviceId ?? this.serviceId,
    );
  }
}
