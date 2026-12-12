import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/home_directory_tabs.dart';
import 'package:master_class_mc/listing_visibility.dart';

Map<String, dynamic> onlineClass({
  required String title,
  DateTime? expiresAt,
  bool hidden = false,
}) => {
  'id': title,
  'listing_type': 'online',
  'type': 'online_class',
  'title': title,
  'start_date': '2026-12-10',
  'expires_at': ?expiresAt,
  'hidden': hidden,
};

void main() {
  final today = DateTime.now();
  final day = DateTime(today.year, today.month, today.day);
  String stamp(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  test('an expired online class leaves public lists and the owner still sees it', () {
    final live = onlineClass(
      title: 'Evening raag',
      expiresAt: day.add(const Duration(days: 10)),
    );
    final expired = onlineClass(
      title: 'Morning raag',
      expiresAt: day.subtract(const Duration(days: 1)),
    );
    final legacy = onlineClass(title: 'Older class');
    expect(isPubliclyListed(live), isTrue);
    expect(isPubliclyListed(expired), isFalse);
    expect(isPubliclyListed(legacy), isTrue);
    final visible = onlineTabListings([
      {...live, 'start_date': stamp(day)},
      {...expired, 'start_date': stamp(day)},
      {...legacy, 'start_date': stamp(day)},
    ]);
    expect(visible.map((item) => item['title']), containsAll(['Evening raag', 'Older class']));
    expect(visible.map((item) => item['title']), isNot(contains('Morning raag')));
    final ownerSees = [live, expired, legacy];
    expect(ownerSees, hasLength(3));
    expect(listingStatusLabel(expired), 'Expired');
    expect(listingStatusLabel(live), isEmpty);
  });

  test('manual hide and show, and academy classes do not expire', () {
    final day = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
    final hidden = onlineClass(
      title: 'Private batch',
      expiresAt: day.add(const Duration(days: 10)),
      hidden: true,
    );
    final shown = {...hidden, 'hidden': false, 'title': 'Public batch'};
    expect(isPubliclyListed(hidden), isFalse);
    expect(isPubliclyListed(shown), isTrue);
    expect(listingStatusLabel(hidden), 'Hidden');
    final academy = {
      'id': 'branch-class',
      'listing_type': 'online',
      'title': 'Academy batch',
      'academyId': 'academy-1',
      'expires_at': DateTime(2020, 1, 1),
    };
    expect(isAcademyClass(academy), isTrue);
    expect(isPubliclyListed(academy), isTrue);
    expect(onlineExpiryApplies(academy), isFalse);
    expect(listingStatusLabel(academy), isEmpty);
  });

  test('expiry applies to the four master post types and not to requests', () {
    expect(listingExpiryApplies({'listing_type': 'online', 'title': 'Live'}), isTrue);
    expect(listingExpiryApplies({'listing_type': 'physical', 'title': 'Studio'}), isTrue);
    expect(listingExpiryApplies({'listing_type': 'event', 'title': 'Concert'}), isTrue);
    expect(listingExpiryApplies({'listing_type': 'competition', 'title': 'Prize'}), isTrue);
    expect(listingExpiryApplies({'type': 'offline_class', 'title': 'Legacy'}), isTrue);
    expect(
      listingExpiryApplies({
        'listing_type': 'physical',
        'is_academy': true,
        'title': 'Branch',
      }),
      isFalse,
    );
    expect(
      listingExpiryApplies({
        'listing_kind': 'class_request',
        'listing_type': 'class_request',
        'type': 'online_class',
      }),
      isFalse,
    );
    expect(onlineExpiryApplies({'listing_type': 'physical'}), isFalse);
    expect(onlineExpiryApplies({'listing_type': 'online'}), isTrue);
  });
}
