import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/nearby_home.dart';

void main() {
  test('nearby academies sort by distance and honour the radius', () {
    const origin = GeoPointKm(12.9716, 77.5946);
    final ranked = rankAcademies(
      sampleNearbyAcademies(),
      origin: origin,
      radiusKm: 10,
    );
    expect(
      ranked.map((place) => place.name),
      isNot(contains('Eastside Workshop')),
    );
    expect(ranked.first.km!, lessThan(ranked.last.km!));
    expect(formatDistance(2.4), '2.4 km');
  });

  test('upcoming physical sessions stay inside 15 days', () {
    final today = DateTime(2026, 12, 8);
    final ranked = rankPhysicalSessions(
      [
        {
          'listing_type': 'offline_class',
          'title': 'Soon',
          'start_date': '2026-12-10',
          'city': 'Bangalore',
          'lat': 12.93,
          'lng': 77.62,
        },
        {
          'listing_type': 'offline_class',
          'title': 'Later',
          'start_date': '2026-12-30',
          'city': 'Bangalore',
        },
        {
          'listing_type': 'event',
          'title': 'Show',
          'start_date': '2026-12-09',
          'city': 'Bangalore',
        },
        {
          'listing_type': 'online_class',
          'title': 'Zoom',
          'start_date': '2026-12-09',
          'city': 'Bangalore',
        },
      ],
      today: today,
      city: 'Bangalore',
      origin: const GeoPointKm(12.9716, 77.5946),
    );
    expect(ranked.map((session) => session.data['title']), ['Soon']);
    expect(ranked.single.km, isNotNull);
  });
}
