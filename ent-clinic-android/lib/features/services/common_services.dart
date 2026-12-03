/// Common ENT services offered as one-tap additions on the services screen.
///
/// The prices below are DEFAULTS in Algerian dinar (د.ج) — the user can
/// change any of them from the price list after adding. Durations are in
/// minutes.
typedef CommonService = ({String name, num price, int durationMin});

/// The 10 common ENT services, in display order.
const List<CommonService> commonServices = [
  (name: 'كشف أولي', price: 2000, durationMin: 30),
  (name: 'كشف متابعة', price: 1000, durationMin: 15),
  (name: 'تنظيف الأذن', price: 1500, durationMin: 20),
  (name: 'إزالة شمع الأذن', price: 1500, durationMin: 20),
  (name: 'منظار الأنف', price: 2500, durationMin: 20),
  (name: 'منظار الحنجرة', price: 2500, durationMin: 20),
  (name: 'تخطيط السمع', price: 3000, durationMin: 30),
  (name: 'غسيل الجيوب الأنفية', price: 2000, durationMin: 20),
  (name: 'إزالة جسم غريب', price: 2000, durationMin: 20),
  (name: 'مراجعة بعد العملية', price: 1000, durationMin: 15),
];

/// True when a service with this exact (trimmed) name already exists.
bool isCommonServiceAlreadyAdded(String name, Iterable<String> existingNames) {
  final trimmed = name.trim();
  return existingNames.any((n) => n.trim() == trimmed);
}
