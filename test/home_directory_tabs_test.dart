import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/app_theme.dart';
import 'package:master_class_mc/card_thumb.dart';
import 'package:master_class_mc/catalogue_pages.dart';
import 'package:master_class_mc/home_directory_tabs.dart';
import 'package:master_class_mc/seed/bangalore_demo.dart';

void main() {
  test('home tabs keep online, demo, and competitions apart', () {
    final listings = bangaloreDemoListings();
    final online = onlineTabListings(listings);
    final demos = demoTabListings(listings);
    final competitions = homeCompetitions(listings, 'Bangalore');
    expect(online.map((item) => item['title']), contains('Hindustani vocals for beginners'));
    expect(online.map((item) => item['title']), isNot(contains('Hindustani demo, one raag')));
    expect(demos.map((item) => item['title']), contains('Hindustani demo, one raag'));
    expect(competitions.map((item) => item['title']), contains('Open mic, Indiranagar'));
    expect(listingImageUrl({'image_url': ' https://img.example/a.jpg '}), 'https://img.example/a.jpg');
    expect(listingImageUrl({'poster': 'https://img.example/p.jpg'}), 'https://img.example/p.jpg');
    expect(listingImageUrl({'title': 'No picture'}), '');
    expect(
      listingThumb({'thumb_ref': 'thumb-id', 'image_ref': 'full-id'}),
      'thumb-id',
    );
    expect(listingThumb({'image_ref': 'full-id'}), 'full-id');
    expect(
      listingPhoto({'thumb_ref': 'thumb-id', 'image_ref': 'full-id'}),
      'full-id',
    );
  });

  test('a seeded picker stays on a tab that has items', () {
    final listings = bangaloreDemoListings();
    final first = pickStartingTab(
      random: Random(7),
      listings: listings,
      physicalCity: 'Bangalore',
      eventCity: 'Bangalore',
      academyHasItems: true,
    );
    final again = pickStartingTab(
      random: Random(7),
      listings: listings,
      physicalCity: 'Bangalore',
      eventCity: 'Bangalore',
      academyHasItems: true,
    );
    expect(again, first);
    expect(homeTabNames, contains(first));
    expect(
      homeTabHasItems(
        first,
        listings,
        physicalCity: 'Bangalore',
        eventCity: 'Bangalore',
        academyHasItems: true,
      ),
      isTrue,
    );
    final onlyEvents = listings
        .where((item) => item['listing_type'] == 'event')
        .toList();
    expect(
      pickStartingTab(
        random: Random(3),
        listings: onlyEvents,
        physicalCity: 'Bangalore',
        eventCity: 'Bangalore',
      ),
      'Events',
    );
  });

  testWidgets('home tabs are online, demo, request, and physical', (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final listings = bangaloreDemoListings();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: ListView(
            children: [
              HomeDirectoryTabs(
                listings: listings,
                physicalCity: 'Bangalore',
                eventCity: 'Bangalore',
                initialTab: 'Online',
                locate: false,
                onOpenListing: (_) {},
                onAcademy: () {},
              ),
              HomeCompetitionsBand(
                listings: listings,
                city: 'Bangalore',
                onOpen: (_) {},
                onViewAll: () {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Online'), findsOneWidget);
    expect(find.text('Demo'), findsOneWidget);
    expect(find.text('Request'), findsOneWidget);
    expect(find.text('Physical'), findsOneWidget);
    expect(find.text('Academy'), findsOneWidget);
    expect(find.text('Events'), findsOneWidget);
    expect(find.text('Competitions'), findsNothing);
    expect(find.text('Classes'), findsNothing);
    expect(find.text('Next 15 days'), findsNothing);
    expect(find.text('Hindustani vocals for beginners'), findsOneWidget);
    for (var step = 0; step < 6; step++) {
      final scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
      await tester.pump();
      await tester.pump();
    }
    expect(find.text('Upcoming competitions'), findsOneWidget);
    expect(find.text('View all'), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await tester.pump();
    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await tester.pump();
    await tester.ensureVisible(find.text('Demo'));
    await tester.tap(find.text('Demo'));
    await tester.pump();
    expect(find.text('Hindustani demo, one raag'), findsOneWidget);
    expect(find.text('No demo classes yet'), findsNothing);

    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await tester.pump();
    await tester.ensureVisible(find.text('Request'));
    await tester.tap(find.text('Request'));
    await tester.pump();
    expect(find.text('Hindustani evening batch'), findsOneWidget);

    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await tester.pump();
    await tester.ensureVisible(find.text('Physical'));
    await tester.tap(find.text('Physical'));
    await tester.pump();
    expect(find.text('Tabla hands-on'), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await tester.pump();
    await tester.ensureVisible(find.text('Academy'));
    await tester.tap(find.text('Academy'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Raga House'), findsOneWidget);

    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await tester.pump();
    await tester.ensureVisible(find.text('Events'));
    await tester.tap(find.text('Events'));
    await tester.pump();
    expect(find.text('Raag evening, Indiranagar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an empty tab explains itself', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: HomeDirectoryTabs(
            listings: const [],
            physicalCity: 'Bangalore',
            eventCity: 'Bangalore',
            initialTab: 'Online',
            locate: false,
            onOpenListing: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('No online classes yet'), findsOneWidget);
    await tester.tap(find.text('Demo'));
    await tester.pump();
    expect(find.text('No demo classes yet'), findsOneWidget);
    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await tester.pump();
    await tester.ensureVisible(find.text('Physical'));
    await tester.tap(find.text('Physical'));
    await tester.pump();
    expect(find.text('No physical classes nearby'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('view all opens the competitions list', (tester) async {
    final listings = bangaloreDemoListings();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: HomeCompetitionsBand(
            listings: listings,
            city: 'Bangalore',
            onOpen: (_) {},
            onViewAll: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Open mic, Indiranagar'), findsOneWidget);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: CompetitionsPage(listings: listings, initialCity: 'Bangalore'),
      ),
    );
    await tester.pump();
    expect(find.text('Competitions'), findsOneWidget);
    expect(find.text('Open mic, Indiranagar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('scrolling a tab loads the next page once', (tester) async {
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final soon = DateTime.now().add(const Duration(days: 2));
    final startDate =
        '${soon.year.toString().padLeft(4, '0')}-${soon.month.toString().padLeft(2, '0')}-${soon.day.toString().padLeft(2, '0')}';
    final listings = [
      for (var index = 0; index < 25; index++)
        {
          'id': 'page_$index',
          'listing_type': 'online',
          'type': 'online_class',
          'title': 'Paged class ${index + 1}',
          'category': 'music',
          'creatorName': 'Ada',
          'start_date': startDate,
          'thumb_ref': 'asset:assets/images/guitar.jpg',
          'image_ref': 'asset:assets/images/vocals.jpg',
        },
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: ListView(
            children: [
              HomeDirectoryTabs(
                listings: listings,
                physicalCity: 'Bangalore',
                eventCity: 'Bangalore',
                initialTab: 'Online',
                locate: false,
                onOpenListing: (_) {},
                onAcademy: () {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Paged class 1'), findsOneWidget);
    expect(find.text('Paged class 21'), findsNothing);
    for (var step = 0; step < 4; step++) {
      final scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
      await tester.pump();
    }
    expect(find.text('Paged class 21'), findsOneWidget);
    expect(find.text('Paged class 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
