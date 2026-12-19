import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/academy_overview.dart';

void main() {
  test('branch finance separates history and does not offset pending with another learner credit', () {
    final rows = academyFinanceByBranch(
      [
        {'branchId': 'north', 'billed': 1000, 'paid': 400},
        {'branchId': 'north', 'billed': 100, 'paid': 200},
        {'branchId': 'south', 'billed': 2000, 'paid': 1000},
      ],
      [
        {'branchId': 'north', 'total': 10000, 'paid': 7000},
        {'total': 5000, 'paid': 5000},
        {'branchId': 'removed', 'total': 3000, 'paid': 1000},
      ],
    );
    expect(rows['north']!.feesBilled, 1100);
    expect(rows['north']!.feesPaid, 600);
    expect(rows['north']!.feesPending, 600);
    expect(rows['south']!.feesPending, 1000);
    expect(rows['north']!.salariesPending, 3000);
    expect(rows['']!.salariesPaid, 5000);
    expect(rows['removed']!.salariesPending, 2000);
    final total = academyFinanceTotal(rows.values);
    expect(total.feesBilled, 3100);
    expect(total.feesPaid, 1600);
    expect(total.salariesBilled, 18000);
    expect(total.salariesPaid, 13000);
  });

  testWidgets(
    'academy updates inline and branches stay visible on a narrow screen',
    (tester) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      String? saved;
      String? opened;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                AcademyOverviewCard(
                  name: 'Arts Academy',
                  branches: const [
                    AcademyBranchSummary(
                      id: 'north',
                      name: 'North branch',
                      city: 'Bengaluru',
                    ),
                  ],
                  finance: academyFinanceByBranch([
                    {'branchId': 'north', 'billed': 1000, 'paid': 400},
                  ], []),
                  month: DateTime(2026, 12),
                  onUpdate: (value) async => saved = value,
                  onOpenBranch: (branch) => opened = branch.id,
                  onCreateBranch: () {},
                  onOpenAcademy: () {},
                  onChooseMonth: () {},
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.byType(ExpansionTile), findsNothing);
      expect(find.text('North branch'), findsOneWidget);
      await tester.tap(find.text('Update academy'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), '');
      await tester.tap(find.text('Save academy'));
      await tester.pump();
      expect(saved, isNull);
      expect(
        find.text('Enter an academy name (1–120 characters).'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField), 'Updated Academy');
      await tester.tap(find.text('Save academy'));
      await tester.pumpAndSettle();
      expect(saved, 'Updated Academy');
      expect(find.text('Updated Academy'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      await tester.ensureVisible(find.text('North branch'));
      await tester.tap(find.text('North branch'));
      expect(opened, 'north');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'failed academy updates keep the entered name and show an error',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AcademyOverviewCard(
                name: 'Academy',
                branches: const [],
                finance: const {},
                month: DateTime(2026, 12),
                onUpdate: (_) async => throw StateError('offline'),
                onOpenBranch: (_) {},
                onCreateBranch: () {},
                onOpenAcademy: () {},
                onChooseMonth: () {},
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Update academy'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'New name');
      await tester.tap(find.text('Save academy'));
      await tester.pumpAndSettle();
      expect(find.text('New name'), findsOneWidget);
      expect(
        find.text(
          'Could not update academy. Check your connection and owner access.',
        ),
        findsOneWidget,
      );
      expect(find.text('Save academy'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
