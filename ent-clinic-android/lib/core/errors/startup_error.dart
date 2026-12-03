import 'dart:async';

import 'package:flutter/foundation.dart';

/// The first fatal error captured during startup (if any).
///
/// Set by main.dart's [FlutterError.onError] / zone error handler. The app
/// shell listens to this and replaces the UI with a readable Arabic error
/// screen instead of dying silently or showing a black screen.
final ValueNotifier<Object?> startupError = ValueNotifier<Object?>(null);

/// Records [error] as the startup error (first one wins).
///
/// The value is assigned in a microtask so the notification can never fire
/// synchronously inside a widget build (which would throw a
/// "setState() called during build" error of its own).
void recordStartupError(Object error) {
  if (startupError.value != null) return;
  scheduleMicrotask(() {
    if (startupError.value == null) {
      startupError.value = error;
    }
  });
}
