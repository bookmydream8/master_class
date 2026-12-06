import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/app_theme.dart';
import 'package:master_class_mc/home_catalogue.dart';
import 'package:master_class_mc/seed/bangalore_demo.dart';

void main() {
  test('seed data fills demos, competitions, and events', () {
    final now = DateTime.now();
    final listings = bangaloreDemoListings();
    final demos = demosThisWeek(listings, now);
    final competitions = competitionsThisMonth(listings, now);
    final events = eventsThisWeek(listings, now);

    expect(demos, isNotEmpty);
    expect(competitions.length, greaterThan(3));
    expect(events, isNotEmpty);

    for (final item in demos) {
      expect(isDemoListing(item), isTrue);
      expect(daysUntilStart(item, now), inInclusiveRange(0, 7));
      expect(listingWhenLabel(item), contains('·'));
    }
    for (var index = 1; index < demos.length; index++) {
      expect(
        daysUntilStart(demos[index], now),
        greaterThanOrEqualTo(daysUntilStart(demos[index - 1], now)),
      );
    }
    for (final item in competitions) {
      expect((item['listing_type'] ?? '').toString(), 'competition');
      expect(daysUntilStart(item, now), inInclusiveRange(0, 30));
    }
    for (final item in events) {
      expect((item['listing_type'] ?? '').toString(), 'event');
      expect(daysUntilStart(item, now), inInclusiveRange(0, 7));
    }
    expect(
      daysUntilStart(events.first, now),
      lessThanOrEqualTo(daysUntilStart(events.last, now)),
    );
  });

  testWidgets('home discoveries fit a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(320, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ExploreCategories(
                selectedCategory: null,
                selectedFocus: null,
                selectedFormats: const {'online'},
                expanded: false,
                onToggleExpanded: () {},
                onSelect: (_) {},
              ),
              HomeDiscoveries(
                listings: bangaloreDemoListings(),
                physicalListings: bangaloreDemoListings(),
                city: 'Bangalore',
                onOpen: (_) {},
                onOpenEvents: () {},
                onOpenCompetitions: () {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Physical classes this week'), findsOneWidget);
    expect(find.text('Demo classes this week'), findsOneWidget);
    expect(find.text('Art'), findsOneWidget);
    expect(find.text('Drama'), findsNothing);
    expect(find.text('Upcoming competitions'), findsOneWidget);
    expect(find.text('See all'), findsOneWidget);
    expect(find.text('Upcoming events this week'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
