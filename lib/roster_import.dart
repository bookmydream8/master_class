import 'add_teacher.dart';

/// How many MC IDs one Magic create lookup will accept.
const rosterLookupLimit = 40;

enum McIdStatus { found, notFound, duplicate, alreadyInAcademy }

class MemberHit {
  const MemberHit({required this.name, required this.uid});

  final String name;
  final String uid;
}

class McIdSlot {
  const McIdSlot({
    required this.code,
    required this.status,
    this.name = '',
    this.uid = '',
  });

  final String code;
  final McIdStatus status;
  final String name;
  final String uid;
}

class RosterLine {
  const RosterLine({
    required this.slot,
    this.name = '',
    this.branchId = '',
    this.branchName = '',
    this.salary = 0,
    this.hours = const {},
    this.batchId = '',
    this.batchTeacherUid = '',
    this.gradeLevel = '',
    this.fee = 0,
    this.feePeriod = 'month',
    this.amountPaid = 0,
  });

  final McIdSlot slot;
  final String name;
  final String branchId;
  final String branchName;
  final int salary;
  final Map<String, int> hours;
  final String batchId;
  final String batchTeacherUid;
  final String gradeLevel;
  final int fee;
  final String feePeriod;
  final int amountPaid;

  RosterLine copyWith({
    String? name,
    String? branchId,
    String? branchName,
    int? salary,
    Map<String, int>? hours,
    String? batchId,
    String? batchTeacherUid,
    String? gradeLevel,
    int? fee,
    String? feePeriod,
    int? amountPaid,
  }) => RosterLine(
    slot: slot,
    name: name ?? this.name,
    branchId: branchId ?? this.branchId,
    branchName: branchName ?? this.branchName,
    salary: salary ?? this.salary,
    hours: hours ?? this.hours,
    batchId: batchId ?? this.batchId,
    batchTeacherUid: batchTeacherUid ?? this.batchTeacherUid,
    gradeLevel: gradeLevel ?? this.gradeLevel,
    fee: fee ?? this.fee,
    feePeriod: feePeriod ?? this.feePeriod,
    amountPaid: amountPaid ?? this.amountPaid,
  );
}

String mcIdStatusLabel(McIdStatus status) => switch (status) {
  McIdStatus.found => 'Found',
  McIdStatus.notFound => 'Not found',
  McIdStatus.duplicate => 'Duplicate',
  McIdStatus.alreadyInAcademy => 'Already in academy',
};

/// Splits a pasted list on commas, semicolons, and any whitespace.
List<String> splitMcIdText(String input) => input
    .split(RegExp(r'[\s,;]+'))
    .map((part) => part.trim())
    .where((part) => part.isNotEmpty)
    .toList();

/// Classifies every token. Later copies of the same ID are duplicates.
/// [directory] is the member-id lookup. [academyMcIds] and [academyUids] are
/// people already on this academy roster.
List<McIdSlot> classifyMcIdInput(
  String input, {
  Map<String, MemberHit> directory = const {},
  Set<String> academyMcIds = const {},
  Set<String> academyUids = const {},
}) {
  final seen = <String>{};
  final slots = <McIdSlot>[];
  for (final raw in splitMcIdText(input)) {
    final code = raw.toUpperCase();
    if (!seen.add(code)) {
      slots.add(McIdSlot(code: code, status: McIdStatus.duplicate));
      continue;
    }
    if (!mcIdLookup.hasMatch(code)) {
      slots.add(McIdSlot(code: code, status: McIdStatus.notFound));
      continue;
    }
    final person = directory[code];
    if (person == null || person.uid.isEmpty) {
      slots.add(McIdSlot(code: code, status: McIdStatus.notFound));
      continue;
    }
    if (academyMcIds.contains(code) || academyUids.contains(person.uid)) {
      slots.add(
        McIdSlot(
          code: code,
          status: McIdStatus.alreadyInAcademy,
          name: person.name,
          uid: person.uid,
        ),
      );
      continue;
    }
    slots.add(
      McIdSlot(
        code: code,
        status: McIdStatus.found,
        name: person.name,
        uid: person.uid,
      ),
    );
  }
  return slots;
}

List<String> uniqueValidMcIds(String input) {
  final seen = <String>{};
  final codes = <String>[];
  for (final raw in splitMcIdText(input)) {
    final code = raw.toUpperCase();
    if (!mcIdLookup.hasMatch(code) || !seen.add(code)) continue;
    codes.add(code);
  }
  return codes;
}

List<RosterLine> linesFromSlots(
  List<McIdSlot> slots, {
  String branchId = '',
  String branchName = '',
  int salary = 0,
  String gradeLevel = '',
}) => [
  for (final slot in slots)
    RosterLine(
      slot: slot,
      name: slot.name,
      branchId: branchId,
      branchName: branchName,
      salary: salary,
      gradeLevel: gradeLevel,
    ),
];

/// Copies branch, salary, or grade onto found rows. Other rows stay as they are.
List<RosterLine> applyRosterFields(
  List<RosterLine> lines, {
  String? branchId,
  String? branchName,
  int? salary,
  String? gradeLevel,
}) => [
  for (final line in lines)
    if (line.slot.status != McIdStatus.found)
      line
    else
      line.copyWith(
        branchId: branchId,
        branchName: branchName,
        salary: salary,
        gradeLevel: gradeLevel,
      ),
];

bool canSaveRosterLine(RosterLine line, {required bool teachers}) {
  if (line.slot.status != McIdStatus.found || line.slot.uid.isEmpty) {
    return false;
  }
  if (teachers && line.name.trim().isEmpty) return false;
  return true;
}

/// Manual roster entries have a name and no account identifier.
bool canSaveNamedPerson(RosterLine line) {
  return !canSaveRosterLine(line, teachers: false) &&
      line.slot.status == McIdStatus.notFound &&
      line.slot.uid.isEmpty &&
      line.name.trim().isNotEmpty &&
      line.slot.code.trim().isEmpty;
}

bool canSaveNamedStudent(RosterLine line) => canSaveNamedPerson(line);

int rosterSkipCount(List<RosterLine> lines, {required bool teachers}) {
  var skipped = 0;
  for (final line in lines) {
    final save = teachers
        ? canSaveRosterLine(line, teachers: true)
        : canSaveRosterLine(line, teachers: false);
    if (!save) skipped += 1;
  }
  return skipped;
}

String rosterSaveSummary({required int added, required int skipped}) {
  if (added == 0 && skipped == 0) return 'Nothing to add.';
  final addedText = added == 1 ? 'Added 1 person.' : 'Added $added people.';
  if (skipped == 0) return addedText;
  final skippedText = skipped == 1 ? 'Skipped 1.' : 'Skipped $skipped.';
  if (added == 0) return skippedText;
  return '$addedText $skippedText';
}

Map<String, dynamic> teacherRosterWrite(RosterLine line) {
  return teacherActivationMap(
    TeacherPick(
      uid: line.slot.uid,
      name: line.name,
      mcId: line.slot.code,
      salary: line.salary,
      branchId: line.branchId,
      branchName: line.branchName,
      hours: line.hours,
    ),
  );
}

Map<String, dynamic> studentRosterWrite(RosterLine line) {
  final name = line.name.trim().isEmpty ? 'Learner' : line.name.trim();
  final grade = line.gradeLevel.trim();
  return {
    'name': name.length > 80 ? name.substring(0, 80) : name,
    'mcId': mcIdLookup.hasMatch(line.slot.code) ? line.slot.code : '',
    'userId': line.slot.uid,
    'batchId': line.batchId,
    'batchTeacherUid': line.batchTeacherUid,
    'branchId': line.branchId,
    'branchName': line.branchName,
    'gradeLevel': grade.length > 40 ? grade.substring(0, 40) : grade,
    'unitAmount': line.fee < 0 ? 0 : line.fee,
    'feePeriod': line.feePeriod == 'course' ? 'course' : 'month',
    'monthsBilled': 1,
    'amountPaid': line.amountPaid < 0 ? 0 : line.amountPaid,
    'status': 'approved',
  };
}

/// People still on the roster. A teacher who left can be added again.
({Set<String> mcIds, Set<String> uids}) rosterKeysFromDocs(
  Iterable<Map<String, dynamic>> docs, {
  required bool teachers,
}) {
  final mcIds = <String>{};
  final uids = <String>{};
  for (final data in docs) {
    if (teachers && !teacherRecordBlocksAdd(data, exists: true)) continue;
    final mcId = (data['mcId'] ?? '').toString().trim().toUpperCase();
    if (mcId.isNotEmpty) mcIds.add(mcId);
    final uid = (data['userId'] ?? '').toString();
    if (uid.isNotEmpty) uids.add(uid);
    if (teachers) {
      final id = (data['id'] ?? '').toString();
      if (id.isNotEmpty) uids.add(id);
    }
  }
  return (mcIds: mcIds, uids: uids);
}
