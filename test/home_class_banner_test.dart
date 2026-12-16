import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/home_class_banner.dart';

void main() {
  testWidgets('banner expires after ten seconds and does not restart on rebuild', (tester) async {
    Widget view() => MaterialApp(home: Scaffold(body: HomeClassBanner(
      listings: const [{'id': 'class1', 'title': 'Featured music class', 'listing_type': 'physical', 'image_ref': 'asset:logo_jna.png'}],
      header: (_) => const SizedBox(height: 90, child: Text('Header')),
      search: (_) => TextButton(onPressed: () {}, child: const Text('Search')),
    )));
    await tester.pumpWidget(view());
    await tester.pump(const Duration(seconds: 9));
    expect(find.text('Featured music class'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('home-banner-title')), findsNothing);
    await tester.pumpWidget(view());
    expect(find.byKey(const Key('home-banner-title')), findsNothing);
    expect(find.text('Search'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no photo or hidden classes leave normal header visible', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HomeClassBanner(
      listings: const [
        {'id': 'no-photo', 'listing_type': 'online'},
        {'id': 'hidden', 'listing_type': 'physical', 'hidden': true, 'image_ref': 'asset:logo_jna.png'},
      ],
      header: (_) => const Text('Header'), search: (_) => const Text('Search'),
    ))));
    expect(find.byKey(const Key('home-banner-title')), findsNothing);
    expect(find.text('Header'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
