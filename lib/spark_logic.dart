import 'ist_calendar.dart';

/// Share links, discounts, calendar export, and schedule ordering.
/// These stay on the device. Push is optional later in Cloud Functions.
const masterClassLinkHost = 'https://masterclass.app';

String classShareLink(String listingId) =>
    '$masterClassLinkHost/class/$listingId';

String masterShareLink(String uid) => '$masterClassLinkHost/master/$uid';

int discountAmount({
  required int amount,
  required String kind,
  required int value,
}) {
  if (amount <= 0 || value <= 0) return 0;
  if (kind == 'percent') {
    final cut = (amount * value / 100).round();
    return cut > amount ? amount : cut;
  }
  return value > amount ? amount : value;
}

int priceAfterDiscount({
  required int amount,
  required String kind,
  required int value,
}) => amount - discountAmount(amount: amount, kind: kind, value: value);

bool couponUsable({
  required int used,
  required int limit,
  required DateTime? starts,
  required DateTime? ends,
  required DateTime now,
}) {
  if (limit > 0 && used >= limit) return false;
  if (starts != null && now.isBefore(starts)) return false;
  if (ends != null && now.isAfter(ends)) return false;
  return true;
}

String icsEscape(String value) => value
    .replaceAll('\\', '\\\\')
    .replaceAll('\n', '\\n')
    .replaceAll(',', '\\,')
    .replaceAll(';', '\\;');

String _icsStamp(DateTime value) {
  final utc = value.toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${utc.year}${two(utc.month)}${two(utc.day)}T${two(utc.hour)}${two(utc.minute)}${two(utc.second)}Z';
}

String buildIcs({
  required String title,
  required DateTime start,
  required DateTime end,
  String description = '',
  String location = '',
}) {
  return [
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//Master Class//EN',
    'BEGIN:VEVENT',
    'UID:${start.millisecondsSinceEpoch}@masterclass.app',
    'DTSTAMP:${_icsStamp(DateTime.now())}',
    'DTSTART:${_icsStamp(start)}',
    'DTEND:${_icsStamp(end)}',
    'SUMMARY:${icsEscape(title)}',
    if (description.isNotEmpty) 'DESCRIPTION:${icsEscape(description)}',
    if (location.isNotEmpty) 'LOCATION:${icsEscape(location)}',
    'END:VEVENT',
    'END:VCALENDAR',
    '',
  ].join('\r\n');
}

class ScheduleItem {
  const ScheduleItem({
    required this.title,
    required this.start,
    required this.kind,
    this.place = '',
    this.listingId = '',
  });

  final String title;
  final DateTime start;
  final String kind;
  final String place;
  final String listingId;
}

List<ScheduleItem> sortSchedule(List<ScheduleItem> items) {
  final copy = [...items]..sort((a, b) => a.start.compareTo(b.start));
  return copy;
}

ScheduleItem? nextUp(List<ScheduleItem> items, DateTime now) {
  final upcoming = sortSchedule(
    items.where((item) => !item.start.isBefore(now)).toList(),
  );
  if (upcoming.isEmpty) return null;
  return upcoming.first;
}

List<ScheduleItem> itemsOnDay(List<ScheduleItem> items, DateTime day) {
  final start = DateTime(day.year, day.month, day.day);
  final end = start.add(const Duration(days: 1));
  return sortSchedule(
    items
        .where((item) => !item.start.isBefore(start) && item.start.isBefore(end))
        .toList(),
  );
}

DateTime? listingStart(Map<String, dynamic> data) {
  final direct = (data['start_date'] ?? '').toString();
  var raw = direct;
  var clock = (data['start_time'] ?? data['class_time'] ?? '').toString();
  if (raw.isEmpty) {
    final schedule = (data['schedule'] ?? '').toString();
    final date = RegExp(r'\d{4}-\d{2}-\d{2}').firstMatch(schedule);
    if (date == null) return null;
    raw = date.group(0)!;
    final time = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(schedule);
    if (clock.isEmpty && time != null) {
      clock = '${time.group(1)}:${time.group(2)}';
    }
  }
  final midnight = readListingInstant(raw);
  if (midnight == null) return null;
  final dateOnly = RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(raw);
  if (!dateOnly && clock.isEmpty) return midnight;
  if (clock.isEmpty) clock = '18:00';
  final parts = clock.split(':');
  final hour = parts.isEmpty ? 18 : int.tryParse(parts.first) ?? 18;
  final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
  final day = asIst(midnight);
  return DateTime.utc(day.year, day.month, day.day, hour, minute)
      .subtract(istOffset);
}

/// True when [start] falls on the IST day of [now] or one of the next 6 IST days.
bool startsWithinIstWeek(DateTime start, DateTime now) {
  final today = asIst(now);
  final begin = DateTime.utc(today.year, today.month, today.day);
  final end = begin.add(const Duration(days: 7));
  final itemDay = asIst(start);
  final item = DateTime.utc(itemDay.year, itemDay.month, itemDay.day);
  return !item.isBefore(begin) && item.isBefore(end);
}

List<ScheduleItem> weekSchedule(
  Iterable<Map<String, dynamic>> listings,
  DateTime now, {
  bool currentWeekOnly = true,
}) {
  final items = <ScheduleItem>[];
  final seen = <String>{};
  for (final data in listings) {
    if ((data['listing_kind'] ?? '').toString() == 'class_request') continue;
    final id = (data['id'] ?? data['listingId'] ?? '').toString();
    if (id.isNotEmpty && !seen.add(id)) continue;
    final start = listingStart(data);
    if (start == null || (currentWeekOnly && !startsWithinIstWeek(start, now))) continue;
    items.add(
      ScheduleItem(
        title: (data['title'] ?? 'Class').toString(),
        start: start,
        kind: (data['listing_type'] ?? data['type'] ?? 'class').toString(),
        place: (data['city'] ?? '').toString(),
        listingId: (data['id'] ?? data['listingId'] ?? '').toString(),
      ),
    );
  }
  return sortSchedule(items);
}

/// Camps stay on My Schedule even when their date is outside this week.
List<Map<String, dynamic>> scheduleSummerCamps(Iterable<Map<String, dynamic>> records) {
  final unique = <String, Map<String, dynamic>>{};
  for (final record in records) {
    if (record['is_summer_camp'] != true) continue;
    final id = (record['id'] ?? record['listingId'] ?? '').toString();
    if (id.isNotEmpty) unique.putIfAbsent(id, () => record);
  }
  return unique.values.toList()..sort((a, b) =>
    (listingStart(a) ?? DateTime.utc(9999)).compareTo(listingStart(b) ?? DateTime.utc(9999)));
}

/// Own posts with no start date, such as academy classes, still belong on the schedule.
List<String> undatedOwnTitles(Iterable<Map<String, dynamic>> listings) {
  final titles = <String>[];
  final seen = <String>{};
  for (final data in listings) {
    if ((data['listing_kind'] ?? '').toString() == 'class_request') continue;
    final id = (data['id'] ?? data['listingId'] ?? '').toString();
    if (id.isNotEmpty && !seen.add(id)) continue;
    if (listingStart(data) != null) continue;
    final title = (data['title'] ?? '').toString().trim();
    if (title.isNotEmpty) titles.add(title);
  }
  return titles;
}
