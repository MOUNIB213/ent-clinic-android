import 'dart:async';

import 'package:flutter/material.dart';

import 'app.dart';
import 'core/errors/startup_error.dart';
import 'core/firebase/firebase_bootstrap.dart';

/// App entry point.
///
/// Startup hardening (v1.0.1 — the v1.0.0 APK crashed before the first
/// frame on the user's phone): NOTHING is awaited before [runApp] except
/// [WidgetsFlutterBinding.ensureInitialized]. Firebase initializes after
/// the first frame, and any uncaught Dart error is captured and shown on
/// screen (Arabic message + the error text) instead of killing the app
/// before the first frame.
Future<void> main() async {
  await runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      recordStartupError(details.exception);
    };

    // A widget build error shows a readable message instead of the
    // default grey error box.
    ErrorWidget.builder = (FlutterErrorDetails details) {
      return Container(
        color: Colors.white,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(16),
        child: const Text(
          'حدث خطأ أثناء عرض هذه الشاشة. أعد تشغيل التطبيق.',
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
        ),
      );
    };

    runApp(const EntClinicApp());

    // Firebase AFTER the first frame: a failure here (no network, native
    // init failure, ...) can never block the first frame. initFirebase()
    // never throws — it catches everything internally and returns false.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(initFirebase());
    });
  }, (Object error, StackTrace stack) {
    debugPrint('Uncaught error in main zone: $error\n$stack');
    recordStartupError(error);
  });
}
