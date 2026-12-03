import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Holds the app's theme mode (light / dark / system) and persists it
/// on-device in secure storage, so the choice survives restarts.
///
/// The mode is a device preference (not clinic data): it is stored locally
/// only and never synced to Firestore. Storage failures are swallowed —
/// the mode still works in memory for the session.
class ThemeController extends ChangeNotifier {
  ThemeController({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _modeKey = 'theme_mode';

  final FlutterSecureStorage _storage;

  ThemeMode _mode = ThemeMode.system;

  /// The current mode. Defaults to [ThemeMode.system] until [load]
  /// restores a saved choice.
  ThemeMode get mode => _mode;

  /// Parses a stored mode name; anything unknown falls back to system.
  static ThemeMode parseMode(String? value) {
    return switch (value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  /// Restores the saved mode (if any). Never throws.
  Future<void> load() async {
    try {
      final stored = await _storage.read(key: _modeKey);
      final parsed = parseMode(stored);
      if (parsed != _mode) {
        _mode = parsed;
        notifyListeners();
      }
    } catch (_) {
      // Storage unavailable (e.g. in tests): keep the in-memory mode.
    }
  }

  /// Sets the mode, notifies listeners, and persists the choice.
  /// Never throws.
  Future<void> setMode(ThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
    try {
      await _storage.write(key: _modeKey, value: mode.name);
    } catch (_) {
      // Persistence is best-effort; the in-memory mode already applied.
    }
  }
}
