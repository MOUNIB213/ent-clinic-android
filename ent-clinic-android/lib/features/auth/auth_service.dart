import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

import '../../core/errors/firebase_unavailable_exception.dart';
import '../../core/firebase/firebase_bootstrap.dart';
import '../../core/firebase/firebase_options.dart';
import '../../core/services/session_service.dart';
import 'telegram_login_service.dart';

/// How the current user logged in. Stored with the local session.
enum LoginMethod {
  admin,
  firebase,
  telegram;

  String get storageValue => name;

  static LoginMethod? fromStorageValue(String? value) {
    for (final method in LoginMethod.values) {
      if (method.name == value) return method;
    }
    return null;
  }
}

/// Thrown by [AuthService.loginWithEmail] with an Arabic message when the
/// Firebase sign-in fails for a reason the user can act on.
class FirebaseLoginException implements Exception {
  FirebaseLoginException(this.message);

  final String message;

  @override
  String toString() => 'FirebaseLoginException: $message';
}

/// Central authentication service used by the app shell ([AuthGate] in
/// app.dart) and the login screen.
///
/// All three login methods end in the same place: a 30-day local session
/// (see [SessionService]) tagged with its [LoginMethod] and identity, so
/// the session survives app restarts until expiry or logout. Logout ends
/// the session and signs out of Firebase as well.
class AuthService {
  AuthService({
    SessionService? sessions,
    this._firebaseAuth,
    TelegramLoginService? telegram,
  })  : _sessions = sessions ?? SessionService(),
        _telegram = telegram ?? TelegramLoginService();

  final SessionService _sessions;
  final FirebaseAuth? _firebaseAuth;
  final TelegramLoginService _telegram;

  TelegramLoginService get telegram => _telegram;

  // Lazily resolved so unit tests that never touch Firebase Auth do not
  // need Firebase to be initialized.
  FirebaseAuth get _auth => _firebaseAuth ?? FirebaseAuth.instance;

  /// True when a non-expired local session exists (any login method).
  Future<bool> get hasValidSession => _sessions.isValidSession();

  /// True when no admin credentials exist yet — the login screen must show
  /// first-run setup instead of the login form.
  Future<bool> get needsAdminSetup async =>
      !await _sessions.hasAdminPassword;

  /// Login method + identity of the current session, if any.
  Future<({LoginMethod? method, String? identity})> currentSession() async {
    final method = LoginMethod.fromStorageValue(
      await _sessions.sessionMethod,
    );
    final identity = await _sessions.sessionIdentity;
    return (method: method, identity: identity);
  }

  /// First-run setup: stores the admin username + password hash and creates
  /// a session immediately, so the admin is logged in right away.
  Future<void> setupAdmin({
    required String username,
    required String password,
  }) async {
    await _sessions.setAdminCredentials(
      username: username,
      password: password,
    );
    await _sessions.createSession(
      method: LoginMethod.admin.storageValue,
      identity: username.trim(),
    );
    // Admin sessions are local-only: authenticate Firebase in the
    // background so Firestore/Storage work under authenticated-only rules.
    // Best-effort and never awaited here — login must not wait on it.
    unawaited(ensureAnonymousAuth());
  }

  /// Admin login: verifies the username + password against the stored
  /// credentials and creates a 30-day session. Returns false (no throw)
  /// when the credentials are wrong.
  Future<bool> loginAdmin({
    required String username,
    required String password,
  }) async {
    final ok = await _sessions.verifyAdminCredentials(
      username: username,
      password: password,
    );
    if (!ok) return false;
    await _sessions.createSession(
      method: LoginMethod.admin.storageValue,
      identity: username.trim(),
    );
    // See setupAdmin: admin sessions are local-only.
    unawaited(ensureAnonymousAuth());
    return true;
  }

  /// Firebase email/password login.
  ///
  /// Accounts are created in the Firebase console (Authentication → Add
  /// user). There is deliberately NO public self-signup UI anywhere.
  /// On success a local session tagged method 'firebase' with the email is
  /// created. Throws [FirebaseUnavailableException] when Firebase did not
  /// initialize, and [FirebaseLoginException] (Arabic message) on a
  /// sign-in failure.
  Future<void> loginWithEmail({
    required String email,
    required String password,
  }) async {
    if (!firebaseAvailable) throw FirebaseUnavailableException();
    try {
      await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw FirebaseLoginException(firebaseAuthErrorMessage(e.code));
    }
    await _sessions.createSession(
      method: LoginMethod.firebase.storageValue,
      identity: email.trim(),
    );
  }

  /// Telegram deep-link login: called with the user matched by polling
  /// `getUpdates` for `/start <code>`. Creates a local session tagged
  /// method 'telegram' with the Telegram user id / @username.
  Future<void> loginWithTelegram(TelegramLoginMatch match) async {
    await _sessions.createSession(
      method: LoginMethod.telegram.storageValue,
      identity: match.identity,
    );
    // See setupAdmin: Telegram sessions are local-only.
    unawaited(ensureAnonymousAuth());
  }

  /// Logout: ends the local session (all methods) and signs out of
  /// Firebase Auth when it is available. Failures signing out of Firebase
  /// never block the local logout.
  Future<void> logout() async {
    await _sessions.clearSession();
    if (firebaseAvailable) {
      try {
        await _auth.signOut();
      } catch (_) {
        // Local session is already cleared; Firebase sign-out is best-effort.
      }
    }
  }

  /// Maps a [FirebaseAuthException] code to an Arabic message for the user.
  /// Pure function — unit-testable without Firebase.
  static String firebaseAuthErrorMessage(String code) {
    switch (code) {
      case 'wrong-password':
      case 'user-not-found':
      case 'invalid-credential':
        return 'البريد الإلكتروني أو كلمة السر غير صحيحة.';
      case 'invalid-email':
        return 'البريد الإلكتروني غير صالح.';
      case 'user-disabled':
        return 'هذا الحساب موقوف. تواصل مع المسؤول.';
      case 'network-request-failed':
        return 'تعذر الاتصال بالشبكة. تحقق من الاتصال وحاول مجدداً.';
      case 'too-many-requests':
        return 'محاولات كثيرة جداً. انتظر قليلاً ثم حاول مجدداً.';
      case 'operation-not-allowed':
        return 'تسجيل الدخول بالبريد الإلكتروني غير مفعّل في Firebase.';
      default:
        return 'تعذر تسجيل الدخول. حاول مجدداً.';
    }
  }
}
