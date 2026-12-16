import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/summer_camps.dart';

void main() {
  test('city search handles whitespace, casing, and Bengaluru alias', () {
    expect(canonicalCampCity(' bangalore '), 'Bangalore');
    expect(canonicalCampCity('BENGALURU'), 'Bangalore');
    expect(canonicalCampCity('pune'), 'Pune');
    expect(canonicalCampCity(''), '');
    expect(canonicalCampCity(' New Town '), 'New Town');
  });
  test('summer camps keep their existing class or event format', () {
    for (final format in ['online', 'physical', 'event']) {
      expect(
        isSummerCamp({'listing_type': format, 'is_summer_camp': true}),
        isTrue,
      );
      expect(isSummerCamp({'listing_type': format}), isFalse);
    }
    expect(
      isSummerCamp({'listing_type': 'competition', 'is_summer_camp': true}),
      isFalse,
    );
  });

  test('hidden and expired camps are excluded from public browsing', () {
    final camp = {'listing_type': 'physical', 'is_summer_camp': true};
    expect(isSummerCamp({...camp, 'hidden': true}), isFalse);
    expect(isSummerCamp({...camp, 'expires_at': DateTime.utc(2020)}), isFalse);
    expect(
      isSummerCamp({
        ...camp,
        'expires_at': DateTime.now().add(const Duration(days: 2)),
      }),
      isTrue,
    );
  });
}
