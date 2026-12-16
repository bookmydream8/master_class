import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:master_class_mc/listing_pages.dart';
import 'package:master_class_mc/requirements_page.dart';

void main() {
  testWidgets('requirements keep paging beyond empty filtered batches', (tester) async {
    var pages = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child:
      PageWindow<String>(
        remote: true, localItems: const [], idOf: (item) => item,
        empty: const Text('No requirements'),
        itemBuilder: (item) => Text(item),
        loadRemote: (_) async {
          pages++;
          return RemotePage(items: pages < 10 ? <String>[] : ['Matching requirement'], hasMore: pages < 10);
        },
      ),
    ))));
    await tester.pumpAndSettle();
    expect(pages, 10);
    expect(find.text('Matching requirement'), findsOneWidget);
    expect(find.text('No requirements'), findsNothing);
  });
  test('online requirements are visible regardless of the selected city', () {
    final online = {'listing_kind': 'class_request', 'request_mode': 'online', 'city': 'Delhi'};
    expect(requirementMatches(online, mode: 'online', city: 'Pune'), isTrue);
    expect(requirementMatches(online, mode: 'physical', city: 'Delhi'), isFalse);
  });
  test('offline requirements use the selected city including aliases', () {
    final offline = {'listing_kind': 'class_request', 'request_mode': 'physical', 'city': 'Bangalore'};
    expect(requirementMatches(offline, mode: 'physical', city: 'Bengaluru'), isTrue);
    expect(requirementMatches(offline, mode: 'physical', city: 'Pune'), isFalse);
  });
  test('legacy modes work and hidden or unrelated posts are excluded', () {
    expect(requirementMatches({'listing_kind': 'class_request', 'type': 'offline_class', 'city': 'Pune'}, mode: 'physical', city: 'Pune'), isTrue);
    expect(requirementMatches({'listing_kind': 'class_request', 'type': 'online_class'}, mode: 'online'), isTrue);
    expect(requirementMatches({'listing_kind': 'class_request', 'hidden': true}, mode: 'online'), isFalse);
    expect(requirementMatches({'listing_type': 'online'}, mode: 'online'), isFalse);
  });
}
