import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/events_page.dart';
import 'package:master_class_mc/listing_expiry.dart';
import 'package:master_class_mc/seed/bangalore_demo.dart';

void main() {
  test('online expiry defaults to a month and never passes 31 days', () {
    final anchor = DateTime(2026, 11, 1, 9);
    final open = capOnlineExpiry(anchor: anchor);
    expect(open.isAfter(anchor), isTrue);
    expect(open.isBefore(anchor.add(onlineExpiryCap)), isTrue);

    final tooFar = capOnlineExpiry(
      anchor: anchor,
      requested: DateTime(2027, 2, 1),
    );
    expect(tooFar.isBefore(anchor.add(onlineExpiryCap)), isTrue);

    final sooner = capOnlineExpiry(
      anchor: anchor,
      requested: DateTime(2026, 11, 10),
    );
    expect(sooner.day, 10);
    expect(sooner.month, 11);
  });

  test('posted expiry defaults to the start date', () {
    final anchor = DateTime(2026, 11, 1, 9);
    final start = DateTime(2026, 11, 18);
    final online = resolvePostedExpiry(
      format: 'online',
      anchor: anchor,
      startDate: start,
    );
    expect(online.day, 18);
    expect(online.hour, 23);
    expect(online.minute, 59);
    expect(expiryPrecedesStart(online, start), isFalse);

    final tooFarStart = DateTime(2026, 12, 20);
    final capped = resolvePostedExpiry(
      format: 'online',
      anchor: anchor,
      startDate: tooFarStart,
    );
    expect(capped.isBefore(anchor.add(onlineExpiryCap)), isTrue);
    expect(expiryPrecedesStart(capped, tooFarStart), isTrue);

    for (final format in ['physical', 'event', 'competition']) {
      final open = resolvePostedExpiry(
        format: format,
        anchor: anchor,
        startDate: start,
      );
      expect(open, DateTime(2026, 11, 18, 23, 59, 59));
      final later = resolvePostedExpiry(
        format: format,
        anchor: anchor,
        startDate: start,
        expiryDate: DateTime(2027, 6, 2),
      );
      expect(later, DateTime(2027, 6, 2, 23, 59, 59));
      expect(expiryPrecedesStart(later, start), isFalse);
    }
  });

  test('uncapped extend defaults to 30 days after the start of tomorrow', () {
    final now = DateTime(2026, 11, 1, 15, 30);
    final tomorrow = DateTime(2026, 11, 2);
    expect(earliestExtendDay(now: now), tomorrow);
    expect(
      defaultExtendDay(now: now),
      tomorrow.add(uncappedExtendLead),
    );
    final futureStart = DateTime(2026, 11, 20);
    expect(earliestExtendDay(now: now, startDate: futureStart), futureStart);
    expect(
      defaultExtendDay(now: now, startDate: futureStart),
      futureStart.add(uncappedExtendLead),
    );
    final longExpiry = DateTime(2027, 3, 1, 23, 59, 59);
    expect(
      defaultExtendDay(now: now, currentExpiry: longExpiry),
      DateTime(2027, 3, 1),
    );
  });

  test('expiry reminders name the listing type', () {
    expect(
      expiryReminderBody('Evening raag'),
      'Evening raag expires tomorrow. Extend the date to keep it listed.',
    );
    expect(expiryReminderHeading('online'), 'Online class expires tomorrow');
    expect(expiryReminderHeading('physical'), 'Physical class expires tomorrow');
    expect(expiryReminderHeading('event'), 'Event expires tomorrow');
    expect(expiryReminderHeading('competition'), 'Competition expires tomorrow');
    expect(expiryInboxTitle('event'), 'Event expiry');
  });

  test('seed events fill upcoming and recently completed', () {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final events = eventCatalogue(bangaloreDemoListings());
    final upcoming = upcomingEvents(events, now: now);
    final completed = recentlyCompletedEvents(events, now: now);
    expect(upcoming, isNotEmpty);
    expect(completed, isNotEmpty);
    expect(completed.length, lessThanOrEqualTo(5));
    for (final item in upcoming) {
      final start = eventStart(item)!;
      expect(start.isBefore(today), isFalse);
      expect(start.isAfter(today.add(const Duration(days: 10))), isFalse);
    }
    for (final item in completed) {
      expect(eventStart(item)!.isBefore(today), isTrue);
    }
    if (completed.length > 1) {
      expect(
        eventStart(completed.first)!.isAfter(eventStart(completed.last)!),
        isTrue,
      );
    }
  });
}
