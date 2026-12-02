import 'package:ent_clinic/core/services/session_service.dart';
import 'package:ent_clinic/core/utils/date_utils.dart';
import 'package:ent_clinic/core/utils/format_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ageFromBirthDate', () {
    test('computes full years', () {
      expect(ageFromBirthDate('1990-05-12', DateTime(2026, 12, 2)), 36);
      // Birthday not reached yet this year.
      expect(ageFromBirthDate('1990-12-15', DateTime(2026, 12, 2)), 35);
      // Birthday today.
      expect(ageFromBirthDate('2000-12-02', DateTime(2026, 12, 2)), 26);
    });

    test('returns 0 for empty or invalid input', () {
      expect(ageFromBirthDate(''), 0);
      expect(ageFromBirthDate('not-a-date'), 0);
    });
  });

  group('phoneToInternational', () {
    test('leading 0 becomes 213', () {
      expect(phoneToInternational('0550123456'), '213550123456');
      expect(phoneToInternational('0661234567'), '213661234567');
    });

    test('already international numbers are unchanged', () {
      expect(phoneToInternational('213550123456'), '213550123456');
      expect(phoneToInternational('+213550123456'), '213550123456');
    });

    test('empty input stays empty', () {
      expect(phoneToInternational(''), '');
    });

    test('spaces and dashes are stripped', () {
      expect(phoneToInternational('0550 12 34 56'), '213550123456');
    });
  });

  group('formatCurrency', () {
    test('formats with default د.ج currency', () {
      final formatted = formatCurrency(1500);
      expect(formatted, contains('1,500'));
      expect(formatted, endsWith('د.ج'));
    });

    test('respects a custom currency label', () {
      expect(formatCurrency(2000, currency: 'DA'), contains('DA'));
    });

    test('handles zero', () {
      expect(formatCurrency(0), contains('0'));
    });
  });

  group('date helpers', () {
    test('todayString returns YYYY-MM-DD', () {
      expect(todayString(DateTime(2026, 12, 2)), '2026-12-02');
      expect(todayString(DateTime(2026, 1, 5)), '2026-01-05');
    });

    test('monthKey returns YYYY-MM', () {
      expect(monthKey(DateTime(2026, 12, 2)), '2026-12');
      expect(monthKey(DateTime(2026, 3, 9)), '2026-03');
    });

    test('formatDate / parseDate round-trip', () {
      final date = DateTime(2026, 12, 2);
      expect(parseDate(formatDate(date)), date);
      expect(parseDate(''), isNull);
      expect(parseDate('garbage'), isNull);
    });
  });

  group('whatsappUrl', () {
    test('builds a wa.me link with the international number', () {
      expect(whatsappUrl('0550123456'), 'https://wa.me/213550123456');
      expect(
        whatsappUrl('0550123456', 'تذكير بموعدك غداً'),
        startsWith('https://wa.me/213550123456?text='),
      );
    });
  });

  group('SessionService.hashPassword', () {
    test('is a deterministic SHA-256 hex digest, never the plaintext', () {
      final hash = SessionService.hashPassword('secret123');
      expect(hash, isNot('secret123'));
      expect(hash.length, 64);
      expect(hash, SessionService.hashPassword('secret123'));
      expect(hash, isNot(SessionService.hashPassword('different')));
    });
  });
}
