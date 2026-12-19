import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/home_motion.dart';
import 'package:master_class_mc/app_theme.dart';
import 'package:master_class_mc/language_section.dart';

void main() {
  Widget page(
    Widget child, {
    bool reducedMotion = false,
    double textScale = 1,
  }) => MaterialApp(
    theme: ThemeData(extensions: const [AppPalette.light]),
    home: MediaQuery(
      data: MediaQueryData(
        disableAnimations: reducedMotion,
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(body: SizedBox(width: 320, child: child)),
    ),
  );

  testWidgets(
    'circles move clockwise while their original actions remain attached',
    (tester) async {
      int? tapped;
      final carousel = ClockwiseCircleCarousel(
        children: List.generate(
          8,
          (i) => TextButton(
            key: ValueKey('circle-$i'),
            onPressed: () => tapped = i,
            child: Text('Choice $i'),
          ),
        ),
      );
      await tester.pumpWidget(page(carousel));
      final start = tester.getTopLeft(find.byKey(const ValueKey('circle-0')));
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 4));
      final end = tester.getTopLeft(find.byKey(const ValueKey('circle-0')));
      expect(end.dx, greaterThan(start.dx));
      expect(end.dy, start.dy);
      // At the right-hand turn the top-right choice moves down.
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('circle-3'))).dy,
        greaterThan(start.dy),
      );
      await tester.tap(find.byKey(const ValueKey('circle-0')));
      expect(tapped, 0);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'language rows travel in opposite directions and keep language taps',
    (tester) async {
      String? chosen;
      await tester.pumpWidget(
        page(
          LanguageSection(
            listings: const [],
            onOpen: (value) => chosen = value,
          ),
          textScale: 1.4,
        ),
      );
      expect(find.byType(AutoLanguageRow), findsNWidgets(2));
      ScrollPosition position(int row) => tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byKey(ValueKey('language-row-$row')),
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
      await tester.tap(find.textContaining('Kannada'));
      expect(chosen, 'Kannada');
      expect(find.textContaining('Santali'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('reduced motion keeps both rails and circles stationary', (
    tester,
  ) async {
    await tester.pumpWidget(
      page(
        Column(
          children: [
            const ClockwiseCircleCarousel(
              children: [Text('Academy'), Text('Online')],
            ),
            AutoLanguageRow(
              children: List.generate(
                5,
                (i) => SizedBox(
                  width: 200,
                  height: 50,
                  child: Text('Language $i'),
                ),
              ),
            ),
          ],
        ),
        reducedMotion: true,
      ),
    );
    final start = tester.getTopLeft(find.text('Academy'));
    await tester.pump(const Duration(seconds: 15));
    expect(tester.getTopLeft(find.text('Academy')), start);
    expect(
      tester
          .state<ScrollableState>(find.byType(Scrollable).last)
          .position
          .pixels,
      0,
    );
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}
