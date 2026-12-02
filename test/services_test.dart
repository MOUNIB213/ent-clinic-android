import 'package:ent_clinic/features/services/common_services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('commonServices', () {
    test('contains exactly the 10 specified common ENT services', () {
      expect(commonServices.length, 10);
      expect(
        commonServices.map((s) => s.name),
        [
          'كشف أولي',
          'كشف متابعة',
          'تنظيف الأذن',
          'إزالة شمع الأذن',
          'منظار الأنف',
          'منظار الحنجرة',
          'تخطيط السمع',
          'غسيل الجيوب الأنفية',
          'إزالة جسم غريب',
          'مراجعة بعد العملية',
        ],
      );
    });

    test('default prices match the spec (Algerian dinar)', () {
      final byName = {for (final s in commonServices) s.name: s.price};
      expect(byName['كشف أولي'], 2000);
      expect(byName['كشف متابعة'], 1000);
      expect(byName['تنظيف الأذن'], 1500);
      expect(byName['إزالة شمع الأذن'], 1500);
      expect(byName['منظار الأنف'], 2500);
      expect(byName['منظار الحنجرة'], 2500);
      expect(byName['تخطيط السمع'], 3000);
      expect(byName['غسيل الجيوب الأنفية'], 2000);
      expect(byName['إزالة جسم غريب'], 2000);
      expect(byName['مراجعة بعد العملية'], 1000);
    });

    test('all prices are positive and durations are positive', () {
      for (final service in commonServices) {
        expect(service.price, greaterThan(0));
        expect(service.durationMin, greaterThan(0));
      }
    });

    test('names are unique', () {
      final names = commonServices.map((s) => s.name).toList();
      expect(names.toSet().length, names.length);
    });
  });

  group('isCommonServiceAlreadyAdded', () {
    test('matches by exact trimmed name', () {
      expect(
        isCommonServiceAlreadyAdded('كشف أولي', ['كشف أولي', 'أخرى']),
        isTrue,
      );
      expect(
        isCommonServiceAlreadyAdded(' كشف أولي ', ['كشف أولي']),
        isTrue,
      );
      expect(
        isCommonServiceAlreadyAdded('كشف متابعة', ['كشف أولي']),
        isFalse,
      );
    });
  });
}
