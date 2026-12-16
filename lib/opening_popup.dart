import 'dart:math';

import 'ist_calendar.dart';
import 'listing_visibility.dart';

/// Pick two distinct public posts, preferring a competition and an event.
List<Map<String, dynamic>> pickOpeningPosts(
  Iterable<Map<String, dynamic>> records, {
  required DateTime now,
  Random? random,
}) {
  final today = asIst(now);
  final begin = DateTime.utc(today.year, today.month, today.day);
  final end = begin.add(const Duration(days: 8));
  final unique = <String, Map<String, dynamic>>{};
  for (final item in records) {
    if (!isPubliclyListed(item, now: now)) continue;
    if (!const ['competition', 'event', 'online', 'physical'].contains(normalizedListingFormat(item))) continue;
    final start = readListingInstant(item['start_date']);
    if (start == null) continue;
    final day = asIst(start);
    final date = DateTime.utc(day.year, day.month, day.day);
    if (date.isBefore(begin) || !date.isBefore(end)) continue;
    final id = (item['id'] ?? '').toString();
    if (id.isNotEmpty) unique[id] = item;
  }
  final candidates = unique.values.toList()..shuffle(random ?? Random());
  final selected = <Map<String, dynamic>>[];
  for (final kind in ['competition', 'event']) {
    final matching = candidates.where((item) => normalizedListingFormat(item) == kind);
    if (matching.isNotEmpty) selected.add(matching.first);
  }
  for (final item in candidates) {
    if (selected.length >= 2) break;
    if (!selected.any((other) => other['id'] == item['id'])) selected.add(item);
  }
  return selected;
}
