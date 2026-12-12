/// India Standard Time, fixed at UTC+5:30. Launch-day checks use this clock
/// so a post just after midnight in India is not counted as the previous day.
const istOffset = Duration(hours: 5, minutes: 30);

/// Calendar fields of [value] in IST. The returned value is a UTC timestamp
/// shifted so its year, month, and day are the IST date.
DateTime asIst(DateTime value) => value.toUtc().add(istOffset);

bool sameIstDay(DateTime a, DateTime b) {
  final left = asIst(a);
  final right = asIst(b);
  return left.year == right.year &&
      left.month == right.month &&
      left.day == right.day;
}

/// Reads a listing instant from a [DateTime], a Firestore timestamp, an ISO
/// string, or a date-only `yyyy-MM-dd` (that calendar day in IST, not UTC midnight).
DateTime? readListingInstant(Object? raw) {
  if (raw == null) return null;
  if (raw is DateTime) return raw;
  try {
    final dynamic stamp = raw;
    final date = stamp.toDate();
    if (date is DateTime) return date;
  } catch (_) {}
  final text = raw.toString().trim();
  if (text.isEmpty) return null;
  final dateOnly = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(text);
  if (dateOnly != null) {
    final year = int.parse(dateOnly.group(1)!);
    final month = int.parse(dateOnly.group(2)!);
    final day = int.parse(dateOnly.group(3)!);
    // IST midnight of that date, stored as a real UTC instant.
    return DateTime.utc(year, month, day).subtract(istOffset);
  }
  return DateTime.tryParse(text);
}
