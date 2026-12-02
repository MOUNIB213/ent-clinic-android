// Date helpers. Dates are plain `YYYY-MM-DD` strings throughout the app
// (matching the Firestore documents and the web dashboard backup format).

/// Today's date as `YYYY-MM-DD`.
String todayString([DateTime? now]) {
  final d = now ?? DateTime.now();
  return _ymd(d.year, d.month, d.day);
}

/// Month key as `YYYY-MM` (used for monthly report grouping).
String monthKey([DateTime? now]) {
  final d = now ?? DateTime.now();
  return '${d.year}-${d.month.toString().padLeft(2, '0')}';
}

/// Age in full years from a `YYYY-MM-DD` birth date string.
/// Returns 0 for an empty or unparsable string.
int ageFromBirthDate(String birthDate, [DateTime? now]) {
  if (birthDate.trim().isEmpty) return 0;
  final birth = DateTime.tryParse(birthDate);
  if (birth == null) return 0;
  final ref = now ?? DateTime.now();
  var age = ref.year - birth.year;
  if (ref.month < birth.month ||
      (ref.month == birth.month && ref.day < birth.day)) {
    age--;
  }
  return age < 0 ? 0 : age;
}

/// Parses a `YYYY-MM-DD` string, or null when invalid/empty.
DateTime? parseDate(String value) {
  if (value.trim().isEmpty) return null;
  return DateTime.tryParse(value);
}

/// Formats a [DateTime] as `YYYY-MM-DD`.
String formatDate(DateTime date) => _ymd(date.year, date.month, date.day);

String _ymd(int year, int month, int day) =>
    '$year-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
