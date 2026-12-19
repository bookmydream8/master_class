import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/academy_shortcut.dart';
import 'package:master_class_mc/app_theme.dart';
import 'package:master_class_mc/expertise_field.dart';
import 'package:master_class_mc/home_directory_tabs.dart';
import 'package:master_class_mc/learning_quote_line.dart';
import 'package:master_class_mc/learning_quotes.dart';
import 'package:master_class_mc/profile_role.dart';

void main() {
  test(
    'random quote rotation alternates topics and includes general reflections',
    () {
      final random = Random(7);
      var index = 0;
      final topics = <String>{};
      for (var i = 0; i < 100; i++) {
        final next = nextLearningQuoteIndex(
          bundledLearningQuotes,
          index,
          random,
        );
        expect(
          bundledLearningQuotes[next].topic,
          isNot(bundledLearningQuotes[index].topic),
        );
        topics.add(bundledLearningQuotes[next].topic);
        index = next;
      }
      expect(topics, contains('scripture'));
      expect(topics.length, greaterThan(5));
    },
  );
  testWidgets(
    'wisdom card rotates after twelve seconds with a transparent magenta frame',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: LearningQuoteLine(
              quotes: [
                LearningQuote(text: 'First wisdom', author: 'Source one'),
                LearningQuote(text: 'Second wisdom', author: 'Source two'),
              ],
            ),
          ),
        ),
      );
      expect(find.text('First wisdom'), findsOneWidget);
      final first = tester
          .widget<Container>(
            find
                .ancestor(
                  of: find.text('First wisdom'),
                  matching: find.byType(Container),
                )
                .first,
          )
          .decoration;
      await tester.pump(const Duration(seconds: 12));
      expect(find.text('Second wisdom'), findsOneWidget);
      final second = tester
          .widget<Container>(
            find
                .ancestor(
                  of: find.text('Second wisdom'),
                  matching: find.byType(Container),
                )
                .first,
          )
          .decoration;
      expect(first, second);
      final frame = second! as BoxDecoration;
      expect(frame.gradient, isNull);
      expect(frame.color, isNull);
      expect((frame.border! as Border).top.color, const Color(0xFFD81B8C));
      expect(
        tester.widget<Text>(find.byKey(const Key('wisdom-quote'))).style!.color,
        Colors.black,
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('wisdom-quote'))).maxLines,
        2,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('animated quotes can change length without layout errors', (
    tester,
  ) async {
    Widget view(String text) => MaterialApp(
      home: Scaffold(
        body: LearningQuoteLine(
          animate: true,
          quotes: [LearningQuote(text: text, author: 'Ada')],
        ),
      ),
    );
    await tester.pumpWidget(view('Keep learning'));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(
      view('A much longer quote about practising and learning every day'),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  test('quotes fall back when the network and cache are empty', () async {
    final library = QuoteLibrary(
      fetch: () async => throw StateError('offline'),
      readCache: () async => null,
      writeCache: (_, _) async {},
      fallback: bundledLearningQuotes,
    );
    final quotes = await library.load();
    expect(quotes, bundledLearningQuotes);
    expect(quotes.length, greaterThanOrEqualTo(9));
    expect(quotes.first.line, contains(' by '));
  });

  test('a fresh quote set is cached and reused for a day', () async {
    final saved = <LearningQuote>[];
    DateTime? savedAt;
    final clock = DateTime(2026, 12, 12, 9);
    final library = QuoteLibrary(
      clock: () => clock,
      fetch: () async => const [
        LearningQuote(text: 'Keep learning', author: 'Ada'),
      ],
      readCache: () async => saved.isEmpty || savedAt == null
          ? null
          : CachedQuotes(quotes: saved, savedAt: savedAt!),
      writeCache: (quotes, at) async {
        saved
          ..clear()
          ..addAll(quotes);
        savedAt = at;
      },
    );
    final first = await library.load();
    expect(first.single.line, 'Keep learning by Ada');
    expect(savedAt, clock);
    final again = await library.load();
    expect(again.single.text, 'Keep learning');
  });

  test('zen quotes parse into quote by author lines', () {
    final quotes = parseZenQuotes(
      '[{"q":"Learn deeply","a":"Ada"},{"q":"","a":"Skip"}]',
    );
    expect(quotes.single.line, 'Learn deeply by Ada');
  });

  test('academy button chooses sign-in, create, or the owned academy', () {
    expect(
      academyShortcutFor(signedIn: false, owned: 0),
      AcademyShortcut.signIn,
    );
    expect(
      academyShortcutFor(signedIn: true, owned: 0),
      AcademyShortcut.create,
    );
    expect(academyShortcutFor(signedIn: true, owned: 1), AcademyShortcut.open);
    expect(
      academyShortcutFor(signedIn: true, owned: 2),
      AcademyShortcut.choose,
    );
    expect(profileIsMaster('Learner'), isFalse);
  });

  testWidgets('several academies offer each one and create new', (
    tester,
  ) async {
    String? choice;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              choice = await showDialog<String>(
                context: context,
                builder: (_) => const AcademyPickerDialog(
                  academies: [
                    ManagedAcademy(id: 'a', name: 'Raga House'),
                    ManagedAcademy(id: 'b', name: 'Tabla Studio'),
                  ],
                ),
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Raga House'), findsOneWidget);
    expect(find.text('Create new academy'), findsOneWidget);
    await tester.tap(find.text('Create new academy'));
    await tester.pumpAndSettle();
    expect(choice, academyCreateChoice);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the quote line stays still and readable for tests', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: LearningQuoteLine(
            animate: false,
            quotes: [LearningQuote(text: 'Keep learning', author: 'Ada')],
          ),
        ),
      ),
    );
    expect(find.text('Keep learning'), findsOneWidget);
    expect(find.text('Ada'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('expertise search can add a custom value', (tester) async {
    final selected = <String>{};
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: ExpertiseField(
            choices: const ['Music', 'Music · Guitar'],
            selected: selected,
            onChanged: (values) {
              selected
                ..clear()
                ..addAll(values);
            },
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Pottery');
    await tester.pump();
    expect(find.text('Add "Pottery"'), findsOneWidget);
    await tester.tap(find.text('Add "Pottery"'));
    await tester.pump();
    expect(selected, {'Pottery'});
  });

  testWidgets('the Academy button opens from the Academy tab', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: HomeDirectoryTabs(
            listings: const [],
            physicalCity: 'Pune',
            eventCity: 'Pune',
            initialTab: 'Academy',
            locate: false,
            previewAcademies: const [],
            onOpenListing: (_) {},
            onAcademy: () => opened = true,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('discovery-Academy')), findsOneWidget);
    expect(find.byKey(const ValueKey('discovery-Summer Camp')), findsOneWidget);
    final rows = {
      for (final name in homeTabNames)
        tester.getTopLeft(find.byKey(ValueKey('discovery-$name'))).dy,
    };
    expect(rows.length, 2);
    for (final name in homeTabNames) {
      final circle = tester.getRect(find.byKey(ValueKey('discovery-$name')));
      expect(circle.left, greaterThanOrEqualTo(0));
      expect(circle.right, lessThanOrEqualTo(320));
    }

    expect(find.text('Create or open your academy'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('discovery-Academy')));
    await tester.pump();
    expect(opened, isTrue);
    expect(
      find.text('No nearby academies with a location yet'),
      findsOneWidget,
    );
  });
}
