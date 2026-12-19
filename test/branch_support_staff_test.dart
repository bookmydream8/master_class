import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/branch_support_staff.dart';
import 'package:master_class_mc/app_theme.dart';

void main() {
  test('supervisors and helpers need a name and branch without an MC ID or account', () {
    for (final role in branchSupportRoles.keys) {
      final values = branchSupportStaffWrite(
        role: role,
        name: '  Meera  ',
        branchId: 'north',
        branchName: 'North',
        phone: '12345',
        salary: 1000,
        hours: {'mon': 4},
      );
      expect(values['name'], 'Meera');
      expect(values['role'], role);
      expect(values['branchId'], 'north');
      expect(values['salaryAmount'], 1000);
      expect(values['hours'], {'mon': 4});
      expect(values.containsKey('mcId'), isFalse);
      expect(values.containsKey('userId'), isFalse);
    }
    expect(
      () => branchSupportStaffWrite(
        role: 'teacher',
        name: 'Name',
        branchId: 'north',
        branchName: 'North',
      ),
      throwsArgumentError,
    );
    expect(
      () => branchSupportStaffWrite(
        role: 'helper',
        name: ' ',
        branchId: 'north',
        branchName: 'North',
      ),
      throwsArgumentError,
    );
    expect(
      () => branchSupportStaffWrite(
        role: 'helper',
        name: 'Name',
        branchId: '',
        branchName: '',
      ),
      throwsArgumentError,
    );
    expect(
      () => branchSupportStaffWrite(
        role: 'helper',
        name: 'Name',
        branchId: 'north',
        branchName: 'North',
        salary: -1,
      ),
      throwsArgumentError,
    );
  });

  testWidgets('name-only helper entry validates and saves on a narrow screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Map<String, dynamic>? saved;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                saved = await showDialog<Map<String, dynamic>>(
                  context: context,
                  builder: (_) => const BranchSupportStaffDialog(
                    role: 'helper',
                    branchId: 'north',
                    branchName: 'North',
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
    expect(find.text('Add helper'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'MC ID'), findsNothing);
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(
      find.text('Enter a name and valid phone/salary details.'),
      findsOneWidget,
    );
    await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Anita');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(saved?['name'], 'Anita');
    expect(saved?['role'], 'helper');
    expect(saved?['phone'], '');
    expect(saved?['salaryAmount'], 0);
    expect(tester.takeException(), isNull);
  });
}
