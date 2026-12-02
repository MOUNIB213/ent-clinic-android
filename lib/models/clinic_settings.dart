/// Clinic settings, stored in the Firestore document `settings/clinic`.
/// Field names match the web dashboard backup format.
///
/// NOTE: [telegramBotToken] is NEVER written in code. It is entered by the
/// user in Settings and stored in Firestore only after they type it in.
class ClinicSettings {
  const ClinicSettings({
    this.clinicName = 'عيادة الأنف والأذن والحنجرة',
    this.doctorName = '',
    this.phone = '',
    this.address = '',
    this.workStart = '08:00',
    this.workEnd = '17:00',
    this.currency = 'د.ج',
    this.telegramBotUsername = '',
    this.telegramBotToken = '',
    this.firebaseConfigured = false,
  });

  final String clinicName;
  final String doctorName;
  final String phone;
  final String address;
  final String workStart;
  final String workEnd;

  /// Currency label, default 'د.ج' (Algerian Dinar).
  final String currency;

  final String telegramBotUsername;

  /// User-entered only (Settings screen). Never hardcode a token.
  final String telegramBotToken;

  final bool firebaseConfigured;

  factory ClinicSettings.fromMap(Map<String, dynamic> map) {
    return ClinicSettings(
      clinicName: map['clinicName'] as String? ?? 'عيادة الأنف والأذن والحنجرة',
      doctorName: map['doctorName'] as String? ?? '',
      phone: map['phone'] as String? ?? '',
      address: map['address'] as String? ?? '',
      workStart: map['workStart'] as String? ?? '08:00',
      workEnd: map['workEnd'] as String? ?? '17:00',
      currency: map['currency'] as String? ?? 'د.ج',
      telegramBotUsername: map['telegramBotUsername'] as String? ?? '',
      telegramBotToken: map['telegramBotToken'] as String? ?? '',
      firebaseConfigured: map['firebaseConfigured'] as bool? ?? false,
    );
  }

  factory ClinicSettings.fromJson(Map<String, dynamic> json) =>
      ClinicSettings.fromMap(json);

  Map<String, dynamic> toMap() {
    return {
      'clinicName': clinicName,
      'doctorName': doctorName,
      'phone': phone,
      'address': address,
      'workStart': workStart,
      'workEnd': workEnd,
      'currency': currency,
      'telegramBotUsername': telegramBotUsername,
      'telegramBotToken': telegramBotToken,
      'firebaseConfigured': firebaseConfigured,
    };
  }

  Map<String, dynamic> toJson() => toMap();

  ClinicSettings copyWith({
    String? clinicName,
    String? doctorName,
    String? phone,
    String? address,
    String? workStart,
    String? workEnd,
    String? currency,
    String? telegramBotUsername,
    String? telegramBotToken,
    bool? firebaseConfigured,
  }) {
    return ClinicSettings(
      clinicName: clinicName ?? this.clinicName,
      doctorName: doctorName ?? this.doctorName,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      workStart: workStart ?? this.workStart,
      workEnd: workEnd ?? this.workEnd,
      currency: currency ?? this.currency,
      telegramBotUsername: telegramBotUsername ?? this.telegramBotUsername,
      telegramBotToken: telegramBotToken ?? this.telegramBotToken,
      firebaseConfigured: firebaseConfigured ?? this.firebaseConfigured,
    );
  }
}
