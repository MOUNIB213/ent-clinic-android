import 'package:ent_clinic/core/theme/app_theme.dart';
import 'package:ent_clinic/core/widgets/success_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SuccessOverlay', () {
    testWidgets('shows the message and a drawn check', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: SuccessOverlay(message: 'تم الحفظ بنجاح'),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('تم الحفظ بنجاح'), findsOneWidget);
      // The check is drawn by a CustomPainter, not a widget.
      expect(find.byType(CustomPaint), findsWidgets);
    });

    testWidgets('showSuccessCheck auto-dismisses after a moment',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () =>
                      showSuccessCheck(context, 'تم تسجيل الدفعة.'),
                  child: const Text('حفظ'),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('حفظ'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('تم تسجيل الدفعة.'), findsOneWidget);

      // Auto-dismiss timer (1600 ms) fires, then the pop transition.
      await tester.pump(const Duration(milliseconds: 1700));
      await tester.pumpAndSettle();
      expect(find.text('تم تسجيل الدفعة.'), findsNothing);
    });

    testWidgets('action button runs onAction and dismisses', (tester) async {
      var called = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () => showSuccessCheck(
                    context,
                    'تم حفظ الوصفة بنجاح',
                    actionLabel: 'فتح',
                    onAction: () async {
                      called = true;
                    },
                  ),
                  child: const Text('حفظ'),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('حفظ'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('تم حفظ الوصفة بنجاح'), findsOneWidget);

      await tester.tap(find.text('فتح'));
      await tester.pumpAndSettle();
      expect(called, isTrue);
      expect(find.text('تم حفظ الوصفة بنجاح'), findsNothing);
    });
  });
}
