/// Thrown by repositories whenever Firebase is not initialized/available.
///
/// The app must never fake data or silently swallow the failure: callers
/// surface [message] (Arabic) to the user and offer a retry.
class FirebaseUnavailableException implements Exception {
  FirebaseUnavailableException([
    this.message =
        'خدمة Firebase غير متاحة حالياً. تحقق من الاتصال بالإنترنت وحاول مجدداً.',
  ]);

  final String message;

  @override
  String toString() => 'FirebaseUnavailableException: $message';
}
