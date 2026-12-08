import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/academy_staff.dart';

void main() {
  test('teacher codes increment and stay unique', () {
    expect(nextTeacherCode(['MC-0001', 'MC-0004', 'note']), 'MC-0005');
    final rows = prefillTeacherRows(const [], [
      const TeacherRow(id: 't1', mcId: '', name: 'Meera', salaryAmount: 15000),
      const TeacherRow(
        id: 't2',
        mcId: 'MC-0003',
        name: 'Arun',
        salaryAmount: 12000,
      ),
    ]);
    expect(rows.map((row) => row.mcId).toList(), ['MC-0001', 'MC-0003']);
  });

  test('a second check-in inside two minutes is blocked', () {
    final first = DateTime.utc(2026, 12, 8, 9, 0);
    expect(
      checkInTooSoon(first, first.add(const Duration(seconds: 30))),
      isTrue,
    );
    expect(
      checkInTooSoon(first, first.add(const Duration(minutes: 2))),
      isFalse,
    );
    expect(
      checkInDocId('teacher', first, 'in'),
      isNot(checkInDocId('teacher', first, 'out')),
    );
  });

  test('monthly check-ins count only arrivals in that month', () {
    final items = [
      TeacherCheckIn(
        id: 'a',
        rowId: 'row',
        teacherUid: 't',
        name: 'Meera',
        kind: 'in',
        at: DateTime.utc(2026, 12, 2, 9),
        month: '2026-12',
      ),
      TeacherCheckIn(
        id: 'b',
        rowId: 'row',
        teacherUid: 't',
        name: 'Meera',
        kind: 'out',
        at: DateTime.utc(2026, 12, 2, 17),
        month: '2026-12',
      ),
      TeacherCheckIn(
        id: 'c',
        rowId: 'other',
        teacherUid: 't',
        name: 'Arun',
        kind: 'in',
        at: DateTime.utc(2026, 12, 3, 9),
        month: '2026-12',
      ),
    ];
    expect(monthlyCheckIns(items, 'row', '2026-12'), 1);
    expect(googleMapsUri(12.9, 77.6).toString(), contains('12.9,77.6'));
  });
}
