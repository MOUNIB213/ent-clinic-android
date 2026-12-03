import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Local admin session management.
///
/// The admin password is stored ONLY as a SHA-256 hash in secure storage.
/// A successful login writes a session token with a 30-day expiry;
/// [isValidSession] checks that the token exists and has not expired.
class SessionService {
  SessionService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _adminUsernameKey = 'admin_username';
  static const _adminPasswordHashKey = 'admin_password_hash';
  static const _sessionTokenKey = 'session_token';
  static const _sessionExpiryKey = 'session_expiry';
  static const _sessionMethodKey = 'session_method';
  static const _sessionIdentityKey = 'session_identity';

  /// Session lifetime: 30 days.
  static const sessionDuration = Duration(days: 30);

  final FlutterSecureStorage _storage;

  /// SHA-256 hex digest of a password. Public so tests can verify hashing.
  static String hashPassword(String password) =>
      sha256.convert(utf8.encode(password)).toString();

  /// True when an admin password has been set (first-run setup done).
  Future<bool> get hasAdminPassword async =>
      await _storage.read(key: _adminPasswordHashKey) != null;

  /// The admin username. This is the SINGLE source of truth for the admin
  /// login username: [verifyAdminCredentials] checks the username the user
  /// types against exactly this stored value, and the Settings
  /// change-credentials flow writes it with [setAdminUsername]. Changing
  /// it in Settings therefore changes the login username identically —
  /// the old username stops working immediately.
  Future<String> get adminUsername async =>
      await _storage.read(key: _adminUsernameKey) ?? 'المسؤول';

  Future<void> setAdminUsername(String username) async {
    await _storage.write(key: _adminUsernameKey, value: username);
  }

  /// Sets (or changes) the admin password. Stores only the SHA-256 hash.
  Future<void> setAdminPassword(String password) async {
    await _storage.write(
      key: _adminPasswordHashKey,
      value: hashPassword(password),
    );
  }

  /// Verifies a password against the stored hash.
  Future<bool> verifyAdminPassword(String password) async {
    final stored = await _storage.read(key: _adminPasswordHashKey);
    if (stored == null) return false;
    return stored == hashPassword(password);
  }

  /// Sets (or changes) the admin credentials. The username is stored in
  /// plain text; the password only as a SHA-256 hash.
  Future<void> setAdminCredentials({
    required String username,
    required String password,
  }) async {
    await _storage.write(key: _adminUsernameKey, value: username.trim());
    await setAdminPassword(password);
  }

  /// Verifies a username + password pair against the stored credentials.
  /// When no username was ever stored (legacy setup), the password alone
  /// decides, so existing installs keep working.
  Future<bool> verifyAdminCredentials({
    required String username,
    required String password,
  }) async {
    final storedUsername = await _storage.read(key: _adminUsernameKey);
    if (storedUsername != null && storedUsername != username.trim()) {
      return false;
    }
    return verifyAdminPassword(password);
  }

  /// Creates a new 30-day session token after a successful login.
  ///
  /// [method] records how the user logged in: 'admin', 'firebase' or
  /// 'telegram'. [identity] is the identifying label for that method
  /// (admin username, Firebase email, or Telegram @username / id).
  Future<void> createSession({String method = 'admin', String? identity}) async {
    final expiry = DateTime.now().add(sessionDuration);
    final token = base64Url.encode(
      utf8.encode('ent-clinic:${expiry.millisecondsSinceEpoch}'),
    );
    await _storage.write(key: _sessionTokenKey, value: token);
    await _storage.write(
      key: _sessionExpiryKey,
      value: expiry.millisecondsSinceEpoch.toString(),
    );
    await _storage.write(key: _sessionMethodKey, value: method);
    if (identity != null) {
      await _storage.write(key: _sessionIdentityKey, value: identity);
    } else {
      await _storage.delete(key: _sessionIdentityKey);
    }
  }

  /// Login method of the current session ('admin' / 'firebase' / 'telegram').
  Future<String?> get sessionMethod async =>
      _storage.read(key: _sessionMethodKey);

  /// Identity label of the current session (see [createSession]).
  Future<String?> get sessionIdentity async =>
      _storage.read(key: _sessionIdentityKey);

  /// True when a session token exists and its expiry is in the future.
  Future<bool> isValidSession() async {
    final token = await _storage.read(key: _sessionTokenKey);
    final expiryRaw = await _storage.read(key: _sessionExpiryKey);
    if (token == null || expiryRaw == null) return false;
    final expiryMs = int.tryParse(expiryRaw);
    if (expiryMs == null) return false;
    return DateTime.now().millisecondsSinceEpoch < expiryMs;
  }

  /// Clears the session (logout). The admin credentials are kept.
  Future<void> clearSession() async {
    await _storage.delete(key: _sessionTokenKey);
    await _storage.delete(key: _sessionExpiryKey);
    await _storage.delete(key: _sessionMethodKey);
    await _storage.delete(key: _sessionIdentityKey);
  }
}
