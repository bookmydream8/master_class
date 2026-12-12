import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/auth_profile.dart';
import 'package:master_class_mc/city_areas.dart';
import 'package:master_class_mc/city_area_seeds.dart';
import 'package:master_class_mc/masters_page.dart';

void main() {
  test('areas are deduped, sorted, and read from the new list first', () {
    expect(
      sortAreas([' whitefield ', 'Indiranagar', 'indiranagar', 'A']),
      ['Indiranagar', 'whitefield'],
    );
    expect(normalizeAreaName('A'), isEmpty);
    expect(
      readStoredAreas({
        'areas': ['Koramangala', 'HSR Layout'],
        'nearbyAreas': ['Jayanagar'],
        'area': 'Indiranagar',
      }),
      ['HSR Layout', 'Koramangala'],
    );
    expect(
      readStoredAreas({'area': 'Indiranagar', 'preferredPhysicalArea': 'Hebbal'}),
      ['Indiranagar'],
    );
    expect(firstArea(['Whitefield', 'Hebbal']), 'Hebbal');
  });

  test('overpass suburbs become a sorted area list', () {
    const body = '''
{"elements":[
  {"tags":{"name":"Whitefield","place":"suburb"}},
  {"tags":{"name":"Indiranagar","place":"neighbourhood"}},
  {"tags":{"name":"Park","place":"park"}},
  {"tags":{"name":"indiranagar","place":"quarter"}}
]}''';
    expect(parseOverpassAreas(body), ['Indiranagar', 'Whitefield']);
  });

  test('an empty city document is filled from the bundled seed', () async {
    final writes = <String, List<String>>{};
    final directory = CityAreaDirectory(
      readStored: (_) async => const [],
      writeStored: (slug, names, source) async {
        writes[slug] = [source, ...names];
      },
      fetchRemote: (_) async => null,
      seeds: bundledCityAreas,
    );
    final names = await directory.namesFor('Bangalore');
    expect(names, contains('Indiranagar'));
    expect(names, contains('Jayanagar'));
    expect(names, orderedEquals([...names]..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()))));
    expect(writes['bangalore']?.first, 'seed');
  });

  test('a stored city list is reused and a custom area is appended once', () async {
    var stored = ['Jayanagar', 'Indiranagar'];
    final directory = CityAreaDirectory(
      readStored: (_) async => stored,
      writeStored: (_, names, _) async => stored = names,
      appendStored: (_, added, names) async {
        expect(added, 'Whitefield');
        stored = names;
      },
      fetchRemote: (_) async => throw StateError('network'),
    );
    expect(await directory.namesFor('Bangalore'), ['Indiranagar', 'Jayanagar']);
    final added = await directory.add('Bangalore', ' Whitefield ');
    expect(added, ['Indiranagar', 'Jayanagar', 'Whitefield']);
    expect(await directory.add('Bangalore', 'whitefield'), added);
  });

  test('masters match an area in the list or the legacy field', () {
    final listed = PublicMaster(
      id: 'ada',
      name: 'Ada',
      categoryId: 'music',
      skills: const ['Music'],
      city: 'Bangalore',
      area: 'Indiranagar',
      nearbyAreas: const ['Indiranagar', 'Jayanagar'],
    );
    final legacy = PublicMaster(
      id: 'dev',
      name: 'Dev',
      categoryId: 'yoga',
      skills: const ['Yoga'],
      city: 'Bangalore',
      area: 'Hebbal',
    );
    expect(
      filterMasters([listed, legacy], city: 'Bangalore', area: 'Jayanagar')
          .map((master) => master.id),
      ['ada'],
    );
    expect(
      filterMasters([listed, legacy], city: 'Bangalore', area: 'Hebbal')
          .map((master) => master.id),
      ['dev'],
    );
    expect(
      masterServesArea(
        chosen: 'Jayanagar',
        areas: listed.nearbyAreas,
        legacyArea: listed.area,
      ),
      isTrue,
    );
  });

  testWidgets('the area dropdown offers a sorted list and Add', (tester) async {
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                picked = await showModalBottomSheet<String>(
                  context: context,
                  builder: (context) => const AreaSearchSheet(
                    title: 'Areas in Bangalore',
                    values: ['Whitefield', 'Indiranagar'],
                    addLabel: 'Add area',
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Indiranagar'), findsOneWidget);
    expect(find.text('Whitefield'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Koramangala');
    await tester.pump();
    expect(find.text('Add "Koramangala"'), findsOneWidget);
    await tester.tap(find.text('Add "Koramangala"'));
    await tester.pumpAndSettle();
    expect(picked, 'Koramangala');
  });
}
