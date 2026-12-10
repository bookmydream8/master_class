import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/home_directory_tabs.dart';
import 'package:master_class_mc/listing_visibility.dart';

Map<String, dynamic> onlineClass({
  required String title,
  required String startDate,
  required String startTime,
  bool hideAfterStart = true,
  bool hidden = false,
}) => {
  'id': title,
  'listing_type': 'online',
  'type': 'online_class',
  'title': title,
  'start_date': startDate,
  'start_time': startTime,
  'hide_after_start': hideAfterStart,
  'hidden': hidden,
};

void main() {
  final now = DateTime(2026, 12, 10, 12);

  test('an online class hides from listings after it starts', () {
    final upcoming = onlineClass(
      title: 'Evening raag',
      startDate: '2026-12-10',
      startTime: '18:00',
    );
    final started = onlineClass(
      title: 'Morning raag',
      startDate: '2026-12-10',
      startTime: '09:00',
    );
    final kept = onlineClass(
      title: 'Open workshop',
      startDate: '2026-12-10',
      startTime: '09:00',
      hideAfterStart: false,
    );
    expect(isPubliclyListed(upcoming, now: now), isTrue);
    expect(isPubliclyListed(started, now: now), isFalse);
    expect(isPubliclyListed(kept, now: now), isTrue);
    final visible = onlineTabListings([upcoming, started, kept]);
    expect(visible.map((item) => item['title']), contains('Evening raag'));
    expect(visible.map((item) => item['title']), contains('Open workshop'));
    expect(visible.map((item) => item['title']), isNot(contains('Morning raag')));
    expect(listingStatusLabel(started, now: now), 'Started – hidden');
  });

  test('manual hide and show stay with the owner list', () {
    final hidden = onlineClass(
      title: 'Private batch',
      startDate: '2026-12-20',
      startTime: '18:00',
      hidden: true,
    );
    final shown = {...hidden, 'hidden': false, 'title': 'Public batch'};
    expect(isPubliclyListed(hidden, now: now), isFalse);
    expect(isPubliclyListed(shown, now: now), isTrue);
    expect(listingStatusLabel(hidden, now: now), 'Hidden');
    expect(listingStatusLabel(shown, now: now), isEmpty);
    final ownerSees = [hidden, shown];
    expect(ownerSees, hasLength(2));
    expect(
      ownerSees.where((item) => isPubliclyListed(item, now: now)),
      hasLength(1),
    );
  });
}
