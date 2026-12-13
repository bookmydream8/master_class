import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/ist_calendar.dart';
import 'package:master_class_mc/listing_visibility.dart';
import 'package:master_class_mc/seed/bangalore_demo.dart';

void main() {
  // 00:10 IST on 12 Dec 2026 is 18:40 UTC on 11 Dec.
  final justAfterMidnight = DateTime.utc(2026, 12, 11, 18, 40);
  // 23:50 IST on 11 Dec 2026 is 18:20 UTC on 11 Dec.
  final justBeforeMidnight = DateTime.utc(2026, 12, 11, 18, 20);

  test('a demo posted just after IST midnight is in today\'s popup', () {
    final online = {
      'title': 'Evening raag demo',
      'is_demo': true,
      'listing_type': 'online',
      'createdAt': '2026-12-11T18:40:00.000Z',
      'start_date': '2026-12-12',
      'expires_at': DateTime.utc(2026, 12, 11, 18, 30),
    };
    final physical = {
      'title': 'Tabla demo',
      'is_demo': true,
      'listing_type': 'physical',
      'createdAt': DateTime.utc(2026, 12, 11, 18, 35),
      'start_date': '2026-12-12',
    };
    expect(postedToday(online, justAfterMidnight), isTrue);
    expect(belongsInOpeningPopup(online, justAfterMidnight), isTrue);
    expect(belongsInOpeningPopup(physical, justAfterMidnight), isTrue);
    expect(belongsInOpeningPopup(online, justBeforeMidnight), isFalse);
    expect(
      isPubliclyListed(online, now: justAfterMidnight),
      isTrue,
      reason: 'start-of-day expiry still covers that IST day',
    );
  });

  test('a demo that starts today is shown even if it was posted earlier', () {
    final demo = {
      'title': 'Morning demo',
      'is_demo': true,
      'listing_type': 'offline_class',
      'createdAt': '2026-12-10T04:00:00.000Z',
      'start_date': '2026-12-12',
    };
    expect(postedToday(demo, justAfterMidnight), isFalse);
    expect(belongsInOpeningPopup(demo, justAfterMidnight), isTrue);
  });

  test('a post from the previous IST evening is yesterday, not today', () {
    final demo = {
      'title': 'Late demo',
      'is_demo': true,
      'listing_type': 'online',
      'createdAt': '2026-12-11T18:20:00.000Z',
      'start_date': '2026-12-11',
    };
    expect(postedToday(demo, justAfterMidnight), isFalse);
    expect(postedYesterday(demo, justAfterMidnight), isTrue);
    expect(belongsInOpeningPopup(demo, justAfterMidnight), isFalse);
    expect(asIst(justAfterMidnight).day, 12);
    expect(asIst(justBeforeMidnight).day, 11);
  });
}
