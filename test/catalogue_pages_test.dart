import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/app_theme.dart';
import 'package:master_class_mc/catalogue_pages.dart';
import 'package:master_class_mc/events_page.dart';
import 'package:master_class_mc/seed/bangalore_demo.dart';

void main() {
  test('sub-filters appear only when a category has more than five', () {
    expect(subfiltersFor('Yoga'), isEmpty);
    expect(subfiltersFor('Meditation'), isEmpty);
    expect(subfiltersFor('All'), isEmpty);
    expect(subfiltersFor('Music').length, greaterThan(5));
    expect(subfiltersFor('Sports').length, greaterThan(5));
  });

  test('dated lists put the soonest upcoming item first', () {
    final listings = bangaloreDemoListings();
    final events = eventCatalogue(listings).where((item) {
      return listingInCity(item, 'Bangalore');
    }).toList()..sort(compareUpcoming);
    expect(events, isNotEmpty);
    expect(daysUntilStart(events.first), greaterThanOrEqualTo(0));
    for (var index = 1; index < events.length; index++) {
      final previous = daysUntilStart(events[index - 1]);
      final current = daysUntilStart(events[index]);
      if (previous >= 0 && current >= 0) {
        expect(current, greaterThanOrEqualTo(previous));
      }
    }
  });

  testWidgets('new pages fit a 360px phone', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final listings = bangaloreDemoListings();

    Future<void> pump(Widget page) async {
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: page));
      await tester.pump();
      expect(tester.takeException(), isNull);
    }

    await pump(
      CategoryClassPage(title: 'Music', listings: listings, category: 'Music'),
    );
    expect(find.text('Music'), findsWidgets);

    final many = [
      for (var index = 0; index < 25; index++)
        <String, dynamic>{
          'id': 'extra_$index',
          'title': 'Extra class $index',
          'listing_type': 'online_class',
          'category': 'music',
          'city': 'Bangalore',
          'start_date': '2099-01-${(index + 1).toString().padLeft(2, '0')}',
        },
    ];
    await pump(AllClassesPage(listings: many, initialCity: 'Bangalore'));
    expect(find.text('All classes'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Show more'), 400);
    expect(find.text('Show more'), findsOneWidget);

    await pump(AllClassesPage(listings: listings, initialCategory: 'Music'));
    await pump(EventsPage(listings: listings, city: 'Bangalore'));
    expect(find.text('Events'), findsOneWidget);

    await pump(CompetitionsPage(listings: listings, initialCity: 'Bangalore'));
    expect(find.text('Competitions'), findsOneWidget);
  });
}
