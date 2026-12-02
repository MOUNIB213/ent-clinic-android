import '../../models/inventory_item.dart';
import '../../core/utils/date_utils.dart';

/// Expiry state of an inventory item, relative to a reference date.
enum ExpiryStatus { ok, expiringSoon, expired }

/// Classifies [item] by its expiry date:
/// * empty/unparsable expiry → [ExpiryStatus.ok] (no expiry to warn about).
/// * expiry before today → [ExpiryStatus.expired].
/// * expiry within the next 30 days (inclusive) → [ExpiryStatus.expiringSoon].
/// * otherwise → [ExpiryStatus.ok].
ExpiryStatus expiryStatus(InventoryItem item, {DateTime? now}) {
  final expiry = parseDate(item.expiryDate);
  if (expiry == null) return ExpiryStatus.ok;
  final ref = now ?? DateTime.now();
  final today = DateTime(ref.year, ref.month, ref.day);
  final exp = DateTime(expiry.year, expiry.month, expiry.day);
  if (exp.isBefore(today)) return ExpiryStatus.expired;
  if (exp.difference(today).inDays <= 30) return ExpiryStatus.expiringSoon;
  return ExpiryStatus.ok;
}

/// Alert counts for the inventory summary strip.
({int lowStock, int expired, int expiringSoon}) inventoryAlertCounts(
  List<InventoryItem> items, {
  DateTime? now,
}) {
  var lowStock = 0;
  var expired = 0;
  var expiringSoon = 0;
  for (final item in items) {
    if (item.isLowStock) lowStock++;
    switch (expiryStatus(item, now: now)) {
      case ExpiryStatus.expired:
        expired++;
      case ExpiryStatus.expiringSoon:
        expiringSoon++;
      case ExpiryStatus.ok:
        break;
    }
  }
  return (lowStock: lowStock, expired: expired, expiringSoon: expiringSoon);
}

/// Filters inventory items by free-text [query] (name, unit or notes),
/// [category] ('medicine' | 'supply' | 'all'), and — when [alertsOnly] is
/// true — keeps only items that are low-stock, expired, or expiring soon.
List<InventoryItem> filterInventoryItems(
  List<InventoryItem> items, {
  String query = '',
  String category = 'all',
  bool alertsOnly = false,
  DateTime? now,
}) {
  final q = query.trim();
  return items.where((item) {
    if (category != 'all' && item.category != category) return false;
    if (alertsOnly) {
      final status = expiryStatus(item, now: now);
      if (!item.isLowStock &&
          status != ExpiryStatus.expired &&
          status != ExpiryStatus.expiringSoon) {
        return false;
      }
    }
    if (q.isEmpty) return true;
    return item.name.contains(q) ||
        item.unit.contains(q) ||
        item.notes.contains(q);
  }).toList();
}

/// Arabic label for an inventory category value.
String inventoryCategoryLabel(String category) =>
    category == 'medicine' ? 'دواء' : 'مستلزم';
