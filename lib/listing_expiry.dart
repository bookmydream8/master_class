/// Online listings stay visible for at most 31 days from post or renew.
const onlineExpiryCap = Duration(days: 31);

/// Suggested length of a physical, event, or competition extension.
const uncappedExtendLead = Duration(days: 30);

/// End of the online listing window. A missing date becomes the full month.
/// A later date is pulled back so it never passes [anchor] + 31 days.
DateTime capOnlineExpiry({required DateTime anchor, DateTime? requested}) {
  final cap = anchor.add(onlineExpiryCap).subtract(const Duration(minutes: 1));
  if (requested == null) return cap;
  final end = DateTime(requested.year, requested.month, requested.day, 23, 59);
  if (!end.isAfter(anchor) || end.isAfter(cap)) return cap;
  return end;
}

DateTime _day(DateTime value) => DateTime(value.year, value.month, value.day);

/// Physical, event, and competition listings expire at the end of the chosen day.
DateTime endOfListingDay(DateTime value) =>
    DateTime(value.year, value.month, value.day, 23, 59, 59);

/// Expiry saved for a master post. Online stays inside the 31-day cap.
/// Every other format uses the end of the chosen day, defaulting to the start date.
DateTime resolvePostedExpiry({
  required String format,
  required DateTime anchor,
  DateTime? startDate,
  DateTime? expiryDate,
}) {
  final requested = expiryDate ?? startDate;
  if (format == 'online') {
    return capOnlineExpiry(anchor: anchor, requested: requested);
  }
  return endOfListingDay(requested ?? anchor);
}

/// True when the expiry calendar day is earlier than the start calendar day.
bool expiryPrecedesStart(DateTime expiry, DateTime start) =>
    _day(expiry).isBefore(_day(start));

/// First day a master may extend a physical class, event, or competition to.
/// That is the start of tomorrow, or the start date when the listing has not begun.
DateTime earliestExtendDay({DateTime? now, DateTime? startDate}) {
  final clock = now ?? DateTime.now();
  var first = _day(clock).add(const Duration(days: 1));
  if (startDate != null && _day(startDate).isAfter(first)) {
    first = _day(startDate);
  }
  return first;
}

/// Date-picker default: 30 days after the earliest allowed day.
/// A current expiry that is already later stays selected so Extend does not
/// suggest a shorter date.
DateTime defaultExtendDay({
  DateTime? now,
  DateTime? currentExpiry,
  DateTime? startDate,
}) {
  final first = earliestExtendDay(now: now, startDate: startDate);
  var suggested = first.add(uncappedExtendLead);
  if (currentExpiry != null && _day(currentExpiry).isAfter(suggested)) {
    suggested = _day(currentExpiry);
  }
  return suggested;
}

String listingExpiryNoun(String listingType) => switch (listingType) {
  'physical' => 'Physical class',
  'event' => 'Event',
  'competition' => 'Competition',
  _ => 'Online class',
};

String expiryReminderHeading(String listingType) =>
    '${listingExpiryNoun(listingType)} expires tomorrow';

String expiryReminderBody(String title) =>
    '$title expires tomorrow. Extend the date to keep it listed.';

String expiryInboxTitle(String listingType) =>
    '${listingExpiryNoun(listingType)} expiry';

String formatExpiryDate(DateTime value) =>
    '${value.day}/${value.month}/${value.year}';

DateTime? readTimestampDate(Object? value) {
  if (value == null) return null;
  try {
    final dynamic stamp = value;
    final date = stamp.toDate();
    if (date is DateTime) return date;
  } catch (_) {}
  return null;
}
