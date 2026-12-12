import 'package:cloud_firestore/cloud_firestore.dart';

bool isOnlineClass(Map<String, dynamic> data) {
  final type = (data['listing_type'] ?? data['type'] ?? '').toString();
  return type == 'online' || type == 'online_class';
}

/// A class that belongs to an academy or branch. These never expire.
bool isAcademyClass(Map<String, dynamic> data) {
  if (data['is_academy'] == true) return true;
  return (data['academyId'] ?? '').toString().isNotEmpty;
}

DateTime? readExpiresAt(Map<String, dynamic> data) {
  final expiry = data['expires_at'];
  if (expiry is Timestamp) return expiry.toDate();
  if (expiry is DateTime) return expiry;
  final text = (data['expiry_date'] ?? '').toString();
  return DateTime.tryParse(text);
}

/// Public lists: not hidden, and not past an expiry stamp.
/// A missing expiry stays listed. Academy classes never expire.
bool isPubliclyListed(Map<String, dynamic> data, {DateTime? now}) {
  if (data['hidden'] == true) return false;
  if (isAcademyClass(data)) return true;
  final clock = now ?? DateTime.now();
  final expiry = readExpiresAt(data);
  if (expiry != null && !expiry.isAfter(clock)) return false;
  return true;
}

/// Owner-only Manage badge. Empty when the class is still public.
String listingStatusLabel(Map<String, dynamic> data, {DateTime? now}) {
  final clock = now ?? DateTime.now();
  if (!isAcademyClass(data)) {
    final expiry = readExpiresAt(data);
    if (expiry != null && !expiry.isAfter(clock)) return 'Expired';
  }
  if (data['hidden'] == true) return 'Hidden';
  return '';
}

bool onlineExpiryApplies(Map<String, dynamic> data) =>
    isOnlineClass(data) && !isAcademyClass(data);

/// `listing_type` / legacy `type`, with requests and polls kept distinct.
String normalizedListingFormat(Map<String, dynamic> data) {
  final kind = (data['listing_kind'] ?? '').toString();
  if (kind == 'class_request' || kind == 'demo_poll') return kind;
  final type = (data['listing_type'] ?? data['type'] ?? '').toString();
  return switch (type) {
    'offline_class' => 'physical',
    'online_class' => 'online',
    _ => type,
  };
}

/// Online, physical, event, and competition posts expire. Academy classes
/// and learner requests do not use this expiry.
bool listingExpiryApplies(Map<String, dynamic> data) {
  if (isAcademyClass(data)) return false;
  const formats = {'online', 'physical', 'event', 'competition'};
  return formats.contains(normalizedListingFormat(data));
}
