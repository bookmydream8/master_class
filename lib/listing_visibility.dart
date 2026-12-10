import 'package:cloud_firestore/cloud_firestore.dart';

import 'spark_logic.dart';

/// Far future so a listing stays in `listed_until > now` queries.
final listedForever = DateTime.utc(2100, 1, 1);

/// Past stamp so a manually hidden listing drops out of those queries.
final listedHidden = DateTime.utc(2000, 1, 1);

bool isOnlineClass(Map<String, dynamic> data) {
  final type = (data['listing_type'] ?? data['type'] ?? '').toString();
  return type == 'online' || type == 'online_class';
}

/// When this listing should leave public lists.
DateTime listedUntil({
  required bool hidden,
  required bool hideAfterStart,
  required bool online,
  DateTime? start,
}) {
  if (hidden) return listedHidden;
  if (online && hideAfterStart && start != null) return start;
  return listedForever;
}

DateTime? readListedUntil(Map<String, dynamic> data) {
  final until = data['listed_until'];
  if (until is Timestamp) return until.toDate();
  if (until is DateTime) return until;
  if (until is String) return DateTime.tryParse(until);
  return null;
}

/// Public Home, search, and master profile lists.
bool isPubliclyListed(Map<String, dynamic> data, {DateTime? now}) {
  if (data['hidden'] == true) return false;
  final clock = now ?? DateTime.now();
  final until = readListedUntil(data);
  if (until != null && !until.isAfter(clock)) return false;
  if (isOnlineClass(data) && data['hide_after_start'] == true) {
    final start = listingStart(data);
    if (start != null && !start.isAfter(clock)) return false;
  }
  return true;
}

/// Owner-only Manage badge. Empty when the class is still public.
String listingStatusLabel(Map<String, dynamic> data, {DateTime? now}) {
  final clock = now ?? DateTime.now();
  final started =
      isOnlineClass(data) &&
      data['hide_after_start'] == true &&
      () {
        final start = listingStart(data);
        return start != null && !start.isAfter(clock);
      }();
  if (started) return 'Started – hidden';
  if (data['hidden'] == true) return 'Hidden';
  return '';
}
