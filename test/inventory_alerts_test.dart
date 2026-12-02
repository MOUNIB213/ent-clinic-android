import 'package:ent_clinic/features/inventory/inventory_alerts.dart';
import 'package:ent_clinic/models/inventory_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Reference date: 2026-12-02.
  final now = DateTime(2026, 12, 2);

  const lowStock = InventoryItem(
    id: 'a',
    name: 'قطن طبي',
    category: 'supply',
    quantity: 2,
    minQuantity: 5,
    unit: 'علبة',
  );
  const expired = InventoryItem(
    id: 'b',
    name: 'قطرة أذن',
    category: 'medicine',
    quantity: 10,
    minQuantity: 2,
    unit: 'قارورة',
    expiryDate: '2026-11-01',
  );
  const expiringSoon = InventoryItem(
    id: 'c',
    name: 'مضاد حيوي',
    category: 'medicine',
    quantity: 10,
    minQuantity: 2,
    unit: 'علبة',
    expiryDate: '2026-12-20',
  );
  const fine = InventoryItem(
    id: 'd',
    name: 'قفازات',
    category: 'supply',
    quantity: 50,
    minQuantity: 10,
    unit: 'علبة',
    expiryDate: '2027-06-01',
  );
  const noExpiry = InventoryItem(
    id: 'e',
    name: 'ملعقة خشبية',
    category: 'supply',
    quantity: 3,
    minQuantity: 3,
    unit: 'قطعة',
  );

  final items = [lowStock, expired, expiringSoon, fine, noExpiry];

  group('expiryStatus', () {
    test('expired when the expiry date is in the past', () {
      expect(expiryStatus(expired, now: now), ExpiryStatus.expired);
    });

    test('expiring soon within 30 days, including day 30', () {
      expect(expiryStatus(expiringSoon, now: now), ExpiryStatus.expiringSoon);
      const boundary = InventoryItem(
        id: 'x',
        name: 'دواء',
        expiryDate: '2027-01-01', // exactly 30 days after 2026-12-02
      );
      expect(expiryStatus(boundary, now: now), ExpiryStatus.expiringSoon);
    });

    test('ok beyond 30 days and when no expiry date is set', () {
      expect(expiryStatus(fine, now: now), ExpiryStatus.ok);
      expect(expiryStatus(noExpiry, now: now), ExpiryStatus.ok);
    });
  });

  group('inventoryAlertCounts', () {
    test('counts low-stock, expired and expiring-soon items', () {
      final counts = inventoryAlertCounts(items, now: now);
      // lowStock (2 <= 5) and noExpiry (3 <= 3) are low-stock.
      expect(counts.lowStock, 2);
      expect(counts.expired, 1);
      expect(counts.expiringSoon, 1);
    });

    test('all zero for a healthy list', () {
      expect(
        inventoryAlertCounts([fine], now: now),
        (lowStock: 0, expired: 0, expiringSoon: 0),
      );
    });
  });

  group('InventoryItem.isLowStock', () {
    test('true at or below the minimum, false above it', () {
      expect(lowStock.isLowStock, isTrue);
      expect(noExpiry.isLowStock, isTrue); // 3 <= 3
      expect(fine.isLowStock, isFalse);
    });
  });

  group('filterInventoryItems', () {
    test('alertsOnly keeps only low-stock / expired / expiring items', () {
      final filtered = filterInventoryItems(items, alertsOnly: true, now: now);
      expect(filtered.map((i) => i.id), containsAll(['a', 'b', 'c', 'e']));
      expect(filtered.map((i) => i.id), isNot(contains('d')));
    });

    test('category filter', () {
      expect(
        filterInventoryItems(items, category: 'medicine').map((i) => i.id),
        ['b', 'c'],
      );
      expect(
        filterInventoryItems(items, category: 'supply').map((i) => i.id),
        ['a', 'd', 'e'],
      );
    });

    test('free-text search matches name, unit or notes', () {
      expect(
        filterInventoryItems(items, query: 'قطن').map((i) => i.id),
        ['a'],
      );
      expect(
        filterInventoryItems(items, query: 'قارورة').map((i) => i.id),
        ['b'],
      );
    });

    test('combines alertsOnly with a search query', () {
      final filtered = filterInventoryItems(
        items,
        query: 'قطرة',
        alertsOnly: true,
        now: now,
      );
      expect(filtered.map((i) => i.id), ['b']);
    });
  });

  group('inventoryCategoryLabel', () {
    test('Arabic labels', () {
      expect(inventoryCategoryLabel('medicine'), 'دواء');
      expect(inventoryCategoryLabel('supply'), 'مستلزم');
    });
  });
}
