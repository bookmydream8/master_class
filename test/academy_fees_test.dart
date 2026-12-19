import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/academy_fees.dart';
import 'package:master_class_mc/academy_people_table.dart';

// UI-only test double: no Firestore SDK operations are invoked.
// ignore: subtype_of_sealed_class
class _LearnerReference extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  @override
  String get path => 'academies/a/students/s';
  @override
  String get id => 's';
}

void main() {
  test('fee saves reject a replaced enrollment', () {
    expect(
      () => checkFeeEnrollment({'feeAccountId': 'new'}, 'old'),
      throwsStateError,
    );
    checkFeeEnrollment({'feeAccountId': 'same'}, 'same');
    checkFeeEnrollment({}, '');
  });

  testWidgets(
    'monthly fee dialog shows saved totals, validates and disposes safely',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => MonthlyLearnerFeeDialog(
                    academyId: 'a',
                    branchId: 'b',
                    branchName: 'North',
                    month: '2026-12',
                    learners: [
                      (
                        reference: _LearnerReference(),
                        data: {
                          'name': 'Meera',
                          'unitAmount': 1000,
                          'feeAccountId': 'new',
                        },
                      ),
                    ],
                    records: const [
                      {
                        'learnerPath': 'academies/a/students/s',
                        'enrollmentId': 'old',
                        'billed': 2000,
                        'paid': 2000,
                      },
                      {
                        'learnerPath': 'academies/a/students/s',
                        'enrollmentId': 'new',
                        'billed': 1100,
                        'paid': 400,
                      },
                    ],
                  ),
                ),
                child: const Text('Open fees'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open fees'));
      await tester.pumpAndSettle();
      expect(find.text('1100'), findsOneWidget);
      expect(find.text('400'), findsOneWidget);
      expect(find.text('2000'), findsNothing);
      await tester.enterText(find.byType(TextField).first, '-1');
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(
        find.text('Enter valid, non-negative whole amounts.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
  test(
    'monthly fee saves preserve legacy balances and replace only one month',
    () {
      final student = <String, dynamic>{
        'unitAmount': 1000,
        'monthsBilled': 2,
        'feePeriod': 'month',
        'amountPaid': 500,
      };
      final first = monthlyFeeBalanceUpdate(
        student,
        null,
        billed: 1200,
        paid: 400,
      );
      expect(first, {'feeBilledTotal': 3200, 'amountPaid': 900});
      final same = monthlyFeeBalanceUpdate(
        {...student, ...first},
        {'billed': 1200, 'paid': 400},
        billed: 1200,
        paid: 400,
      );
      expect(same, first);
      final corrected = monthlyFeeBalanceUpdate(
        {...student, ...first},
        {'billed': 1200, 'paid': 400},
        billed: 1100,
        paid: 800,
      );
      expect(corrected, {'feeBilledTotal': 3100, 'amountPaid': 1300});
      final next = monthlyFeeBalanceUpdate(
        {...student, ...corrected},
        null,
        billed: 1000,
        paid: 0,
      );
      expect(next, {'feeBilledTotal': 4100, 'amountPaid': 1300});
      expect(
        () => monthlyFeeBalanceUpdate(student, null, billed: -1, paid: 0),
        throwsArgumentError,
      );
    },
  );

  test('new monthly enrollments already billed once are not billed twice', () {
    final balances = monthlyFeeBalanceUpdate(
      {'feeBilledTotal': 1000, 'amountPaid': 200},
      {'billed': 1000, 'paid': 200},
      billed: 1000,
      paid: 600,
    );
    expect(balances, {'feeBilledTotal': 1000, 'amountPaid': 600});
    expect(
      studentBilledTotal({
        'unitAmount': 1000,
        'monthsBilled': 6,
        'feePeriod': 'course',
      }),
      1000,
    );
  });

  test('ledger identifiers distinguish months and learner sources', () {
    const path = 'academies/a/students/s';
    expect(learnerFeeMonth(DateTime(2027, 1, 1)), '2027-01');
    expect(learnerFeeId(path, '2027-01'), isNot(learnerFeeId(path, '2026-12')));
    expect(
      learnerFeeId(path, '2027-01'),
      isNot(
        learnerFeeId('academies/a/branches/b/classes/c/learners/s', '2027-01'),
      ),
    );
    expect(learnerFeeId(path, '2027-01'), isNot(contains('/')));
    expect(
      learnerFeeId(path, '2027-01', enrollmentId: 'first'),
      isNot(learnerFeeId(path, '2027-01', enrollmentId: 'rejoined')),
    );
  });

  for (final teachers in [true, false]) {
    testWidgets(
      '${teachers ? 'Teacher' : 'Learner'} table is read-only with its own background',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AcademyPeopleTable(
                  teachers: teachers,
                  rows: const [
                    {
                      'mcId': 'MC-0001',
                      'name': 'Meera',
                      'salaryAmount': 10000,
                      'unitAmount': 1000,
                      'amountPaid': 200,
                    },
                  ],
                ),
              ),
            ),
          ),
        );
        expect(find.text('Meera'), findsOneWidget);
        expect(find.byType(TextButton), findsNothing);
        expect(find.byType(IconButton), findsNothing);
        final table = tester.widget<DataTable>(find.byType(DataTable));
        expect(table.rows.single.onSelectChanged, isNull);
        expect(
          table.rows.single.cells.every((cell) => cell.onTap == null),
          isTrue,
        );
        expect(
          table.dataRowColor!.resolve({}),
          teachers ? const Color(0xFFE6F1FC) : const Color(0xFFFFF1D9),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
