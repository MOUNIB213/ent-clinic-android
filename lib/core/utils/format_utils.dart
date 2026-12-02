import 'package:intl/intl.dart';

/// Formats an amount with the clinic currency (default `د.ج`).
///
/// Example: `formatCurrency(1500)` → `1,500 د.ج`.
String formatCurrency(num amount, {String currency = 'د.ج'}) {
  final formatted = NumberFormat('#,##0.##', 'ar').format(amount);
  return '$formatted $currency';
}

/// Formats an amount without a currency suffix.
String formatAmount(num amount) =>
    NumberFormat('#,##0.##', 'ar').format(amount);

/// Converts an Algerian local phone number to international format:
/// a leading `0` becomes the `213` country code.
///
/// Examples: `0550123456` → `213550123456`; `213550123456` stays unchanged;
/// empty input stays empty.
String phoneToInternational(String phone) {
  final digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');
  if (digits.isEmpty) return '';
  if (digits.startsWith('+')) return digits.substring(1);
  if (digits.startsWith('213')) return digits;
  if (digits.startsWith('0')) return '213${digits.substring(1)}';
  return digits;
}

/// Builds a WhatsApp deep link (`https://wa.me/<international-number>`)
/// for a local Algerian number.
String whatsappUrl(String phone, [String? message]) {
  final intl = phoneToInternational(phone);
  final base = 'https://wa.me/$intl';
  if (message == null || message.isEmpty) return base;
  return '$base?text=${Uri.encodeComponent(message)}';
}
