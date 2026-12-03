import 'package:ent_clinic/core/theme/app_theme.dart';
import 'package:ent_clinic/core/theme/theme_controller.dart';
import 'package:ent_clinic/core/widgets/clinic_app_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// ---------------------------------------------------------------------------
// In-memory stand-in for the flutter_secure_storage platform channel
// (same pattern as test/auth_test.dart).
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

void main() {
  group('AppTheme', () {
    test('light theme is blue + white', () {
      final light = AppTheme.light;
      expect(light.brightness, Brightness.light);
      expect(light.colorScheme.primary, const Color(0xFF0E63C8));
      expect(light.colorScheme.surface, Colors.white);
      expect(light.colorScheme.onSurface, const Color(0xFF16233A));
    });

    test('dark theme is Claude Code warm charcoal + orange', () {
      final dark = AppTheme.dark;
      expect(dark.brightness, Brightness.dark);
      expect(dark.colorScheme.primary, const Color(0xFFD97757));
      expect(dark.colorScheme.surface, const Color(0xFF262624));
      expect(dark.colorScheme.onSurface, const Color(0xFFF5F4F0));
      // Warm, not blue-black.
      expect(dark.scaffoldBackgroundColor, const Color(0xFF1E1E1E));
    });

    testWidgets('successColor follows the theme accent', (tester) async {
      Color? lightSuccess;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: ThemeMode.light,
          home: Builder(
            builder: (context) {
              lightSuccess = AppTheme.successColor(context);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(lightSuccess, const Color(0xFF0E63C8));

      Color? darkSuccess;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: ThemeMode.dark,
          home: Builder(
            builder: (context) {
              darkSuccess = AppTheme.successColor(context);
              return const SizedBox();
            },
          ),
        ),
      );
      // The theme transition animates; settle it before reading the color.
      await tester.pumpAndSettle();
      expect(darkSuccess, const Color(0xFFD97757));
    });
  });

  group('ThemeController', () {
    setUp(() {
      _secureStore.clear();
      _installSecureStorageMock();
    });

    test('parseMode falls back to system for unknown values', () {
      expect(ThemeController.parseMode('dark'), ThemeMode.dark);
      expect(ThemeController.parseMode('light'), ThemeMode.light);
      expect(ThemeController.parseMode('system'), ThemeMode.system);
      expect(ThemeController.parseMode('bogus'), ThemeMode.system);
      expect(ThemeController.parseMode(null), ThemeMode.system);
    });

    test('setMode persists and load restores it', () async {
      final controller = ThemeController();
      await controller.load();
      expect(controller.mode, ThemeMode.system);

      await controller.setMode(ThemeMode.dark);
      expect(controller.mode, ThemeMode.dark);

      final again = ThemeController();
      await again.load();
      expect(again.mode, ThemeMode.dark);
    });
  });

  group('ClinicAppBar', () {
    testWidgets('renders clinic name and section title, slim height',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            appBar: ClinicAppBar(
              clinicName: 'عيادة النور',
              sectionTitle: 'المواعيد',
            ),
            body: SizedBox(),
          ),
        ),
      );
      expect(find.text('عيادة النور'), findsOneWidget);
      expect(find.text('المواعيد'), findsOneWidget);
      final appBar =
          tester.widget<ClinicAppBar>(find.byType(ClinicAppBar));
      expect(appBar.preferredSize.height, 56);
    });

    testWidgets('offline badge appears when requested', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            appBar: ClinicAppBar(
              clinicName: 'عيادة النور',
              sectionTitle: 'المواعيد',
              showOffline: true,
            ),
            body: SizedBox(),
          ),
        ),
      );
      expect(find.byIcon(Icons.cloud_off_rounded), findsOneWidget);
    });
  });
}
