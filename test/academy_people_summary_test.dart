import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/academy_people_summary.dart';
import 'package:master_class_mc/branch_invitations.dart';

void main() {
  test('all branches appear and people shared between classes count once', () {
    final rows = academyBranchPeopleCounts(
      branches: [
        {'id': 'north', 'name': 'North'},
        {'id': 'empty', 'name': 'Empty'},
      ],
      teachers: [
        {'branchId': 'north', 'userId': 't'},
        {'branchName': 'North', 'mcId': 'MC000001'},
        {'branchId': 'north', 'userId': 't', 'mcId': 'MC000001'},
        {'branchId': 'north', 'userId': 'left', 'status': 'left'},
      ],
      students: [
        {'branchId': 'north', 'userId': 's', 'mcId': 'MC000002'},
        {'branchId': 'north', 'userId': 's'},
        {'branchId': 'north', 'name': 'Manual student'},
        {'branchId': 'north', 'name': 'Manual student'},
        {'branchId': 'north', 'userId': 'pending', 'status': 'pending'},
      ],
      staff: [
        {'branchId': 'north', 'role': 'supervisor'},
        {'branchId': 'north', 'role': 'helper'},
        {'branchId': 'north', 'role': 'helper'},
      ],
    );
    expect(rows.length, 2);
    expect(rows.first.teachers, 1);
    expect(rows.first.students, 3);
    expect(rows.first.supervisors, 1);
    expect(rows.first.helpers, 2);
    expect(rows.last.branchName, 'Empty');
    expect(rows.last.teachers, 0);
    expect(rows.last.students, 0);
    expect(rows.last.supervisors, 0);
    expect(rows.last.helpers, 0);
  });

  test('unknown assignments stay unassigned and denied staff counts stay unavailable', () {
    final rows = academyBranchPeopleCounts(
      branches: [
        {'id': 'north', 'name': 'North'},
      ],
      teachers: [
        {'branchId': 'removed', 'userId': 'teacher'},
      ],
      students: [],
      staff: [],
      staffAvailable: false,
    );
    expect(rows.length, 2);
    expect(rows.last.branchName, 'Unassigned');
    expect(rows.last.teachers, 1);
    expect(rows.first.supervisors, isNull);
    expect(rows.first.helpers, isNull);
  });

  testWidgets(
    'branch counts render all branches including zero counts on narrow screens',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AcademyBranchCountsList(
                rows: [
                  AcademyPeopleCount(
                    branchId: 'a',
                    branchName: 'North',
                    teachers: 1,
                    students: 2,
                    supervisors: 1,
                    helpers: 3,
                  ),
                  AcademyPeopleCount(
                    branchId: 'b',
                    branchName: 'Empty',
                    teachers: 0,
                    students: 0,
                    supervisors: 0,
                    helpers: 0,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.text('North'), findsOneWidget);
      expect(find.text('Empty'), findsOneWidget);
      expect(find.text('Teachers: 0'), findsOneWidget);
      expect(find.text('Supervisors: 1'), findsOneWidget);
      expect(find.text('Helpers: 3'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'branch invitation payload keeps target branch and acceptance semantics',
    () {
      final data = branchInvitationPayload(
        academyId: 'a',
        branchId: 'north',
        academyName: 'Academy',
        branchName: 'North',
        role: 'master',
        invitedBy: 'owner',
      );
      expect(data['branchId'], 'north');
      expect(data['status'], 'invited');
      expect(data['role'], 'master');
      expect(
        () => branchInvitationPayload(
          academyId: 'a',
          branchId: '',
          academyName: 'Academy',
          branchName: '',
          role: 'master',
          invitedBy: 'owner',
        ),
        throwsArgumentError,
      );
      expect(
        () => branchInvitationPayload(
          academyId: 'a',
          branchId: 'north',
          academyName: 'Academy',
          branchName: 'North',
          role: 'helper',
          invitedBy: 'owner',
        ),
        throwsArgumentError,
      );
    },
  );

  testWidgets(
    'branch invitation accepts several MC IDs and rejects empty input before querying',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: BranchInvitationsPage(
            academyId: 'a',
            branchId: 'north',
            branchName: 'North',
          ),
        ),
      );
      expect(find.text('North'), findsOneWidget);
      expect(find.text('MC IDs'), findsOneWidget);
      await tester.tap(find.text('Preview members'));
      await tester.pump();
      expect(find.textContaining('valid MC IDs'), findsOneWidget);
      await tester.enterText(
        find.byType(TextField),
        'MC000001, MC000002\nMC000003',
      );
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        contains('MC000003'),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
