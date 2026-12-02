import 'package:flutter/material.dart';

import '../errors/firebase_unavailable_exception.dart';

/// Arabic message for any error surfaced from Firestore or the network.
///
/// [FirebaseUnavailableException] already carries its own Arabic message;
/// anything else is wrapped in a generic Arabic message instead of being
/// shown raw or hidden behind fake success.
String friendlyErrorMessage(Object error) {
  if (error is FirebaseUnavailableException) return error.message;
  // A plain string is already a user-facing Arabic message.
  if (error is String) return error;
  return 'حدث خطأ أثناء الاتصال بالخدمة: $error';
}

/// Shows [error] as a red SnackBar with its honest Arabic message.
void showErrorSnackBar(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(friendlyErrorMessage(error)),
      backgroundColor: Colors.red.shade700,
      duration: const Duration(seconds: 5),
    ),
  );
}

/// Shows a short green confirmation SnackBar.
void showSuccessSnackBar(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: Colors.green.shade700,
      duration: const Duration(seconds: 3),
    ),
  );
}

/// A simple yes/no confirmation dialog. Returns true when confirmed.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'تأكيد',
  String cancelLabel = 'إلغاء',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(cancelLabel),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(backgroundColor: Colors.red.shade700)
              : null,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}
