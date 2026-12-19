import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/add_teacher.dart';
import 'package:master_class_mc/academy_branches.dart';
import 'package:master_class_mc/masters_page.dart';
import 'package:master_class_mc/app_theme.dart';
import 'package:master_class_mc/schedule_academies.dart';
import 'package:master_class_mc/spark_logic.dart';
import 'package:master_class_mc/madhura_board.dart';
import 'package:master_class_mc/spark_pages.dart';

void main() {
  testWidgets('academy creation can use a full page instead of a popup', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: const CreateAcademyDialog(fullPage: true)));
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Create new academy'), findsOneWidget);
    expect(find.text('Academy name'), findsOneWidget);
    await tester.tap(find.text('Create academy'));
    await tester.pump();
    expect(find.text('Enter an academy name.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('academy schedule row opens management and exposes deletion only when permitted', (tester) async {
    var opened = 0;
    var deleted = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Column(children: [
      AcademyScheduleCard(name: 'Owned academy', onOpen: () => opened++, onDelete: () => deleted++),
      AcademyScheduleCard(name: 'Joined academy', onOpen: () => opened++),
    ]))));
    expect(find.byTooltip('Delete academy'), findsOneWidget);
    await tester.tap(find.text('Owned academy'));
    expect(opened, 1);
    await tester.tap(find.byTooltip('Delete academy'));
    expect(deleted, 1);
    expect(opened, 1);
  });
  testWidgets('all schedule listing types stay visible outside the current week', (tester) async {
    final later = DateTime.now().add(const Duration(days: 100)).toIso8601String().substring(0, 10);
    final records = <Map<String, dynamic>>[
      for (final type in ['online', 'physical', 'event', 'competition'])
        {'id': type, 'title': 'Scheduled $type', 'listing_type': type, 'start_date': later},
    ];
    expect(weekSchedule(records, DateTime.now()), isEmpty);
    expect(weekSchedule([...records, records.first], DateTime.now(), currentWeekOnly: false).length, 4);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: MySchedulePage(
      listen: false, listings: records,
      academies: const [AcademySchedulePreview(name: 'My academy', role: 'owner')],
    )));
    await tester.pumpAndSettle();
    for (final type in ['online', 'physical', 'event', 'competition']) {
      expect(find.text('Scheduled $type'), findsOneWidget);
    }
    expect(find.text('My academy'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('posted and joined summer camps appear beyond this week without duplicates', (tester) async {
    final later = DateTime.now().add(const Duration(days: 90)).toIso8601String().substring(0, 10);
    final posted = <String, dynamic>{'id': 'camp-post', 'title': 'Posted summer camp', 'is_summer_camp': true, 'listing_type': 'physical', 'start_date': later};
    final joined = <String, dynamic>{'id': 'camp-join', 'title': 'Joined summer event', 'is_summer_camp': true, 'listing_type': 'event', 'start_date': later};
    expect(scheduleSummerCamps([posted, joined, posted]).length, 2);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: MySchedulePage(
      listen: false, listings: [posted, joined, posted],
    )));
    await tester.pumpAndSettle();
    expect(find.text('Summer Camps'), findsOneWidget);
    expect(find.text('Posted summer camp'), findsOneWidget);
    expect(find.text('Joined summer event'), findsOneWidget);
    expect(find.textContaining('Joined / Interested'), findsNothing);
    expect(find.textContaining('Posted by you'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('the academy form keeps its field until the dialog closes', (
    tester,
  ) async {
    AcademyCreateResult? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              saved = await showDialog<AcademyCreateResult>(
                context: context,
                builder: (_) => const CreateAcademyDialog(),
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Raga House');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(saved?.name, 'Raga House');
    expect(tester.takeException(), isNull);
  });

  testWidgets('an empty academy name stays on the form', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: CreateAcademyDialog())),
    );
    await tester.tap(find.text('Create'));
    await tester.pump();
    expect(find.text('Enter an academy name.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('my schedule includes a class posted for this IST week and a new enrolment', () {
    final now = DateTime.utc(2026, 12, 11, 18, 40);
    final week = weekSchedule([
      {
        'id': 'new-demo',
        'title': 'Evening raag',
        'listing_type': 'online',
        'start_date': '2026-12-12',
        'start_time': '18:00',
        'city': 'Pune',
        'creatorId': 'me',
      },
      {
        'listingId': 'joined-1',
        'title': 'Joined tabla',
        'schedule': '2026-12-13 · 09:30',
        'city': 'Pune',
      },
      {
        'id': 'old',
        'title': 'Last month',
        'listing_type': 'physical',
        'start_date': '2026-11-01',
      },
      {
        'id': 'academy-class',
        'title': 'Branch batch',
        'listing_type': 'physical',
        'is_academy': true,
      },
    ], now);
    expect(week.map((item) => item.title), ['Evening raag', 'Joined tabla']);
    expect(
      undatedOwnTitles(const [
        {'title': 'Branch batch', 'is_academy': true, 'listing_type': 'physical'},
        {'title': 'Evening raag', 'start_date': '2026-12-12'},
      ]),
      ['Branch batch'],
    );
  });

  test('an owned academy stays an owner membership', () {
    final merged = mergeAcademyMemberships(
      owned: const {'a': 'Raga House'},
      teaching: const {'a', 'b'},
      learning: const {'a', 'c'},
    );
    String roleOf(String id) => merged.firstWhere((item) => item.id == id).role;
    expect(roleOf('a'), 'owner');
    expect(roleOf('b'), 'teacher');
    expect(roleOf('c'), 'learner');
  });

  testWidgets('my schedule shows compact academy links without branch management', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const MySchedulePage(
          listen: false,
          academies: [
            AcademySchedulePreview(
              name: 'Raga House',
              role: 'owner',
              branches: [
                ScheduleBranchLine(name: 'North', classes: ['Evening raag']),
              ],
            ),
            AcademySchedulePreview(
              name: 'Tabla Studio',
              role: 'learner',
              branches: [
                ScheduleBranchLine(name: 'South', classes: ['Morning']),
              ],
            ),
          ],
        ),
      ),
    );
    expect(find.text('Raga House'), findsOneWidget);
    expect(find.text('Evening raag · Ongoing'), findsNothing);
    expect(find.text('Add branch'), findsNothing);
    expect(find.text('Add new academy'), findsOneWidget);
    expect(find.text('Teachers'), findsNothing);
    expect(find.text('Learners'), findsNothing);
    expect(find.textContaining('View only'), findsNothing);
    expect(find.text('Morning · Ongoing'), findsNothing);
  });

  testWidgets('the post sheet offers create academy through one callback', (
    tester,
  ) async {
    var academies = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: PostCreateSheet(
            onClass: () {},
            onRequest: () {},
            onDemo: () {},
            onAcademy: () => academies++,
          ),
        ),
      ),
    );
    expect(find.text('Create academy'), findsOneWidget);
    await tester.tap(find.text('Create academy'));
    await tester.pump();
    expect(academies, 1);
    expect(tester.takeException(), isNull);
  });

  test('an active teacher cannot be added twice', () {
    expect(teacherRecordBlocksAdd(const {'status': 'active'}, exists: true), isTrue);
    expect(teacherRecordBlocksAdd(null, exists: false), isFalse);
    expect(teacherRecordBlocksAdd(const {'status': 'left'}, exists: true), isFalse);
    final saved = teacherActivationMap(
      const TeacherPick(uid: 'teacher', name: 'Asha', mcId: 'MC100245', salary: 1000),
    );
    expect(saved['userId'], 'teacher');
    expect(saved['status'], 'active');
  });

  test('teacher search reuses the master name filter', () {
    final matches = mastersForTeacherSearch(const [
      PublicMaster(id: 'a', name: 'Asha Rao', categoryId: 'music', skills: ['Tabla'], city: 'Pune'),
      PublicMaster(id: 'b', name: 'Ravi', categoryId: 'yoga', skills: [], city: 'Pune'),
    ], 'asha');
    expect(matches.map((master) => master.id), ['a']);
  });

  testWidgets('add teacher keeps its fields and saves the chosen master', (
    tester,
  ) async {
    TeacherPick? saved;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: AddTeacherForm(
            masters: const [
              PublicMaster(
                id: 'asha',
                name: 'Asha Rao',
                categoryId: 'music',
                skills: [],
                city: 'Pune',
                mcId: 'MC100245',
              ),
            ],
            branches: const [AcademyBranchChoice(id: 'north', name: 'North')],
            onSave: (pick) async => saved = pick,
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField).first, 'Asha');
    await tester.pump();
    await tester.tap(find.text('Asha Rao'));
    await tester.pump();
    await tester.ensureVisible(find.text('Add teacher'));
    await tester.tap(find.text('Add teacher'));
    await tester.pump();
    expect(saved?.uid, 'asha');
    expect(saved?.mcId, 'MC100245');
    expect(tester.takeException(), isNull);
  });
}
