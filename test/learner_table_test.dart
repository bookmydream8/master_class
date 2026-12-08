import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/app_theme.dart';
import 'package:master_class_mc/class_roster.dart';
import 'package:master_class_mc/learner_table.dart';

void main() {
  test('learner codes increment and prefill skips people already added', () {
    expect(nextLearnerCode(['MC-0004', 'note']), 'LR-0001');
    expect(nextLearnerCode(['LR-0001', 'LR-0004']), 'LR-0005');
    const saved = [
      LearnerRow(
        mcId: 'LR-0001',
        name: 'Ananya Rao',
        sourceKey: 'vocals:ananya',
      ),
    ];
    final rows = prefillLearnerRows(saved, [
      const LearnerSeed(sourceKey: 'vocals:ananya', name: 'Ananya Rao'),
      const LearnerSeed(
        sourceKey: 'guitar:kabir',
        name: 'Kabir Shah',
        phone: '9845098765',
        feeAmount: 1800,
        className: 'Guitar basics',
      ),
      const LearnerSeed(sourceKey: 'blank', name: '  '),
    ]);
    expect(rows.map((row) => row.mcId).toList(), ['LR-0001', 'LR-0002']);
    expect(rows.last.name, 'Kabir Shah');
    expect(rows.last.phone, '9845098765');
    expect(proposeLearnerRows(saved, const []), isEmpty);
  });

  test('enrolment fees become paid or due for this month', () {
    final seeds = seedsFromEnrolments(
      classId: 'vocals',
      className: 'Hindustani vocals',
      branchName: 'Jayanagar',
      groupName: 'Weekend music',
      enrollments: const [
        ClassEnrollment(
          mcId: 'MC100001',
          userId: 'u1',
          userName: 'Ananya Rao',
          attendees: [Attendee(id: 'a1', name: 'Ananya Rao', phone: '9845012345')],
        ),
      ],
      fees: const [
        FeeLine(
          mcId: 'MC100001',
          attendeeId: 'a1',
          attendeeName: 'Ananya Rao',
          amountDue: 2500,
          amountPaid: 2500,
          unitAmount: 2500,
          monthsBilled: 1,
          feePeriod: 'month',
        ),
      ],
    );
    expect(seeds.single.feeStatus, 'paid');
    expect(seeds.single.amountPaid, 2500);
    expect(seeds.single.phone, '9845012345');
    expect(seeds.single.className, 'Hindustani vocals');

    final student = seedFromStudent('s1', {
      'name': 'Kabir Shah',
      'phone': '9845098765',
      'unitAmount': 1800,
      'feePeriod': 'month',
      'monthsBilled': 2,
      'amountPaid': 1800,
      'className': 'Guitar basics',
    });
    expect(student?.feeStatus, 'due');
    expect(student?.amountPaid, 0);
    expect(
      monthCollected(unit: 1800, due: 3600, paid: 1800),
      0,
    );
    expect(monthCollected(unit: 1800, due: 1800, paid: 1800), 1800);
  });

  test('search, class, branch, and fee filters narrow the month totals', () {
    final board = sampleLearnerBoard();
    final due = filterLearners(
      board.rows,
      const LearnerQuery(feeStatus: 'due'),
    );
    expect(due.map((row) => row.name), ['Kabir Shah', 'Diya Nair']);
    final music = filterLearners(
      board.rows,
      const LearnerQuery(classOrGroup: 'Weekend music', search: 'meher'),
    );
    expect(music.single.name, 'Meher Iyer');
    final branch = filterLearners(
      board.rows,
      const LearnerQuery(branch: 'Jayanagar'),
    );
    expect(branch, hasLength(2));
    final totals = monthFeeTotals(board.rows);
    expect(totals.total, 4700);
    expect(totals.collected, 2900);
    expect(totals.due, 1800);
  });

  test('custom columns can be added, renamed, reordered, and removed', () {
    final first = addLearnerColumn(
      const [],
      name: 'Instrument',
      type: 'dropdown',
      options: ['Vocals', ' Guitar '],
    );
    expect(first?.id, 'c1');
    expect(first?.options, ['Vocals', 'Guitar']);
    expect(
      addLearnerColumn(const [], name: 'Level', type: 'dropdown'),
      isNull,
    );
    final second = addLearnerColumn([first!], name: 'Parent', type: 'text');
    var columns = [first, second!];
    columns = renameLearnerColumn(columns, 'c2', 'Guardian');
    expect(columns.last.name, 'Guardian');
    columns = moveLearnerColumn(columns, 1, -1);
    expect(columns.first.name, 'Guardian');
    final rows = dropColumnValues(const [
      LearnerRow(mcId: 'LR-0001', name: 'Ananya', custom: {'c1': 'Vocals', 'c2': 'Meera'}),
    ], 'c1');
    expect(rows.single.custom, {'c2': 'Meera'});
    expect(
      addLearnerColumn(
        List.generate(
          learnerColumnLimit,
          (index) => LearnerColumn(id: 'c$index', name: 'C$index', type: 'text'),
        ),
        name: 'Extra',
        type: 'text',
      ),
      isNull,
    );
  });

  test('csv keeps commas inside quotes', () {
    const rows = [
      LearnerRow(
        mcId: 'LR-0001',
        name: 'Rao, Ananya',
        phone: '9845012345',
        feeAmount: 2500,
        className: 'Hindustani vocals',
        feeStatus: 'paid',
        amountPaid: 2500,
        custom: {'c1': 'Vocals'},
      ),
    ];
    final csv = learnersCsv(const [
      LearnerColumn(id: 'c1', name: 'Instrument', type: 'text'),
    ], rows);
    expect(csv.split('\n').first, contains('MC ID,Name,Phone'));
    expect(csv, contains('"Rao, Ananya"'));
    expect(csv, contains('Monthly'));
    expect(csv, contains('Vocals'));
  });

  testWidgets('learners table fits a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: LearnersTableScreen(
          tableId: 'preview',
          preview: sampleLearnerBoard(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('LR-0001'), findsOneWidget);
    expect(find.text('Ananya Rao'), findsOneWidget);
    expect(find.textContaining('Fees'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.enterText(find.byKey(const Key('learner-search')), 'Kabir');
    await tester.pump();
    expect(find.text('Ananya Rao'), findsNothing);
    expect(find.text('Kabir Shah'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
