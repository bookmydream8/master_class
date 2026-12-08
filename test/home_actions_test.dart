import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/app_theme.dart';
import 'package:master_class_mc/class_groups.dart';
import 'package:master_class_mc/home_actions.dart';
import 'package:master_class_mc/request_board.dart';

void main() {
  test('group learners are deduplicated across classes', () {
    const anita = RosterPerson(
      userId: 'learner',
      name: 'Anita',
      contact: '9845011122',
      joined: '1 Dec',
      attendance: '3 of 4',
      classes: [],
      paid: 1000,
      due: 1500,
      attended: 3,
      sessions: 4,
      nextDue: '1 Jan',
    );
    final people = aggregateLearners({
      'Hindustani vocals': [anita],
      'Guitar basics': [anita],
    });
    expect(people, hasLength(1));
    expect(people.single.classes, ['Hindustani vocals', 'Guitar basics']);
    expect(people.single.paid, 2000);
    expect(people.single.pending, 1000);
    expect(people.single.attended, 6);
    expect(people.single.sessions, 8);
  });

  test('monthly earnings add class fees and keep group lines', () {
    const anita = RosterPerson(
      userId: 'learner',
      name: 'Anita',
      contact: '',
      joined: '',
      attendance: '',
      classes: [],
      paid: 1200,
      due: 1500,
      attended: 3,
      sessions: 4,
    );
    final summary = summarizeEarnings(
      classes: {
        'Vocals': [anita],
      },
      groups: {
        'Morning music': [anita],
      },
      salaryPaid: 15000,
    );
    expect(summary.collected, 1200);
    expect(summary.pending, 300);
    expect(summary.salaryPaid, 15000);
    expect(summary.classes.single.label, 'Vocals');
    expect(summary.groups.single.pending, 300);
  });

  test('triangle hits the centre and misses the corner', () {
    final up = trianglePath(const Size(100, 100), true);
    expect(up.contains(const Offset(50, 30)), isTrue);
    expect(up.contains(const Offset(4, 4)), isFalse);
    final down = trianglePath(const Size(100, 100), false);
    expect(down.contains(const Offset(50, 20)), isTrue);
    expect(down.contains(const Offset(4, 96)), isFalse);
  });

  test('requested classes sort by votes then newest', () {
    final items = [
      {
        'listing_kind': 'class_request',
        'title': 'Older',
        'city': 'Bangalore',
        'vote_count': 2,
        'createdAt': '2026-01-01',
      },
      {
        'listing_kind': 'class_request',
        'title': 'Popular',
        'city': 'Bangalore',
        'vote_count': 9,
        'createdAt': '2026-01-02',
      },
      {
        'listing_kind': 'class_request',
        'title': 'Elsewhere',
        'city': 'Mysore',
        'vote_count': 20,
        'createdAt': '2026-01-03',
      },
    ];
    final ranked = requestListings(items, city: 'Bangalore');
    expect(ranked.map((item) => item['title']), ['Popular', 'Older']);
    final newest = requestListings(items, city: 'Bangalore', sort: 'newest');
    expect(newest.first['title'], 'Popular');
  });

  testWidgets('action triangles fit a 360px phone', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: HomeActionTriangle(
              onClasses: () => taps++,
              onCompetitions: () {},
              onEvents: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Classes'));
    await tester.pump();
    expect(taps, 1);
  });
}
