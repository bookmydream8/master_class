import 'package:flutter_test/flutter_test.dart';
import 'package:master_class_mc/roster_import.dart';

void main() {
  test('manual teachers and students preserve branch details without inventing an account', () {
    const line = RosterLine(
      slot: McIdSlot(code: '', status: McIdStatus.notFound),
      name: 'Anita', branchId: 'north', branchName: 'North',
      salary: 12000, hours: {'mon': 2}, gradeLevel: 'Class 5', fee: 500,
    );
    expect(canSaveNamedPerson(line), isTrue);
    expect(canSaveNamedStudent(line), isTrue);
    final teacher = teacherRosterWrite(line);
    final student = studentRosterWrite(line);
    for (final record in [teacher, student]) {
      expect(record['name'], 'Anita');
      expect(record['userId'], '');
      expect(record['mcId'], '');
      expect(record['branchId'], 'north');
    }
    expect(teacher['salaryAmount'], 12000);
    expect(student['gradeLevel'], 'Class 5');
  });
  test('manual entry requires a name and cannot bypass a failed MC ID lookup', () {
    expect(canSaveNamedPerson(const RosterLine(slot: McIdSlot(code: '', status: McIdStatus.notFound))), isFalse);
    for (final code in ['MC100001', 'wrong-id']) {
      expect(canSaveNamedPerson(RosterLine(slot: McIdSlot(code: code, status: McIdStatus.notFound), name: 'Anita')), isFalse);
    }
  });
  const directory = {
    'MC100001': MemberHit(name: 'Asha', uid: 'u1'),
    'MC100002': MemberHit(name: 'Ravi', uid: 'u2'),
    'MC100003': MemberHit(name: 'Neel', uid: 'u3'),
  };

  test('mc ids split on commas, spaces, and newlines and ignore duplicates', () {
    final slots = classifyMcIdInput(
      'MC100001, MC100002\nMC100001  mc100003',
      directory: directory,
    );
    expect(slots.map((slot) => slot.code), [
      'MC100001',
      'MC100002',
      'MC100001',
      'MC100003',
    ]);
    expect(slots[0].status, McIdStatus.found);
    expect(slots[0].name, 'Asha');
    expect(slots[2].status, McIdStatus.duplicate);
    expect(slots[3].status, McIdStatus.found);
    expect(uniqueValidMcIds('MC100001, MC100001 mc100002'), [
      'MC100001',
      'MC100002',
    ]);
  });

  test('unknown and invalid ids are not found', () {
    final slots = classifyMcIdInput('MC100009, nope', directory: directory);
    expect(slots[0].status, McIdStatus.notFound);
    expect(slots[1].code, 'NOPE');
    expect(slots[1].status, McIdStatus.notFound);
    expect(splitMcIdText('  , \n '), isEmpty);
  });

  test('an id already in the academy is marked and not saved', () {
    final slots = classifyMcIdInput(
      'MC100001 MC100002',
      directory: directory,
      academyMcIds: {'MC100001'},
      academyUids: {'u2'},
    );
    expect(slots[0].status, McIdStatus.alreadyInAcademy);
    expect(slots[1].status, McIdStatus.alreadyInAcademy);
    final lines = linesFromSlots(slots);
    expect(canSaveRosterLine(lines[0], teachers: true), isFalse);
    expect(rosterSaveSummary(added: 0, skipped: 2), 'Skipped 2.');
  });

  test('a teacher who left can be added again', () {
    final keys = rosterKeysFromDocs(
      [
        {'id': 'u1', 'mcId': 'MC100001', 'userId': 'u1', 'status': 'left'},
        {'id': 'u9', 'mcId': 'MC100009', 'userId': 'u9', 'status': 'active'},
      ],
      teachers: true,
    );
    expect(keys.mcIds, {'MC100009'});
    expect(keys.uids.contains('u1'), isFalse);
  });

  test('apply to all sets branch, salary, and grade on found rows only', () {
    final lines = linesFromSlots(
      classifyMcIdInput('MC100001, nope, MC100001', directory: directory),
    );
    final applied = applyRosterFields(
      lines,
      branchId: 'branch-1',
      branchName: 'Indiranagar',
      salary: 15000,
      gradeLevel: 'Grade 5',
    );
    expect(applied[0].branchName, 'Indiranagar');
    expect(applied[0].salary, 15000);
    expect(applied[0].gradeLevel, 'Grade 5');
    expect(applied[1].branchId, isEmpty);
    expect(applied[2].slot.status, McIdStatus.duplicate);
    expect(applied[2].salary, 0);
    expect(
      rosterSaveSummary(added: 1, skipped: 2),
      'Added 1 person. Skipped 2.',
    );
  });

  test('saved teachers are active and saved students are approved', () {
    final line = RosterLine(
      slot: const McIdSlot(
        code: 'MC100001',
        status: McIdStatus.found,
        name: 'Asha',
        uid: 'u1',
      ),
      name: 'Asha',
      branchId: 'branch-1',
      branchName: 'Indiranagar',
      salary: 12000,
      hours: const {'mon': 2},
      gradeLevel: 'Class 8',
      fee: 2000,
      amountPaid: 500,
    );
    final teacher = teacherRosterWrite(line);
    expect(teacher['status'], 'active');
    expect(teacher['userId'], 'u1');
    expect(teacher['salaryAmount'], 12000);
    expect(teacher['hours'], {'mon': 2});
    final student = studentRosterWrite(line);
    expect(student['status'], 'approved');
    expect(student['gradeLevel'], 'Class 8');
    expect(student['unitAmount'], 2000);
    expect(student['amountPaid'], 500);
    expect(student['branchId'], 'branch-1');
  });
}
