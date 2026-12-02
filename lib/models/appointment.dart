/// Appointment model. Field names match the web dashboard backup format.
class Appointment {
  const Appointment({
    required this.id,
    required this.patientId,
    required this.date,
    required this.time,
    this.reason = '',
    this.serviceId,
    this.status = 'booked',
    this.arrivedAt = '',
  });

  /// Firestore document id.
  final String id;

  final String patientId;

  /// Date as `YYYY-MM-DD`.
  final String date;

  /// Time as `HH:MM`.
  final String time;

  final String reason;

  /// Nullable service id.
  final String? serviceId;

  /// 'booked' | 'arrived' | 'in_consult' | 'done' | 'cancelled' | 'no_show'.
  final String status;

  /// ISO-8601 timestamp of when the patient arrived (when the status
  /// became 'arrived'), set by [AppointmentsRepository.setStatus]. Empty
  /// for appointments that never arrived (and for records written before
  /// this field existed). The overview waiting list computes the wait time
  /// as now − [arrivedAt]; an empty value means the wait time is unknown.
  final String arrivedAt;

  factory Appointment.fromMap(Map<String, dynamic> map, String id) {
    return Appointment(
      id: id,
      patientId: map['patientId'] as String? ?? '',
      date: map['date'] as String? ?? '',
      time: map['time'] as String? ?? '',
      reason: map['reason'] as String? ?? '',
      serviceId: map['serviceId'] as String?,
      status: map['status'] as String? ?? 'booked',
      arrivedAt: map['arrivedAt'] as String? ?? '',
    );
  }

  factory Appointment.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    return Appointment.fromMap(json, id is String ? id : '');
  }

  Map<String, dynamic> toMap() {
    return {
      'patientId': patientId,
      'date': date,
      'time': time,
      'reason': reason,
      'serviceId': serviceId,
      'status': status,
      'arrivedAt': arrivedAt,
    };
  }

  Map<String, dynamic> toJson() => {'id': id, ...toMap()};

  Appointment copyWith({
    String? id,
    String? patientId,
    String? date,
    String? time,
    String? reason,
    String? serviceId,
    String? status,
    String? arrivedAt,
  }) {
    return Appointment(
      id: id ?? this.id,
      patientId: patientId ?? this.patientId,
      date: date ?? this.date,
      time: time ?? this.time,
      reason: reason ?? this.reason,
      serviceId: serviceId ?? this.serviceId,
      status: status ?? this.status,
      arrivedAt: arrivedAt ?? this.arrivedAt,
    );
  }
}
