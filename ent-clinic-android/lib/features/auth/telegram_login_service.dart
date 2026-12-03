import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

/// Telegram login via the bot deep-link one-time-code flow.
///
/// The web dashboard's Telegram Login Widget (a telegram.org script) cannot
/// render inside a Flutter app — it only renders when the page domain matches
/// a domain registered in BotFather — so this app uses the deep-link flow
/// instead:
///
/// 1. The app generates a random 6-digit code (valid 10 minutes) and stores
///    it locally in secure storage.
/// 2. The app opens `https://t.me/<botUsername>?start=<code>` in Telegram.
/// 3. The user presses Start in the bot chat; the bot receives
///    `/start <code>`.
/// 4. The app polls the Bot API `getUpdates` every 3 seconds (up to ~2.5
///    minutes) looking for a message whose text is `/start <code>`.
/// 5. On a match, the app creates a local session for that Telegram user.
///
/// HONEST LIMITATION — the bot token is stored on this device (entered in
/// Settings, saved in the `settings/clinic` document) because polling
/// `getUpdates` needs it. Anyone with the token can read the bot's updates
/// and send messages as the bot, so it must never be shared or committed.
/// There is no server component in this app to hide the token behind.
class TelegramLoginService {
  TelegramLoginService({
    FlutterSecureStorage? storage,
    this._client,
  }) : _storage = storage ?? const FlutterSecureStorage();

  static const _codeKey = 'telegram_login_code';
  static const _codeCreatedKey = 'telegram_login_code_created';

  /// A login code is valid for 10 minutes after generation.
  static const codeValidity = Duration(minutes: 10);

  /// How often to poll getUpdates while waiting for the user to press Start.
  static const pollInterval = Duration(seconds: 3);

  /// How long to keep polling before giving up (~2.5 minutes).
  static const pollTimeout = Duration(seconds: 150);

  final FlutterSecureStorage _storage;
  final http.Client? _client;

  /// Generates a random 6-digit code ('100000'–'999999').
  static String generateLoginCode([Random? random]) {
    final r = random ?? Random.secure();
    return (100000 + r.nextInt(900000)).toString();
  }

  /// Deep link that opens the bot chat with the code as the start payload.
  static String buildDeepLink(String botUsername, String code) =>
      'https://t.me/$botUsername?start=$code';

  /// Stores a freshly generated code with its creation time.
  Future<void> storeCode(String code) async {
    await _storage.write(key: _codeKey, value: code);
    await _storage.write(
      key: _codeCreatedKey,
      value: DateTime.now().millisecondsSinceEpoch.toString(),
    );
  }

  /// The stored code, or null when none was stored (or it expired).
  Future<String?> getStoredCode() async {
    final code = await _storage.read(key: _codeKey);
    if (code == null) return null;
    if (!await _isStoredCodeValid()) return null;
    return code;
  }

  Future<bool> _isStoredCodeValid() async {
    final raw = await _storage.read(key: _codeCreatedKey);
    final createdMs = int.tryParse(raw ?? '');
    if (createdMs == null) return false;
    final age = DateTime.now().millisecondsSinceEpoch - createdMs;
    return age >= 0 && age < codeValidity.inMilliseconds;
  }

  /// True when [code] matches the stored code and it has not expired.
  Future<bool> isCodeValid(String code) async {
    final stored = await getStoredCode();
    return stored != null && stored == code;
  }

  /// Discards the stored code (after a successful login, a cancel, or a
  /// timeout).
  Future<void> clearStoredCode() async {
    await _storage.delete(key: _codeKey);
    await _storage.delete(key: _codeCreatedKey);
  }

  /// Polls the Bot API until a `/start <code>` message arrives or the
  /// timeout elapses. Returns the matched Telegram user, or null on
  /// timeout / cancellation. Network errors on individual polls are
  /// ignored (transient connectivity) and polling continues.
  ///
  /// [shouldStop] is checked between polls so the UI can cancel waiting.
  Future<TelegramLoginMatch?> pollForLogin({
    required String botToken,
    required String code,
    Duration interval = pollInterval,
    Duration timeout = pollTimeout,
    bool Function()? shouldStop,
  }) async {
    final client = _client ?? http.Client();
    final ownsClient = _client == null;
    final deadline = DateTime.now().add(timeout);
    try {
      while (DateTime.now().isBefore(deadline)) {
        if (shouldStop?.call() ?? false) return null;
        try {
          final response = await client.get(
            Uri.parse('https://api.telegram.org/bot$botToken/getUpdates'),
          );
          if (response.statusCode == 200) {
            final match = findTelegramLoginMatch(
              jsonDecode(response.body) as Map<String, dynamic>,
              code,
            );
            if (match != null) return match;
          }
        } catch (_) {
          // Transient error (no network, ...): keep polling until timeout.
        }
        if (shouldStop?.call() ?? false) return null;
        await Future.delayed(interval);
      }
      return null;
    } finally {
      if (ownsClient) client.close();
    }
  }

  /// Scans a `getUpdates` response for a message whose text is exactly
  /// `/start <code>` and returns the sender, or null when there is none.
  /// Pure function — unit-testable without any network.
  static TelegramLoginMatch? findTelegramLoginMatch(
    Map<String, dynamic> updatesJson,
    String code,
  ) {
    final results = updatesJson['result'];
    if (results is! List) return null;
    for (final update in results) {
      if (update is! Map<String, dynamic>) continue;
      final message = update['message'];
      if (message is! Map<String, dynamic>) continue;
      if (message['text'] != '/start $code') continue;
      final from = message['from'];
      if (from is! Map<String, dynamic>) continue;
      final id = from['id'];
      if (id is! int) continue;
      return TelegramLoginMatch(
        userId: id,
        username: from['username'] as String?,
        firstName: from['first_name'] as String?,
      );
    }
    return null;
  }
}

/// A Telegram user who pressed Start with the login code.
class TelegramLoginMatch {
  const TelegramLoginMatch({
    required this.userId,
    this.username,
    this.firstName,
  });

  final int userId;
  final String? username;
  final String? firstName;

  /// Display label stored in the local session, e.g. '@mounib' or '123456'.
  String get identity =>
      username != null && username!.isNotEmpty ? '@$username' : '$userId';
}
