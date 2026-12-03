import 'dart:convert';

import 'package:ent_clinic/core/errors/firebase_unavailable_exception.dart';
import 'package:ent_clinic/core/firebase/firebase_bootstrap.dart';
import 'package:ent_clinic/core/services/session_service.dart';
import 'package:ent_clinic/features/auth/auth_service.dart';
import 'package:ent_clinic/features/auth/login_screen.dart';
import 'package:ent_clinic/features/auth/telegram_login_service.dart';
import 'package:ent_clinic/models/clinic_settings.dart';
import 'package:ent_clinic/repositories/settings_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

// ---------------------------------------------------------------------------
// In-memory stand-in for the flutter_secure_storage platform channel.
// ---------------------------------------------------------------------------
final Map<String, String> _secureStore = {};

void _installSecureStorageMock() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
    (MethodCall call) async {
      final args = (call.arguments as Map?)?.cast<String, dynamic>() ?? {};
      final key = args['key'] as String?;
      switch (call.method) {
        case 'read':
          return _secureStore[key];
        case 'write':
          _secureStore[key!] = args['value'] as String;
          return null;
        case 'delete':
          _secureStore.remove(key);
          return null;
        case 'deleteAll':
          _secureStore.clear();
          return null;
        case 'readAll':
          return Map<String, String>.from(_secureStore);
        case 'containsKey':
          return _secureStore.containsKey(key);
        default:
          return null;
      }
    },
  );
}

class _FakeSettingsRepository implements SettingsRepository {
  _FakeSettingsRepository(this.settings);

  final ClinicSettings settings;

  @override
  Future<ClinicSettings> get() async => settings;

  @override
  Stream<ClinicSettings> watch() => Stream.value(settings);

  @override
  Future<void> save(ClinicSettings settings) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  _installSecureStorageMock();

  setUp(() => _secureStore.clear());

  group('SessionService — admin hash + session', () {
    test('hashPassword is a stable SHA-256 hex digest', () {
      final hash = SessionService.hashPassword('secret123');
      expect(hash, SessionService.hashPassword('secret123'));
      expect(hash.length, 64);
      expect(hash, isNot(contains('secret123')));
      expect(
        SessionService.hashPassword('other'),
        isNot(SessionService.hashPassword('secret123')),
      );
    });

    test('admin credentials: set, verify, wrong password rejected', () async {
      final sessions = SessionService(storage: const FlutterSecureStorage());
      expect(await sessions.hasAdminPassword, isFalse);

      await sessions.setAdminCredentials(username: 'admin', password: 's3cret');
      expect(await sessions.hasAdminPassword, isTrue);
      expect(await sessions.adminUsername, 'admin');
      expect(
        await sessions.verifyAdminCredentials(
          username: 'admin',
          password: 's3cret',
        ),
        isTrue,
      );
      expect(
        await sessions.verifyAdminCredentials(
          username: 'admin',
          password: 'wrong',
        ),
        isFalse,
      );
      expect(
        await sessions.verifyAdminCredentials(
          username: 'someone-else',
          password: 's3cret',
        ),
        isFalse,
      );
    });

    test('session is valid after creation and invalid after expiry', () async {
      const storage = FlutterSecureStorage();
      final sessions = SessionService(storage: storage);
      expect(await sessions.isValidSession(), isFalse);

      await sessions.createSession(method: 'admin', identity: 'admin');
      expect(await sessions.isValidSession(), isTrue);
      expect(await sessions.sessionMethod, 'admin');
      expect(await sessions.sessionIdentity, 'admin');

      // Simulate the 30 days passing by moving the stored expiry to the past.
      final past = DateTime.now()
          .subtract(const Duration(days: 31))
          .millisecondsSinceEpoch
          .toString();
      await storage.write(key: 'session_expiry', value: past);
      expect(await sessions.isValidSession(), isFalse);
    });

    test('clearSession ends the session but keeps admin credentials', () async {
      final sessions = SessionService(storage: const FlutterSecureStorage());
      await sessions.setAdminCredentials(username: 'admin', password: 's3cret');
      await sessions.createSession();
      await sessions.clearSession();
      expect(await sessions.isValidSession(), isFalse);
      expect(await sessions.sessionMethod, isNull);
      expect(await sessions.hasAdminPassword, isTrue);
    });
  });

  group('AuthService — admin + session method', () {
    test('setupAdmin creates an admin session; loginAdmin verifies it',
        () async {
      final auth = AuthService(
        sessions: SessionService(storage: const FlutterSecureStorage()),
      );
      expect(await auth.needsAdminSetup, isTrue);

      await auth.setupAdmin(username: 'boss', password: 'pass1234');
      expect(await auth.needsAdminSetup, isFalse);
      expect(await auth.hasValidSession, isTrue);
      final current = await auth.currentSession();
      expect(current.method, LoginMethod.admin);
      expect(current.identity, 'boss');

      expect(
        await auth.loginAdmin(username: 'boss', password: 'nope'),
        isFalse,
      );
      expect(
        await auth.loginAdmin(username: 'boss', password: 'pass1234'),
        isTrue,
      );

      await auth.logout();
      expect(await auth.hasValidSession, isFalse);
    });

    test('loginWithTelegram records method telegram + @username', () async {
      final auth = AuthService(
        sessions: SessionService(storage: const FlutterSecureStorage()),
      );
      await auth.loginWithTelegram(
        const TelegramLoginMatch(userId: 123, username: 'mounib'),
      );
      expect(await auth.hasValidSession, isTrue);
      final current = await auth.currentSession();
      expect(current.method, LoginMethod.telegram);
      expect(current.identity, '@mounib');
    });

    test('loginWithEmail throws FirebaseUnavailableException when Firebase is down',
        () async {
      final auth = AuthService(
        sessions: SessionService(storage: const FlutterSecureStorage()),
      );
      await expectLater(
        auth.loginWithEmail(email: 'a@b.com', password: 'x'),
        throwsA(isA<FirebaseUnavailableException>()),
      );
    });
  });

  group('ensureAnonymousAuth', () {
    test('is a no-op that never throws when Firebase is unavailable',
        () async {
      // initFirebase() never runs in tests, so Firebase is unavailable
      // and the helper must return immediately without touching
      // FirebaseAuth.instance.
      await ensureAnonymousAuth();
      await ensureAnonymousAuth();
    });

    test('admin and Telegram logins work when Firebase is unavailable',
        () async {
      // These paths fire-and-forget ensureAnonymousAuth(); with Firebase
      // unavailable it must be invisible to the login flow.
      final auth = AuthService(
        sessions: SessionService(storage: const FlutterSecureStorage()),
      );
      await auth.setupAdmin(username: 'boss', password: 'pass1234');
      expect(await auth.hasValidSession, isTrue);
      await auth.logout();

      await auth.loginWithTelegram(
        const TelegramLoginMatch(userId: 7, username: 'doc'),
      );
      expect(await auth.hasValidSession, isTrue);
    });
  });

  group('AuthService.firebaseAuthErrorMessage', () {
    test('maps FirebaseAuthException codes to Arabic messages', () {
      expect(
        AuthService.firebaseAuthErrorMessage('wrong-password'),
        'البريد الإلكتروني أو كلمة السر غير صحيحة.',
      );
      expect(
        AuthService.firebaseAuthErrorMessage('user-not-found'),
        'البريد الإلكتروني أو كلمة السر غير صحيحة.',
      );
      expect(
        AuthService.firebaseAuthErrorMessage('invalid-credential'),
        'البريد الإلكتروني أو كلمة السر غير صحيحة.',
      );
      expect(
        AuthService.firebaseAuthErrorMessage('invalid-email'),
        'البريد الإلكتروني غير صالح.',
      );
      expect(
        AuthService.firebaseAuthErrorMessage('user-disabled'),
        contains('موقوف'),
      );
      expect(
        AuthService.firebaseAuthErrorMessage('network-request-failed'),
        contains('الشبكة'),
      );
      expect(
        AuthService.firebaseAuthErrorMessage('something-new'),
        contains('تعذر تسجيل الدخول'),
      );
    });
  });

  group('TelegramLoginService', () {
    test('generateLoginCode is a 6-digit number', () {
      for (var i = 0; i < 20; i++) {
        final code = TelegramLoginService.generateLoginCode();
        expect(code.length, 6);
        expect(int.tryParse(code), isNotNull);
        expect(int.parse(code), greaterThanOrEqualTo(100000));
      }
    });

    test('buildDeepLink points at the bot with the code as start payload', () {
      expect(
        TelegramLoginService.buildDeepLink('myclinicbot', '123456'),
        'https://t.me/myclinicbot?start=123456',
      );
    });

    test('stored code is valid, then expires / can be cleared', () async {
      final service = TelegramLoginService(
        storage: const FlutterSecureStorage(),
      );
      await service.storeCode('654321');
      expect(await service.getStoredCode(), '654321');
      expect(await service.isCodeValid('654321'), isTrue);
      expect(await service.isCodeValid('111111'), isFalse);
      await service.clearStoredCode();
      expect(await service.getStoredCode(), isNull);
    });

    test('findTelegramLoginMatch finds /start <code> and ignores the rest',
        () {
      final updates = {
        'ok': true,
        'result': [
          {
            'update_id': 1,
            'message': {
              'text': '/start 999999',
              'from': {'id': 111, 'username': 'other'},
            },
          },
          {
            'update_id': 2,
            'message': {'text': 'hello', 'from': {'id': 222}},
          },
          {
            'update_id': 3,
            'message': {
              'text': '/start 123456',
              'from': {
                'id': 777,
                'username': 'mounib',
                'first_name': 'Mounib',
              },
            },
          },
        ],
      };
      final match =
          TelegramLoginService.findTelegramLoginMatch(updates, '123456');
      expect(match, isNotNull);
      expect(match!.userId, 777);
      expect(match.username, 'mounib');
      expect(match.identity, '@mounib');

      expect(
        TelegramLoginService.findTelegramLoginMatch(updates, '000000'),
        isNull,
      );
      expect(
        TelegramLoginService.findTelegramLoginMatch({'result': []}, '123456'),
        isNull,
      );
      expect(
        TelegramLoginService.findTelegramLoginMatch({}, '123456'),
        isNull,
      );
    });

    test('pollForLogin returns the match from a mocked getUpdates', () async {
      final client = MockClient((http.Request request) async {
        expect(request.url.host, 'api.telegram.org');
        expect(request.url.path, contains('getUpdates'));
        return http.Response(
          jsonEncode({
            'ok': true,
            'result': [
              {
                'update_id': 5,
                'message': {
                  'text': '/start 424242',
                  'from': {'id': 42, 'username': 'doc'},
                },
              },
            ],
          }),
          200,
        );
      });
      final service = TelegramLoginService(client: client);
      final match = await service.pollForLogin(
        botToken: 'token',
        code: '424242',
        interval: const Duration(milliseconds: 10),
        timeout: const Duration(seconds: 5),
      );
      expect(match, isNotNull);
      expect(match!.userId, 42);
      expect(match.username, 'doc');
    });

    test('pollForLogin returns null on timeout with empty updates', () async {
      final client = MockClient(
        (_) async => http.Response(jsonEncode({'ok': true, 'result': []}), 200),
      );
      final service = TelegramLoginService(client: client);
      final match = await service.pollForLogin(
        botToken: 'token',
        code: '424242',
        interval: const Duration(milliseconds: 10),
        timeout: const Duration(milliseconds: 100),
      );
      expect(match, isNull);
    });

    test('pollForLogin keeps polling through transient network errors',
        () async {
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        if (calls == 1) throw http.ClientException('no network');
        return http.Response(
          jsonEncode({
            'ok': true,
            'result': [
              {
                'update_id': 9,
                'message': {
                  'text': '/start 777777',
                  'from': {'id': 9},
                },
              },
            ],
          }),
          200,
        );
      });
      final service = TelegramLoginService(client: client);
      final match = await service.pollForLogin(
        botToken: 'token',
        code: '777777',
        interval: const Duration(milliseconds: 10),
        timeout: const Duration(seconds: 5),
      );
      expect(match, isNotNull);
      expect(match!.userId, 9);
      expect(match.identity, '9');
    });
  });

  group('LoginScreen widget', () {
    Future<void> pumpLogin(
      WidgetTester tester, {
      ClinicSettings settings = const ClinicSettings(),
      required void Function() onLoggedIn,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: LoginScreen(
            onLoggedIn: onLoggedIn,
            authService: AuthService(
              sessions: SessionService(storage: const FlutterSecureStorage()),
            ),
            settingsRepository: _FakeSettingsRepository(settings),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('first run shows admin setup; Telegram hidden without a bot',
        (tester) async {
      var loggedIn = false;
      await pumpLogin(tester, onLoggedIn: () => loggedIn = true);

      expect(find.text('إعداد أول مرة: اختر اسم مستخدم وكلمة مرور للمسؤول'),
          findsOneWidget);
      expect(find.text('الدخول بالبريد الإلكتروني'), findsWidgets);
      expect(find.text('الدخول عبر تلغرام'), findsNothing);

      await tester.enterText(find.byType(TextField).at(0), 'admin');
      await tester.enterText(find.byType(TextField).at(1), 'pass1234');
      await tester.enterText(find.byType(TextField).at(2), 'pass1234');
      await tester.tap(find.text('حفظ كلمة المرور'));
      await tester.pumpAndSettle();
      expect(loggedIn, isTrue);
    });

    testWidgets('Telegram button appears when bot is configured in Settings',
        (tester) async {
      await pumpLogin(
        tester,
        settings: const ClinicSettings(
          telegramBotUsername: 'myclinicbot',
          telegramBotToken: '123:token',
        ),
        onLoggedIn: () {},
      );
      // Section title + button share the label, so both are found.
      expect(find.text('الدخول عبر تلغرام'), findsNWidgets(2));
      // The honest note about the token living on the device is shown.
      expect(find.textContaining('رمز البوت'), findsOneWidget);
    });

    testWidgets('wrong admin password shows an Arabic error', (tester) async {
      final sessions = SessionService(storage: const FlutterSecureStorage());
      await sessions.setAdminCredentials(username: 'admin', password: 'right');
      var loggedIn = false;
      await tester.pumpWidget(
        MaterialApp(
          home: LoginScreen(
            onLoggedIn: () => loggedIn = true,
            authService: AuthService(sessions: sessions),
            settingsRepository:
                _FakeSettingsRepository(const ClinicSettings()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('تسجيل الدخول'), findsOneWidget);
      await tester.enterText(find.byType(TextField).at(0), 'admin');
      await tester.enterText(find.byType(TextField).at(1), 'wrong');
      await tester.tap(find.text('دخول'));
      await tester.pumpAndSettle();
      expect(loggedIn, isFalse);
      expect(find.text('اسم المستخدم أو كلمة المرور غير صحيحة.'), findsOneWidget);
    });
  });
}
