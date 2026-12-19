import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/app_footer.dart';
import 'package:master_class_mc/app_theme.dart';
import 'package:master_class_mc/foreign_languages.dart';
import 'package:master_class_mc/home_motion.dart';
import 'package:master_class_mc/pinned_logo_header.dart';

void main() {
  testWidgets(
    'foreign choices auto-scroll in opposing rows, omit Hindi and Sanskrit, and keep selection',
    (tester) async {
      String? selected;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(extensions: const [AppPalette.light]),
          home: Scaffold(
            body: SizedBox(
              width: 320,
              child: ForeignLanguageHomeSection(
                listings: const [],
                selected: 'English',
                onSelected: (value) => selected = value,
                onOpen: (_) {},
                onViewAll: () {},
              ),
            ),
          ),
        ),
      );
      expect(find.text('Hindi'), findsNothing);
      expect(find.text('Sanskrit'), findsNothing);
      expect(find.byType(AutoLanguageRow), findsNWidgets(2));
      final chipRows = tester
          .widgetList<FilterChip>(find.byType(FilterChip))
          .map((chip) => tester.getTopLeft(find.byWidget(chip)).dy)
          .toSet();
      expect(chipRows.length, 2);
      ScrollPosition position(int row) => tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byKey(ValueKey('foreign-language-row-$row')),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      await tester.pump(const Duration(milliseconds: 80));
      final first = position(0).pixels;
      final second = position(1).pixels;
      await tester.pump(const Duration(seconds: 1));
      expect(position(0).pixels, greaterThan(first));
      expect(position(1).pixels, lessThan(second));
      await tester.tap(find.text('French'));
      expect(selected, 'French');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  Map<String, dynamic> listing({
    required String title,
    String type = 'online',
    String category = 'foreign_languages',
    String subcategory = '',
    bool hidden = false,
    bool demo = false,
    bool academy = false,
  }) {
    return {
      'id': title,
      'title': title,
      'listing_type': type,
      'category': category,
      'subcategory': subcategory,
      'hidden': hidden,
      'is_demo': demo,
      'is_academy': academy,
    };
  }

  test('a language chip matches title, topic, category, and expertise', () {
    expect(
      listingMatchesForeignLanguage(
        listing(title: 'Evening French', subcategory: 'Conversation'),
        'French',
      ),
      isTrue,
    );
    expect(
      listingMatchesForeignLanguage(
        listing(title: 'Beginners', subcategory: 'Mandarin Chinese'),
        'Mandarin',
      ),
      isTrue,
    );
    expect(
      listingMatchesForeignLanguage({
        ...listing(title: 'Hidden French'),
        'hidden': true,
      }, 'French'),
      isFalse,
    );
    expect(
      listingMatchesForeignLanguage(
        listing(
          title: 'City quiz',
          type: 'competition',
          subcategory: 'Spanish',
        ),
        'Spanish',
      ),
      isFalse,
    );
    expect(
      listingMatchesForeignLanguage(
        listing(
          title: 'Academy batch',
          type: 'competition',
          academy: true,
          subcategory: 'Arabic',
        ),
        'Arabic',
      ),
      isTrue,
    );
  });

  test('others keeps language classes that are not one of the named chips', () {
    final dutch = listing(title: 'Dutch for travel', subcategory: 'Dutch');
    final french = listing(title: 'French cafe', subcategory: 'French');
    expect(listingMatchesOtherForeignLanguage(dutch), isTrue);
    expect(listingMatchesOtherForeignLanguage(french), isFalse);
    expect(
      foreignLanguageListings([
        dutch,
        french,
      ], 'Others').map((item) => item['title']),
      ['Dutch for travel'],
    );
  });

  testWidgets('catalogue pages show the home footer', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const PinnedLogoPage(children: [Text('Competitions')]),
      ),
    );
    expect(find.text('Masters'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the footer returns to the chosen home tab', (tester) async {
    var chosen = -1;
    AppTabs.go = (index) => chosen = index;
    addTearDown(() => AppTabs.go = null);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: SizedBox(),
          bottomNavigationBar: AppFooter(selected: 2),
        ),
      ),
    );
    await tester.tap(find.text('Classes'));
    await tester.pump();
    expect(chosen, 1);
    expect(tester.takeException(), isNull);
  });
}
