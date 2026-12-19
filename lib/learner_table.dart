import 'app_icons.dart';
import 'app_surfaces.dart';

import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'app_theme.dart';
import 'class_groups.dart';
import 'class_roster.dart';
import 'firestore_database.dart';

const learnerColumnLimit = 12;
const _paidWell = Color(0xFFD3F0E4);
const _paidInk = Color(0xFF1F6B45);
const _dueWell = Color(0xFFFCE0D4);
const _dueInk = Color(0xFF8A4B2F);

bool firebaseReady() {
  try {
    return Firebase.apps.isNotEmpty;
  } catch (_) {
    return false;
  }
}

class LearnerColumn {
  const LearnerColumn({
    required this.id,
    required this.name,
    required this.type,
    this.options = const [],
  });

  final String id;
  final String name;

  /// text, number, date, bool, or dropdown.
  final String type;
  final List<String> options;

  LearnerColumn copyWith({String? name, String? type, List<String>? options}) =>
      LearnerColumn(
        id: id,
        name: name ?? this.name,
        type: type ?? this.type,
        options: options ?? this.options,
      );

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'type': type,
    'options': options,
  };

  static LearnerColumn? fromMap(Map<String, dynamic> data) {
    final id = (data['id'] ?? '').toString();
    final name = (data['name'] ?? '').toString().trim();
    final type = (data['type'] ?? '').toString();
    if (id.isEmpty || name.isEmpty || !learnerColumnTypes.contains(type)) {
      return null;
    }
    final options = [
      for (final item in (data['options'] as List? ?? []))
        if (item.toString().trim().isNotEmpty) item.toString().trim(),
    ];
    return LearnerColumn(id: id, name: name, type: type, options: options);
  }
}

const learnerColumnTypes = ['text', 'number', 'date', 'bool', 'dropdown'];

String learnerColumnTypeLabel(String type) {
  switch (type) {
    case 'number':
      return 'Number';
    case 'date':
      return 'Date';
    case 'bool':
      return 'Yes/No';
    case 'dropdown':
      return 'Dropdown';
    default:
      return 'Text';
  }
}

class LearnerSeed {
  const LearnerSeed({
    required this.sourceKey,
    required this.name,
    this.phone = '',
    this.email = '',
    this.feeAmount = 0,
    this.feePeriod = 'month',
    this.classId = '',
    this.className = '',
    this.groupName = '',
    this.branchName = '',
    this.joinedAt = '',
    this.amountPaid = 0,
    this.feeStatus = 'due',
  });

  final String sourceKey;
  final String name;
  final String phone;
  final String email;
  final int feeAmount;
  final String feePeriod;
  final String classId;
  final String className;
  final String groupName;
  final String branchName;
  final String joinedAt;
  final int amountPaid;
  final String feeStatus;

  LearnerSeed copyWith({String? groupName, String? branchName}) => LearnerSeed(
    sourceKey: sourceKey,
    name: name,
    phone: phone,
    email: email,
    feeAmount: feeAmount,
    feePeriod: feePeriod,
    classId: classId,
    className: className,
    groupName: groupName ?? this.groupName,
    branchName: branchName ?? this.branchName,
    joinedAt: joinedAt,
    amountPaid: amountPaid,
    feeStatus: feeStatus,
  );
}

class LearnerRow {
  const LearnerRow({
    required this.mcId,
    required this.name,
    this.phone = '',
    this.email = '',
    this.feeAmount = 0,
    this.feePeriod = 'month',
    this.className = '',
    this.groupName = '',
    this.branchName = '',
    this.joinedAt = '',
    this.feeStatus = 'due',
    this.amountPaid = 0,
    this.custom = const {},
    this.sourceKey = '',
  });

  final String mcId;
  final String name;
  final String phone;
  final String email;
  final int feeAmount;
  final String feePeriod;
  final String className;
  final String groupName;
  final String branchName;
  final String joinedAt;
  final String feeStatus;
  final int amountPaid;
  final Map<String, String> custom;
  final String sourceKey;

  LearnerRow copyWith({
    String? name,
    String? phone,
    String? email,
    int? feeAmount,
    String? feePeriod,
    String? className,
    String? groupName,
    String? branchName,
    String? joinedAt,
    String? feeStatus,
    int? amountPaid,
    Map<String, String>? custom,
  }) => LearnerRow(
    mcId: mcId,
    name: name ?? this.name,
    phone: phone ?? this.phone,
    email: email ?? this.email,
    feeAmount: feeAmount ?? this.feeAmount,
    feePeriod: feePeriod ?? this.feePeriod,
    className: className ?? this.className,
    groupName: groupName ?? this.groupName,
    branchName: branchName ?? this.branchName,
    joinedAt: joinedAt ?? this.joinedAt,
    feeStatus: feeStatus ?? this.feeStatus,
    amountPaid: amountPaid ?? this.amountPaid,
    custom: custom ?? this.custom,
    sourceKey: sourceKey,
  );

  Map<String, dynamic> toMap() => {
    'mcId': mcId,
    'name': name,
    'phone': phone,
    'email': email,
    'feeAmount': feeAmount,
    'feePeriod': normalizeFeePeriod(feePeriod),
    'className': className,
    'groupName': groupName,
    'branchName': branchName,
    'joinedAt': joinedAt,
    'feeStatus': feeStatus == 'paid' ? 'paid' : 'due',
    'amountPaid': amountPaid < 0 ? 0 : amountPaid,
    'sourceKey': sourceKey,
    'custom': [
      for (final entry in custom.entries)
        {'id': entry.key, 'value': entry.value},
    ],
  };

  static LearnerRow fromMap(Map<String, dynamic> data) {
    final custom = <String, String>{};
    final raw = data['custom'];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          final id = (item['id'] ?? '').toString();
          if (id.isNotEmpty) custom[id] = (item['value'] ?? '').toString();
        }
      }
    }
    return LearnerRow(
      mcId: (data['mcId'] ?? '').toString(),
      name: (data['name'] ?? '').toString(),
      phone: (data['phone'] ?? '').toString(),
      email: (data['email'] ?? '').toString(),
      feeAmount: (data['feeAmount'] as num?)?.toInt() ?? 0,
      feePeriod: normalizeFeePeriod((data['feePeriod'] ?? 'month').toString()),
      className: (data['className'] ?? '').toString(),
      groupName: (data['groupName'] ?? '').toString(),
      branchName: (data['branchName'] ?? '').toString(),
      joinedAt: (data['joinedAt'] ?? '').toString(),
      feeStatus: (data['feeStatus'] ?? 'due').toString() == 'paid'
          ? 'paid'
          : 'due',
      amountPaid: (data['amountPaid'] as num?)?.toInt() ?? 0,
      custom: custom,
      sourceKey: (data['sourceKey'] ?? '').toString(),
    );
  }

  static LearnerRow fromSeed(LearnerSeed seed, String mcId) => LearnerRow(
    mcId: mcId,
    name: seed.name.trim(),
    phone: seed.phone.trim(),
    email: seed.email.trim(),
    feeAmount: seed.feeAmount < 0 ? 0 : seed.feeAmount,
    feePeriod: normalizeFeePeriod(seed.feePeriod),
    className: seed.className.trim(),
    groupName: seed.groupName.trim(),
    branchName: seed.branchName.trim(),
    joinedAt: seed.joinedAt.trim(),
    feeStatus: seed.feeStatus == 'paid' ? 'paid' : 'due',
    amountPaid: seed.amountPaid < 0 ? 0 : seed.amountPaid,
    sourceKey: seed.sourceKey,
  );
}

class LearnerBoard {
  const LearnerBoard({required this.columns, required this.rows});

  final List<LearnerColumn> columns;
  final List<LearnerRow> rows;

  static const empty = LearnerBoard(columns: [], rows: []);

  LearnerBoard copyWith({
    List<LearnerColumn>? columns,
    List<LearnerRow>? rows,
  }) => LearnerBoard(columns: columns ?? this.columns, rows: rows ?? this.rows);
}

class FeeTotals {
  const FeeTotals({
    required this.total,
    required this.collected,
    required this.due,
  });

  final int total;
  final int collected;
  final int due;
}

class LearnerQuery {
  const LearnerQuery({
    this.search = '',
    this.classOrGroup = '',
    this.branch = '',
    this.feeStatus = '',
  });

  final String search;
  final String classOrGroup;
  final String branch;
  final String feeStatus;
}

String normalizeFeePeriod(String period) {
  if (period == 'course' || period == 'session') return period;
  return 'month';
}

String feeFrequencyLabel(String period) {
  switch (normalizeFeePeriod(period)) {
    case 'course':
      return 'Per course';
    case 'session':
      return 'Per session';
    default:
      return 'Monthly';
  }
}

String nextLearnerCode(Iterable<String> existing) {
  var max = 0;
  final pattern = RegExp(r'^LR-(\d{4})$');
  for (final code in existing) {
    final match = pattern.firstMatch(code);
    if (match == null) continue;
    final value = int.parse(match.group(1)!);
    if (value > max) max = value;
  }
  final next = max >= 9999 ? 9999 : max + 1;
  return 'LR-${next.toString().padLeft(4, '0')}';
}

/// This month's collected amount from a fee record.
///
/// A settled fee counts the current unit as collected. A partial that is still
/// inside the latest unit counts the remainder. An older unpaid unit counts 0.
int monthCollected({required int unit, required int due, required int paid}) {
  if (unit <= 0) return 0;
  final owed = due < 0 ? 0 : due;
  final given = paid < 0 ? 0 : paid;
  if (owed > 0 && given >= owed) return unit;
  final pending = (owed - given).clamp(0, owed);
  if (pending >= unit) return 0;
  return (unit - pending).clamp(0, unit);
}

String feeStatusFor({required int feeAmount, required int amountPaid}) {
  if (feeAmount <= 0 || amountPaid >= feeAmount) return 'paid';
  return 'due';
}

LearnerRow normalizeLearnerRow(LearnerRow row) {
  final fee = row.feeAmount < 0 ? 0 : row.feeAmount;
  final paid = row.amountPaid.clamp(0, fee == 0 ? row.amountPaid : fee);
  final storedPaid = fee == 0 ? 0 : paid;
  return row.copyWith(
    name: row.name.trim(),
    phone: row.phone.trim(),
    email: row.email.trim(),
    feeAmount: fee,
    feePeriod: normalizeFeePeriod(row.feePeriod),
    amountPaid: storedPaid,
    feeStatus: feeStatusFor(feeAmount: fee, amountPaid: storedPaid),
  );
}

List<LearnerSeed> seedsFromEnrolments({
  required String classId,
  required String className,
  required List<ClassEnrollment> enrollments,
  required List<FeeLine> fees,
  String branchName = '',
  String groupName = '',
  int fallbackAmount = 0,
  String fallbackPeriod = 'month',
}) {
  final seeds = <LearnerSeed>[];
  for (final enrollment in enrollments) {
    if (enrollment.attendees.isEmpty) {
      final fee = _feeFor(fees, enrollment.mcId, '');
      final seed = _seedFromPerson(
        sourceKey: '$classId:${enrollment.mcId}',
        name: enrollment.userName,
        phone: '',
        classId: classId,
        className: className,
        branchName: branchName,
        groupName: groupName,
        fee: fee,
        fallbackAmount: fallbackAmount,
        fallbackPeriod: fallbackPeriod,
      );
      if (seed != null) seeds.add(seed);
      continue;
    }
    for (final attendee in enrollment.attendees) {
      final fee = _feeFor(fees, enrollment.mcId, attendee.id);
      final seed = _seedFromPerson(
        sourceKey: '$classId:${enrollment.mcId}:${attendee.id}',
        name: attendee.name.isNotEmpty ? attendee.name : enrollment.userName,
        phone: attendee.phone,
        classId: classId,
        className: className,
        branchName: branchName,
        groupName: groupName,
        fee: fee,
        fallbackAmount: fallbackAmount,
        fallbackPeriod: fallbackPeriod,
      );
      if (seed != null) seeds.add(seed);
    }
  }
  return seeds;
}

FeeLine? _feeFor(List<FeeLine> fees, String mcId, String attendeeId) {
  for (final fee in fees) {
    if (fee.mcId != mcId) continue;
    if (attendeeId.isEmpty || fee.attendeeId == attendeeId) return fee;
  }
  return null;
}

LearnerSeed? _seedFromPerson({
  required String sourceKey,
  required String name,
  required String phone,
  required String classId,
  required String className,
  required String branchName,
  required String groupName,
  required FeeLine? fee,
  required int fallbackAmount,
  required String fallbackPeriod,
}) {
  final clean = name.trim();
  if (clean.isEmpty) return null;
  final period = normalizeFeePeriod(fee?.feePeriod ?? fallbackPeriod);
  final unit = fee?.unitAmount ?? fallbackAmount;
  final due = fee?.amountDue ?? unit;
  final paid = fee?.amountPaid ?? 0;
  final collected = monthCollected(unit: unit, due: due, paid: paid);
  return LearnerSeed(
    sourceKey: sourceKey,
    name: clean,
    phone: phone.trim(),
    feeAmount: unit < 0 ? 0 : unit,
    feePeriod: period,
    classId: classId,
    className: className,
    groupName: groupName,
    branchName: branchName,
    amountPaid: collected,
    feeStatus: feeStatusFor(
      feeAmount: unit < 0 ? 0 : unit,
      amountPaid: collected,
    ),
  );
}

LearnerSeed? seedFromStudent(String id, Map<String, dynamic> data) {
  final name = (data['name'] ?? '').toString().trim();
  if (name.isEmpty) return null;
  final unit = (data['unitAmount'] as num?)?.toInt() ?? 0;
  final months = (data['monthsBilled'] as num?)?.toInt() ?? 1;
  final period = normalizeFeePeriod((data['feePeriod'] ?? 'month').toString());
  final due = period == 'course' ? unit : unit * (months < 1 ? 1 : months);
  final paid = (data['amountPaid'] as num?)?.toInt() ?? 0;
  final collected = monthCollected(unit: unit, due: due, paid: paid);
  final amount = unit < 0 ? 0 : unit;
  return LearnerSeed(
    sourceKey: 'student:$id',
    name: name,
    phone: (data['phone'] ?? '').toString(),
    email: (data['email'] ?? '').toString(),
    feeAmount: amount,
    feePeriod: period,
    classId: (data['batchId'] ?? '').toString(),
    className: (data['className'] ?? data['batchName'] ?? '').toString(),
    branchName: (data['branchName'] ?? '').toString(),
    joinedAt: (data['joinedAt'] ?? '').toString(),
    amountPaid: collected,
    feeStatus: feeStatusFor(feeAmount: amount, amountPaid: collected),
  );
}

List<LearnerSeed> assignGroups(
  List<LearnerSeed> seeds,
  Map<String, String> groupByClassId,
) => [
  for (final seed in seeds)
    if (seed.groupName.isNotEmpty || seed.classId.isEmpty)
      seed
    else
      seed.copyWith(groupName: groupByClassId[seed.classId] ?? ''),
];

List<LearnerRow> prefillLearnerRows(
  List<LearnerRow> saved,
  List<LearnerSeed> seeds,
) {
  final keys = {
    for (final row in saved)
      if (row.sourceKey.isNotEmpty) row.sourceKey,
  };
  final codes = [for (final row in saved) row.mcId];
  final rows = [...saved];
  for (final seed in seeds) {
    if (seed.name.trim().isEmpty) continue;
    if (seed.sourceKey.isNotEmpty && keys.contains(seed.sourceKey)) continue;
    final code = nextLearnerCode(codes);
    codes.add(code);
    if (seed.sourceKey.isNotEmpty) keys.add(seed.sourceKey);
    rows.add(LearnerRow.fromSeed(seed, code));
  }
  return rows;
}

List<LearnerRow> proposeLearnerRows(
  List<LearnerRow> saved,
  List<LearnerSeed> seeds,
) {
  final filled = prefillLearnerRows(saved, seeds);
  if (filled.length == saved.length) return const [];
  return filled.sublist(saved.length);
}

List<LearnerRow> filterLearners(List<LearnerRow> rows, LearnerQuery query) {
  final needle = query.search.trim().toLowerCase();
  return [
    for (final row in rows)
      if (_rowMatches(row, needle, query)) row,
  ];
}

bool _rowMatches(LearnerRow row, String needle, LearnerQuery query) {
  if (query.feeStatus.isNotEmpty && row.feeStatus != query.feeStatus) {
    return false;
  }
  if (query.branch.isNotEmpty && row.branchName != query.branch) return false;
  if (query.classOrGroup.isNotEmpty &&
      row.className != query.classOrGroup &&
      row.groupName != query.classOrGroup) {
    return false;
  }
  if (needle.isEmpty) return true;
  final hay =
      '${row.mcId} ${row.name} ${row.phone} ${row.email} ${row.className} ${row.groupName} ${row.branchName}'
          .toLowerCase();
  return hay.contains(needle);
}

/// Monthly and per-session fees for the rows on screen. Course fees stay out.
FeeTotals monthFeeTotals(Iterable<LearnerRow> rows) {
  var total = 0;
  var collected = 0;
  for (final row in rows) {
    if (row.feePeriod == 'course') continue;
    final fee = row.feeAmount < 0 ? 0 : row.feeAmount;
    total += fee;
    collected += row.amountPaid.clamp(0, fee);
  }
  final due = (total - collected).clamp(0, total);
  return FeeTotals(total: total, collected: collected, due: due);
}

String newLearnerColumnId(List<LearnerColumn> columns) {
  var number = columns.length + 1;
  final taken = {for (final column in columns) column.id};
  while (taken.contains('c$number')) {
    number += 1;
  }
  return 'c$number';
}

List<String> splitColumnOptions(String raw) => [
  for (final part in raw.split(','))
    if (part.trim().isNotEmpty) part.trim(),
].take(8).toList();

LearnerColumn? addLearnerColumn(
  List<LearnerColumn> columns, {
  required String name,
  required String type,
  List<String> options = const [],
}) {
  final clean = name.trim();
  if (clean.isEmpty || clean.length > 40) return null;
  if (!learnerColumnTypes.contains(type)) return null;
  if (columns.length >= learnerColumnLimit) return null;
  final choices = type == 'dropdown'
      ? options
            .map((item) => item.trim())
            .where((item) => item.isNotEmpty)
            .take(8)
            .toList()
      : <String>[];
  if (type == 'dropdown' && choices.isEmpty) return null;
  return LearnerColumn(
    id: newLearnerColumnId(columns),
    name: clean,
    type: type,
    options: choices,
  );
}

List<LearnerColumn> renameLearnerColumn(
  List<LearnerColumn> columns,
  String id,
  String name,
) {
  final clean = name.trim();
  if (clean.isEmpty || clean.length > 40) return columns;
  return [
    for (final column in columns)
      if (column.id == id) column.copyWith(name: clean) else column,
  ];
}

List<LearnerColumn> moveLearnerColumn(
  List<LearnerColumn> columns,
  int index,
  int delta,
) {
  final next = index + delta;
  if (index < 0 ||
      index >= columns.length ||
      next < 0 ||
      next >= columns.length) {
    return columns;
  }
  final copy = [...columns];
  final item = copy.removeAt(index);
  copy.insert(next, item);
  return copy;
}

List<LearnerRow> dropColumnValues(List<LearnerRow> rows, String columnId) => [
  for (final row in rows)
    row.copyWith(
      custom: {
        for (final entry in row.custom.entries)
          if (entry.key != columnId) entry.key: entry.value,
      },
    ),
];

String csvCell(String value) {
  if (value.contains(',') || value.contains('"') || value.contains('\n')) {
    return '"${value.replaceAll('"', '""')}"';
  }
  return value;
}

String learnersCsv(List<LearnerColumn> columns, List<LearnerRow> rows) {
  final headers = [
    'MC ID',
    'Name',
    'Phone',
    'Email',
    'Fee',
    'Frequency',
    'Class',
    'Group',
    'Branch',
    'Joined',
    'Fee status',
    'Paid',
    for (final column in columns) column.name,
  ];
  final lines = <String>[headers.map(csvCell).join(',')];
  for (final row in rows) {
    lines.add(
      [
        row.mcId,
        row.name,
        row.phone,
        row.email,
        '${row.feeAmount}',
        feeFrequencyLabel(row.feePeriod),
        row.className,
        row.groupName,
        row.branchName,
        row.joinedAt,
        row.feeStatus,
        '${row.amountPaid}',
        for (final column in columns) row.custom[column.id] ?? '',
      ].map(csvCell).join(','),
    );
  }
  return lines.join('\n');
}

String rupee(int amount) {
  final negative = amount < 0;
  final text = amount.abs().toString();
  if (text.length <= 3) return '${negative ? '-' : ''}₹$text';
  final tail = text.substring(text.length - 3);
  var head = text.substring(0, text.length - 3);
  final parts = <String>[];
  while (head.length > 2) {
    parts.insert(0, head.substring(head.length - 2));
    head = head.substring(0, head.length - 2);
  }
  if (head.isNotEmpty) parts.insert(0, head);
  return '${negative ? '-' : ''}₹${parts.join(',')},$tail';
}

String joinedLabel(String raw) {
  final date = DateTime.tryParse(raw);
  if (date == null) return raw;
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

LearnerBoard sampleLearnerBoard() => LearnerBoard(
  columns: const [
    LearnerColumn(
      id: 'c1',
      name: 'Instrument',
      type: 'dropdown',
      options: ['Vocals', 'Guitar', 'Keyboard'],
    ),
    LearnerColumn(id: 'c2', name: 'Parent', type: 'text'),
    LearnerColumn(id: 'c3', name: 'Trial done', type: 'bool'),
  ],
  rows: const [
    LearnerRow(
      mcId: 'LR-0001',
      name: 'Ananya Rao',
      phone: '9845012345',
      email: 'ananya@example.com',
      feeAmount: 2500,
      feePeriod: 'month',
      className: 'Hindustani vocals',
      groupName: 'Weekend music',
      branchName: 'Jayanagar',
      joinedAt: '2026-06-12',
      feeStatus: 'paid',
      amountPaid: 2500,
      sourceKey: 'vocals:1',
      custom: {'c1': 'Vocals', 'c2': 'Meera Rao', 'c3': 'yes'},
    ),
    LearnerRow(
      mcId: 'LR-0002',
      name: 'Kabir Shah',
      phone: '9845098765',
      email: 'kabir@example.com',
      feeAmount: 1800,
      feePeriod: 'month',
      className: 'Guitar basics',
      groupName: 'Weekend music',
      branchName: 'Koramangala',
      joinedAt: '2026-08-03',
      feeStatus: 'due',
      amountPaid: 0,
      sourceKey: 'guitar:1',
      custom: {'c1': 'Guitar', 'c2': 'Arun Shah', 'c3': 'yes'},
    ),
    LearnerRow(
      mcId: 'LR-0003',
      name: 'Meher Iyer',
      phone: '9980011223',
      feeAmount: 400,
      feePeriod: 'session',
      className: 'Keyboard lab',
      groupName: 'Weekend music',
      branchName: 'Jayanagar',
      joinedAt: '2026-11-20',
      feeStatus: 'paid',
      amountPaid: 400,
      sourceKey: 'keys:1',
      custom: {'c1': 'Keyboard', 'c2': 'Lata Iyer', 'c3': 'no'},
    ),
    LearnerRow(
      mcId: 'LR-0004',
      name: 'Diya Nair',
      phone: '9900099000',
      email: 'diya@example.com',
      feeAmount: 8000,
      feePeriod: 'course',
      className: 'Bharatanatyam',
      groupName: '',
      branchName: 'Indiranagar',
      joinedAt: '2026-01-15',
      feeStatus: 'due',
      amountPaid: 4000,
      sourceKey: 'dance:1',
      custom: {'c1': 'Vocals', 'c2': 'Nisha Nair', 'c3': 'yes'},
    ),
  ],
);

List<LearnerSeed> sampleLearnerSeeds() => const [
  LearnerSeed(
    sourceKey: 'vocals:ananya',
    name: 'Ananya Rao',
    phone: '9845012345',
    email: 'ananya@example.com',
    feeAmount: 2500,
    feePeriod: 'month',
    classId: 'vocals',
    className: 'Hindustani vocals',
    groupName: 'Weekend music',
    branchName: 'Jayanagar',
    joinedAt: '2026-06-12',
    amountPaid: 2500,
    feeStatus: 'paid',
  ),
  LearnerSeed(
    sourceKey: 'guitar:kabir',
    name: 'Kabir Shah',
    phone: '9845098765',
    email: 'kabir@example.com',
    feeAmount: 1800,
    classId: 'guitar',
    className: 'Guitar basics',
    groupName: 'Weekend music',
    branchName: 'Koramangala',
    joinedAt: '2026-08-03',
    feeStatus: 'due',
  ),
  LearnerSeed(
    sourceKey: 'keys:meher',
    name: 'Meher Iyer',
    phone: '9980011223',
    feeAmount: 400,
    feePeriod: 'session',
    classId: 'keys',
    className: 'Keyboard lab',
    groupName: 'Weekend music',
    branchName: 'Jayanagar',
    joinedAt: '2026-11-20',
    amountPaid: 400,
    feeStatus: 'paid',
  ),
  LearnerSeed(
    sourceKey: 'dance:diya',
    name: 'Diya Nair',
    phone: '9900099000',
    email: 'diya@example.com',
    feeAmount: 8000,
    feePeriod: 'course',
    classId: 'dance',
    className: 'Bharatanatyam',
    branchName: 'Indiranagar',
    joinedAt: '2026-01-15',
    amountPaid: 4000,
    feeStatus: 'due',
  ),
];

Future<void> openLearnersTable(
  BuildContext context, {
  required String tableId,
  String title = 'Learners',
}) {
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => LearnersTableScreen(tableId: tableId, title: title),
    ),
  );
}

Future<LearnerBoard> fetchLearnerBoard(String tableId) async {
  if (!firebaseReady()) return sampleLearnerBoard();
  try {
    final ref = firestore.collection('learnerTables').doc(tableId);
    final snap = await ref.get();
    final columns = <LearnerColumn>[];
    final rawColumns = snap.data()?['columns'];
    if (rawColumns is List) {
      for (final item in rawColumns) {
        if (item is Map) {
          final column = LearnerColumn.fromMap(Map<String, dynamic>.from(item));
          if (column != null) columns.add(column);
        }
      }
    }
    final rowSnap = await ref.collection('rows').get();
    final rows = [
      for (final doc in rowSnap.docs) LearnerRow.fromMap(doc.data()),
    ];
    rows.sort((a, b) => a.mcId.compareTo(b.mcId));
    return LearnerBoard(columns: columns, rows: rows);
  } catch (_) {
    return LearnerBoard.empty;
  }
}

Future<List<LearnerSeed>> fetchLearnerSeeds(String tableId) async {
  if (!firebaseReady()) return sampleLearnerSeeds();
  final user = signedInOrNull();
  if (user == null) return const [];
  try {
    final seeds = <LearnerSeed>[];
    final groupByClass = <String, String>{};
    final groups = await firestore
        .collection('groups')
        .where('ownerId', isEqualTo: user.uid)
        .limit(20)
        .get();
    for (final doc in groups.docs) {
      final name = (doc.data()['name'] ?? 'Group').toString();
      for (final id in (doc.data()['classIds'] as List? ?? [])) {
        groupByClass.putIfAbsent(id.toString(), () => name);
      }
    }
    final branches = tableId == user.uid
        ? <String, String>{}
        : await _branchNames(tableId);
    if (tableId != user.uid) {
      final students = await firestore
          .collection('academies')
          .doc(tableId)
          .collection('students')
          .get();
      for (final doc in students.docs) {
        final seed = seedFromStudent(doc.id, doc.data());
        if (seed != null) {
          final branch = seed.branchName.isNotEmpty
              ? seed.branchName
              : (branches[seed.classId] ?? branches[seed.className] ?? '');
          seeds.add(seed.copyWith(branchName: branch));
        }
      }
    }
    final listings = await firestore
        .collection('listings')
        .where('creatorId', isEqualTo: user.uid)
        .limit(40)
        .get();
    for (final doc in listings.docs) {
      final data = doc.data();
      final kind =
          (data['listing_kind'] ?? data['listing_type'] ?? data['type'] ?? '')
              .toString();
      if (kind == 'class_request' || kind == 'event' || kind == 'competition') {
        continue;
      }
      final title = (data['title'] ?? 'Class').toString();
      final price = data['price'];
      final amount = price is num ? price.round() : int.tryParse('$price') ?? 0;
      final period = (data['fee_period'] ?? data['feePeriod'] ?? 'month')
          .toString();
      final roster = await ClassRosterStore.instance.load(
        listingId: doc.id,
        feeAmount: amount,
        feePeriod: period == 'course' ? 'course' : 'month',
      );
      final branch =
          branches[doc.id] ??
          (data['branchName'] ?? data['venue'] ?? data['city'] ?? '')
              .toString();
      seeds.addAll(
        seedsFromEnrolments(
          classId: doc.id,
          className: title,
          enrollments: roster.enrollments,
          fees: roster.fees,
          branchName: branch,
          fallbackAmount: amount,
          fallbackPeriod: period,
        ),
      );
    }
    return assignGroups(seeds, groupByClass);
  } catch (_) {
    return const [];
  }
}

Future<Map<String, String>> _branchNames(String academyId) async {
  final names = <String, String>{};
  final branches = await firestore
      .collection('academies')
      .doc(academyId)
      .collection('branches')
      .get();
  for (final branch in branches.docs) {
    final branchName = (branch.data()['name'] ?? '').toString();
    final classes = await branch.reference.collection('classes').get();
    for (final item in classes.docs) {
      names[item.id] = branchName;
      final title = (item.data()['name'] ?? '').toString();
      if (title.isNotEmpty) names[title] = branchName;
    }
  }
  return names;
}

Future<void> saveLearnerColumns({
  required String tableId,
  required List<LearnerColumn> columns,
}) async {
  final user = signedInOrNull();
  if (user == null || !firebaseReady()) return;
  await firestore.collection('learnerTables').doc(tableId).set({
    'ownerId': user.uid,
    'academyId': tableId == user.uid ? '' : tableId,
    'columns': [for (final column in columns) column.toMap()],
  });
}

Future<void> saveLearnerRow({
  required String tableId,
  required LearnerRow row,
}) async {
  if (signedInOrNull() == null || !firebaseReady()) return;
  await firestore
      .collection('learnerTables')
      .doc(tableId)
      .collection('rows')
      .doc(row.mcId)
      .set(row.toMap());
}

Future<void> deleteLearnerRow({
  required String tableId,
  required String mcId,
}) async {
  if (signedInOrNull() == null || !firebaseReady()) return;
  await firestore
      .collection('learnerTables')
      .doc(tableId)
      .collection('rows')
      .doc(mcId)
      .delete();
}

Future<void> shareLearnersCsv(
  List<LearnerColumn> columns,
  List<LearnerRow> rows,
) async {
  final file = File('${Directory.systemTemp.path}/learners.csv');
  await file.writeAsString(learnersCsv(columns, rows), flush: true);
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: 'text/csv', name: 'learners.csv')],
      subject: 'Learners',
    ),
  );
}

class LearnerLogoBar extends StatelessWidget implements PreferredSizeWidget {
  const LearnerLogoBar({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    return AppPageBar(
      elevation: 0,
      scrolledUnderElevation: 0.5,
      toolbarHeight: 64,
      titleSpacing: 0,
      automaticallyImplyLeading: false,
      title: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: onBack ?? () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back),
          ),
          Expanded(
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: AppDesign.embossed(color: Colors.white, radius: 16),
                child: Image.asset(
                  'logo_jna.png',
                  height: 40,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}

class LearnersTableScreen extends StatefulWidget {
  const LearnersTableScreen({
    super.key,
    required this.tableId,
    this.title = 'Learners',
    this.preview,
  });

  final String tableId;
  final String title;
  final LearnerBoard? preview;

  @override
  State<LearnersTableScreen> createState() => _LearnersTableScreenState();
}

class _LearnersTableScreenState extends State<LearnersTableScreen> {
  late LearnerBoard board = widget.preview ?? LearnerBoard.empty;
  bool ready = false;
  String search = '';
  String classOrGroup = '';
  String branch = '';
  String feeStatus = '';

  @override
  void initState() {
    super.initState();
    if (widget.preview != null) {
      ready = true;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    final loaded = await fetchLearnerBoard(widget.tableId);
    if (!mounted) return;
    setState(() {
      board = loaded;
      ready = true;
    });
  }

  LearnerQuery get _query => LearnerQuery(
    search: search,
    classOrGroup: classOrGroup,
    branch: branch,
    feeStatus: feeStatus,
  );

  Future<void> _tell(String message) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _persistRow(LearnerRow row) async {
    try {
      await saveLearnerColumns(tableId: widget.tableId, columns: board.columns);
      await saveLearnerRow(tableId: widget.tableId, row: row);
    } catch (_) {
      await _tell('Could not save this learner.');
    }
  }

  Future<void> _openMagic() async {
    final seeds = widget.preview != null
        ? sampleLearnerSeeds()
        : await fetchLearnerSeeds(widget.tableId);
    if (!mounted) return;
    final created = await Navigator.of(context).push<List<LearnerRow>>(
      MaterialPageRoute(
        builder: (_) => LearnersMagicScreen(existing: board.rows, seeds: seeds),
      ),
    );
    if (created == null || created.isEmpty || !mounted) return;
    setState(() {
      board = board.copyWith(rows: [...board.rows, ...created]);
    });
    for (final row in created) {
      await _persistRow(row);
    }
  }

  Future<void> _edit(LearnerRow? row) async {
    final draft =
        row ??
        LearnerRow(
          mcId: nextLearnerCode(board.rows.map((item) => item.mcId)),
          name: '',
          feeStatus: 'due',
        );
    final result = await showModalBottomSheet<_RowResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => LearnerRowForm(
        row: draft,
        columns: board.columns,
        isNew: row == null,
      ),
    );
    if (result == null || !mounted) return;
    if (result.deleted) {
      setState(() {
        board = board.copyWith(
          rows: [
            for (final item in board.rows)
              if (item.mcId != draft.mcId) item,
          ],
        );
      });
      try {
        await deleteLearnerRow(tableId: widget.tableId, mcId: draft.mcId);
      } catch (_) {
        await _tell('Could not delete this learner.');
      }
      return;
    }
    final saved = normalizeLearnerRow(result.row);
    setState(() {
      final exists = board.rows.any((item) => item.mcId == saved.mcId);
      board = board.copyWith(
        rows: exists
            ? [
                for (final item in board.rows)
                  if (item.mcId == saved.mcId) saved else item,
              ]
            : [...board.rows, saved],
      );
    });
    await _persistRow(saved);
  }

  Future<void> _openColumns() async {
    final next = await Navigator.of(context).push<List<LearnerColumn>>(
      MaterialPageRoute(
        builder: (_) => LearnerColumnsScreen(columns: board.columns),
      ),
    );
    if (next == null || !mounted) return;
    final removed = [
      for (final column in board.columns)
        if (!next.any((item) => item.id == column.id)) column.id,
    ];
    final rows = removed.isEmpty
        ? board.rows
        : dropColumnValues(board.rows, removed.first).let((current) {
            var copy = current;
            for (final id in removed.skip(1)) {
              copy = dropColumnValues(copy, id);
            }
            return copy;
          });
    setState(() => board = board.copyWith(columns: next, rows: rows));
    try {
      await saveLearnerColumns(tableId: widget.tableId, columns: next);
      for (final row in rows) {
        if (removed.isNotEmpty) {
          await saveLearnerRow(tableId: widget.tableId, row: row);
        }
      }
    } catch (_) {
      await _tell('Could not save the columns.');
    }
  }

  Future<void> _export() async {
    try {
      await shareLearnersCsv(board.columns, filterLearners(board.rows, _query));
    } catch (_) {
      await _tell('Could not export the table.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final visible = filterLearners(board.rows, _query);
    final totals = monthFeeTotals(visible);
    final classes = {
      for (final row in board.rows) ...[
        if (row.className.isNotEmpty) row.className,
        if (row.groupName.isNotEmpty) row.groupName,
      ],
    }.toList()..sort();
    final branches = {
      for (final row in board.rows)
        if (row.branchName.isNotEmpty) row.branchName,
    }.toList()..sort();
    final classValue = classes.contains(classOrGroup) ? classOrGroup : '';
    final branchValue = branches.contains(branch) ? branch : '';
    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: const LearnerLogoBar(),
      body: !ready
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.title, style: text.headlineSmall),
                      Text(
                        'Only you can see contact details.',
                        style: text.bodySmall?.copyWith(color: colors.muted),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: _openMagic,
                            icon: const Icon(AppIcons.magic, size: 18),
                            label: const Text('Magic create'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _edit(null),
                            icon: const Icon(AppIcons.addPerson, size: 18),
                            label: const Text('Add learner'),
                          ),
                          OutlinedButton(
                            onPressed: _openColumns,
                            child: const Text('Columns'),
                          ),
                          OutlinedButton.icon(
                            onPressed: board.rows.isEmpty ? null : _export,
                            icon: const Icon(AppIcons.share, size: 18),
                            label: const Text('Export'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        key: const Key('learner-search'),
                        decoration: const InputDecoration(
                          labelText: 'Search',
                          prefixIcon: Icon(Icons.search),
                          isDense: true,
                        ),
                        onChanged: (value) => setState(() => search = value),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _FilterBox(
                            width: 168,
                            child: DropdownButtonFormField<String>(
                              initialValue: classValue,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Class or group',
                                isDense: true,
                              ),
                              items: [
                                const DropdownMenuItem(
                                  value: '',
                                  child: Text('All'),
                                ),
                                for (final name in classes)
                                  DropdownMenuItem(
                                    value: name,
                                    child: Text(name),
                                  ),
                              ],
                              onChanged: (value) =>
                                  setState(() => classOrGroup = value ?? ''),
                            ),
                          ),
                          _FilterBox(
                            width: 150,
                            child: DropdownButtonFormField<String>(
                              initialValue: branchValue,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Branch',
                                isDense: true,
                              ),
                              items: [
                                const DropdownMenuItem(
                                  value: '',
                                  child: Text('All'),
                                ),
                                for (final name in branches)
                                  DropdownMenuItem(
                                    value: name,
                                    child: Text(name),
                                  ),
                              ],
                              onChanged: (value) =>
                                  setState(() => branch = value ?? ''),
                            ),
                          ),
                          _FilterBox(
                            width: 120,
                            child: DropdownButtonFormField<String>(
                              initialValue: feeStatus,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Fee',
                                isDense: true,
                              ),
                              items: const [
                                DropdownMenuItem(value: '', child: Text('All')),
                                DropdownMenuItem(
                                  value: 'paid',
                                  child: Text('Paid'),
                                ),
                                DropdownMenuItem(
                                  value: 'due',
                                  child: Text('Due'),
                                ),
                              ],
                              onChanged: (value) =>
                                  setState(() => feeStatus = value ?? ''),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
                Expanded(
                  child: visible.isEmpty
                      ? const AppEmpty(
                          icon: AppIcons.learners,
                          title: 'No learners yet',
                          message: 'Magic create fills this table from your classes and groups.',
                        )
                      : _LearnerGrid(
                          rows: visible,
                          columns: board.columns,
                          onOpen: (row) async {
                            final edited = await Navigator.of(context)
                                .push<LearnerRow>(
                                  MaterialPageRoute(
                                    builder: (_) => LearnerDetailScreen(
                                      row: row,
                                      columns: board.columns,
                                    ),
                                  ),
                                );
                            if (edited != null) await _edit(edited);
                          },
                        ),
                ),
                _TotalsBar(totals: totals),
              ],
            ),
    );
  }
}

extension _Let<T> on T {
  R let<R>(R Function(T value) use) => use(this);
}

class _FilterBox extends StatelessWidget {
  const _FilterBox({required this.width, required this.child});

  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(width: width, child: child);
}

class _LearnerGrid extends StatelessWidget {
  const _LearnerGrid({
    required this.rows,
    required this.columns,
    required this.onOpen,
  });

  final List<LearnerRow> rows;
  final List<LearnerColumn> columns;
  final ValueChanged<LearnerRow> onOpen;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StickyNames(rows: rows, onOpen: onOpen),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _gridRow(
                    context,
                    header: true,
                    cells: [
                      'Contact',
                      'Fees',
                      'Class',
                      'Group',
                      'Branch',
                      'Joined',
                      'Status',
                      for (final column in columns) column.name,
                    ],
                  ),
                  for (var index = 0; index < rows.length; index++)
                    _dataRow(context, rows[index], index),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dataRow(BuildContext context, LearnerRow row, int index) {
    return InkWell(
      onTap: () => onOpen(row),
      child: _gridRow(
        context,
        zebra: index.isOdd,
        cells: [
          _contact(row),
          '${rupee(row.feeAmount)}\n${feeFrequencyLabel(row.feePeriod)}',
          row.className,
          row.groupName,
          row.branchName,
          joinedLabel(row.joinedAt),
          row.feeStatus == 'paid' ? 'Paid' : 'Due',
          for (final column in columns) _customLabel(column, row),
        ],
        widths: _widths(columns.length),
      ),
    );
  }
}

String _contact(LearnerRow row) {
  if (row.email.isEmpty) return row.phone;
  if (row.phone.isEmpty) return row.email;
  return '${row.phone}\n${row.email}';
}

String _customLabel(LearnerColumn column, LearnerRow row) {
  final value = row.custom[column.id] ?? '';
  if (column.type == 'bool') {
    if (value == 'yes') return 'Yes';
    if (value == 'no') return 'No';
  }
  return value;
}

List<double> _widths(int custom) => [
  148,
  108,
  148,
  132,
  120,
  108,
  72,
  for (var i = 0; i < custom; i++) 120.0,
];

class _StickyNames extends StatelessWidget {
  const _StickyNames({required this.rows, required this.onOpen});

  final List<LearnerRow> rows;
  final ValueChanged<LearnerRow> onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.card,
        border: Border(right: BorderSide(color: colors.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _nameCell(context, 'MC ID / Name', header: true),
          for (var index = 0; index < rows.length; index++)
            InkWell(
              onTap: () => onOpen(rows[index]),
              child: _nameCell(
                context,
                rows[index].mcId,
                subtitle: rows[index].name,
                zebra: index.isOdd,
              ),
            ),
        ],
      ),
    );
  }
}

Widget _nameCell(
  BuildContext context,
  String title, {
  String subtitle = '',
  bool header = false,
  bool zebra = false,
}) {
  final text = Theme.of(context).textTheme;
  final colors = AppPalette.of(context);
  return Container(
    width: 156,
    height: header ? 42 : 64,
    alignment: Alignment.centerLeft,
    color: header
        ? colors.accentSoft
        : zebra
        ? const Color(0xFFF6F4FB)
        : colors.card,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: subtitle.isEmpty
        ? Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.labelMedium?.copyWith(
              color: header ? colors.onAccentSoft : colors.muted,
            ),
          )
        : Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.labelSmall?.copyWith(color: colors.muted),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleSmall,
              ),
            ],
          ),
  );
}

Widget _gridRow(
  BuildContext context, {
  required List<String> cells,
  List<double>? widths,
  bool header = false,
  bool zebra = false,
}) {
  final colors = AppPalette.of(context);
  final text = Theme.of(context).textTheme;
  final used = widths ?? [for (final _ in cells) 120.0];
  return Row(
    children: [
      for (var i = 0; i < cells.length; i++)
        Container(
          width: i < used.length ? used[i] : 120,
          height: header ? 42 : 64,
          alignment: Alignment.centerLeft,
          color: header
              ? colors.accentSoft
              : zebra
              ? const Color(0xFFF6F4FB)
              : colors.card,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            cells[i],
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: header
                ? text.labelMedium?.copyWith(color: colors.onAccentSoft)
                : text.bodySmall,
          ),
        ),
    ],
  );
}

class _TotalsBar extends StatelessWidget {
  const _TotalsBar({required this.totals});

  final FeeTotals totals;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      color: colors.card,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('This month', style: text.labelLarge),
          const SizedBox(height: 4),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text('Fees ${rupee(totals.total)}'),
              Text('Collected ${rupee(totals.collected)}'),
              Text(
                'Due ${rupee(totals.due)}',
                style: text.bodyMedium?.copyWith(color: _dueInk),
              ),
            ],
          ),
          Text(
            'Course fees stay on each row and are not in this month.',
            style: text.bodySmall?.copyWith(color: colors.muted),
          ),
        ],
      ),
    );
  }
}

class LearnersMagicScreen extends StatelessWidget {
  const LearnersMagicScreen({
    super.key,
    required this.existing,
    required this.seeds,
  });

  final List<LearnerRow> existing;
  final List<LearnerSeed> seeds;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final proposed = proposeLearnerRows(existing, seeds);
    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: const LearnerLogoBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Text('Magic create', style: text.headlineSmall),
          const SizedBox(height: 4),
          Text(
            'Learners from your classes, groups, and academy students.',
            style: text.bodyMedium?.copyWith(color: colors.muted),
          ),
          const SizedBox(height: 12),
          if (proposed.isEmpty)
            const AppEmpty(
              icon: AppIcons.magic,
              title: 'Nothing new to add',
              message: 'Everyone from your classes and groups is already here.',
            )
          else ...[
            for (final row in proposed) _ProposalCard(row: row),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () => Navigator.pop(context, proposed),
              icon: const Icon(AppIcons.magic),
              label: Text(
                proposed.length == 1
                    ? 'Add 1 learner'
                    : 'Add ${proposed.length} learners',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProposalCard extends StatelessWidget {
  const _ProposalCard({required this.row});

  final LearnerRow row;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final place = [
      row.className,
      if (row.groupName.isNotEmpty) row.groupName,
      if (row.branchName.isNotEmpty) row.branchName,
    ].join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: appCardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            row.mcId,
            style: text.labelMedium?.copyWith(color: colors.accent),
          ),
          Text(row.name, style: text.titleMedium),
          if (row.phone.isNotEmpty || row.email.isNotEmpty)
            Text(
              [row.phone, if (row.email.isNotEmpty) row.email].join(' · '),
              style: text.bodySmall?.copyWith(color: colors.muted),
            ),
          if (place.isNotEmpty) Text(place, style: text.bodyMedium),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${rupee(row.feeAmount)} ${feeFrequencyLabel(row.feePeriod)}',
              ),
              _StatusChip(paid: row.feeStatus == 'paid'),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.paid});

  final bool paid;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: paid ? _paidWell : _dueWell,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        paid ? 'Paid' : 'Due',
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: paid ? _paidInk : _dueInk),
      ),
    );
  }
}

class LearnerDetailScreen extends StatelessWidget {
  const LearnerDetailScreen({
    super.key,
    required this.row,
    required this.columns,
  });

  final LearnerRow row;
  final List<LearnerColumn> columns;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final fields = <(String, String)>[
      ('Phone', row.phone),
      ('Email', row.email),
      ('Fees', '${rupee(row.feeAmount)} ${feeFrequencyLabel(row.feePeriod)}'),
      ('Paid', rupee(row.amountPaid)),
      ('Class', row.className),
      ('Group', row.groupName),
      ('Branch', row.branchName),
      ('Joined', joinedLabel(row.joinedAt)),
      for (final column in columns) (column.name, _customLabel(column, row)),
    ];
    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: const LearnerLogoBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Text(
            row.mcId,
            style: text.labelLarge?.copyWith(color: colors.accent),
          ),
          Text(row.name, style: text.headlineSmall),
          const SizedBox(height: 8),
          _StatusChip(paid: row.feeStatus == 'paid'),
          const SizedBox(height: 14),
          for (final field in fields)
            if (field.$2.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      field.$1,
                      style: text.labelMedium?.copyWith(color: colors.muted),
                    ),
                    Text(field.$2, style: text.bodyLarge),
                  ],
                ),
              ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: () => Navigator.pop(context, row),
            icon: const Icon(AppIcons.edit),
            label: const Text('Edit'),
          ),
        ],
      ),
    );
  }
}

class _RowResult {
  const _RowResult(this.row, {this.deleted = false});

  final LearnerRow row;
  final bool deleted;
}

class LearnerRowForm extends StatefulWidget {
  const LearnerRowForm({
    super.key,
    required this.row,
    required this.columns,
    required this.isNew,
  });

  final LearnerRow row;
  final List<LearnerColumn> columns;
  final bool isNew;

  @override
  State<LearnerRowForm> createState() => _LearnerRowFormState();
}

class _LearnerRowFormState extends State<LearnerRowForm> {
  late final name = TextEditingController(text: widget.row.name);
  late final phone = TextEditingController(text: widget.row.phone);
  late final email = TextEditingController(text: widget.row.email);
  late final fee = TextEditingController(text: '${widget.row.feeAmount}');
  late final paid = TextEditingController(text: '${widget.row.amountPaid}');
  late final className = TextEditingController(text: widget.row.className);
  late final groupName = TextEditingController(text: widget.row.groupName);
  late final branch = TextEditingController(text: widget.row.branchName);
  late final joined = TextEditingController(text: widget.row.joinedAt);
  late String period = widget.row.feePeriod;
  late String status = widget.row.feeStatus;
  late Map<String, String> custom = {...widget.row.custom};

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    email.dispose();
    fee.dispose();
    paid.dispose();
    className.dispose();
    groupName.dispose();
    branch.dispose();
    joined.dispose();
    super.dispose();
  }

  void _save() {
    if (name.text.trim().isEmpty) return;
    final amount = int.tryParse(fee.text.trim()) ?? 0;
    var given = int.tryParse(paid.text.trim()) ?? 0;
    if (status == 'paid') given = amount;
    if (status == 'due' && amount > 0 && given >= amount) given = 0;
    Navigator.pop(
      context,
      _RowResult(
        widget.row.copyWith(
          name: name.text.trim(),
          phone: phone.text.trim(),
          email: email.text.trim(),
          feeAmount: amount,
          amountPaid: given,
          feePeriod: period,
          feeStatus: status,
          className: className.text.trim(),
          groupName: groupName.text.trim(),
          branchName: branch.text.trim(),
          joinedAt: joined.text.trim(),
          custom: custom,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.isNew ? 'Add learner' : 'Edit ${widget.row.mcId}',
                style: text.titleLarge,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  prefixIcon: Icon(AppIcons.profile),
                  labelText: 'Name',
                ),
              ),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone'),
              ),
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email (optional)',
                ),
              ),
              TextField(
                controller: fee,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  prefixIcon: Icon(AppIcons.fees),
                  labelText: 'Fee amount (₹)',
                ),
              ),
              const SizedBox(height: 8),
              Text('Frequency', style: text.labelLarge),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final item in const [
                    ('month', 'Monthly'),
                    ('course', 'Per course'),
                    ('session', 'Per session'),
                  ])
                    ChoiceChip(
                      label: Text(item.$2),
                      selected: period == item.$1,
                      onSelected: (_) => setState(() => period = item.$1),
                    ),
                ],
              ),
              TextField(
                controller: paid,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Paid this month (₹)',
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'paid', label: Text('Paid')),
                  ButtonSegment(value: 'due', label: Text('Due')),
                ],
                selected: {status},
                onSelectionChanged: (value) =>
                    setState(() => status = value.first),
              ),
              TextField(
                controller: className,
                decoration: const InputDecoration(labelText: 'Class'),
              ),
              TextField(
                controller: groupName,
                decoration: const InputDecoration(labelText: 'Group'),
              ),
              TextField(
                controller: branch,
                decoration: const InputDecoration(labelText: 'Branch'),
              ),
              TextField(
                controller: joined,
                decoration: const InputDecoration(
                  labelText: 'Joined date',
                  hintText: '2026-06-12',
                ),
              ),
              for (final column in widget.columns) ...[
                const SizedBox(height: 8),
                _CustomField(
                  column: column,
                  value: custom[column.id] ?? '',
                  onChanged: (value) =>
                      setState(() => custom[column.id] = value),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  if (!widget.isNew)
                    TextButton(
                      onPressed: () => Navigator.pop(
                        context,
                        _RowResult(widget.row, deleted: true),
                      ),
                      child: const AppActionLabel(
                        icon: AppIcons.delete,
                        label: 'Delete',
                      ),
                    ),
                  const Spacer(),
                  FilledButton(
                    onPressed: _save,
                    child: const AppActionLabel(
                      icon: AppIcons.save,
                      label: 'Save',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomField extends StatelessWidget {
  const _CustomField({
    required this.column,
    required this.value,
    required this.onChanged,
  });

  final LearnerColumn column;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    if (column.type == 'bool') {
      return SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(column.name),
        value: value == 'yes',
        onChanged: (next) => onChanged(next ? 'yes' : 'no'),
      );
    }
    if (column.type == 'dropdown') {
      final current = column.options.contains(value) ? value : '';
      return DropdownButtonFormField<String>(
        initialValue: current,
        isExpanded: true,
        decoration: InputDecoration(labelText: column.name),
        items: [
          const DropdownMenuItem(value: '', child: Text('Choose')),
          for (final option in column.options)
            DropdownMenuItem(value: option, child: Text(option)),
        ],
        onChanged: (next) => onChanged(next ?? ''),
      );
    }
    return TextFormField(
      initialValue: value,
      keyboardType: column.type == 'number'
          ? TextInputType.number
          : TextInputType.text,
      decoration: InputDecoration(
        labelText: column.name,
        hintText: column.type == 'date' ? '2026-06-12' : null,
      ),
      onChanged: onChanged,
    );
  }
}

class LearnerColumnsScreen extends StatefulWidget {
  const LearnerColumnsScreen({super.key, required this.columns});

  final List<LearnerColumn> columns;

  @override
  State<LearnerColumnsScreen> createState() => _LearnerColumnsScreenState();
}

class _LearnerColumnsScreenState extends State<LearnerColumnsScreen> {
  late List<LearnerColumn> columns = [...widget.columns];

  Future<void> _add() async {
    final created = await showModalBottomSheet<LearnerColumn>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => AddLearnerColumnSheet(existing: columns),
    );
    if (created == null) return;
    setState(() => columns = [...columns, created]);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: LearnerLogoBar(onBack: () => Navigator.pop(context, columns)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Text('Custom columns', style: text.headlineSmall),
          const SizedBox(height: 4),
          Text(
            'MC ID, name, contact, fees, class, branch, and status stay fixed.',
            style: text.bodyMedium?.copyWith(color: colors.muted),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: columns.length >= learnerColumnLimit ? null : _add,
            icon: const Icon(Icons.add),
            label: const Text('Add column'),
          ),
          const SizedBox(height: 12),
          if (columns.isEmpty)
            const AppEmpty(
              icon: Icons.view_column_outlined,
              title: 'No extra columns',
              message: 'Add a text, number, date, yes/no, or dropdown column.',
            )
          else
            for (var index = 0; index < columns.length; index++)
              _ColumnTile(
                key: ValueKey(columns[index].id),
                column: columns[index],
                onRename: (name) => setState(() {
                  columns = renameLearnerColumn(
                    columns,
                    columns[index].id,
                    name,
                  );
                }),
                onUp: index == 0
                    ? null
                    : () => setState(() {
                        columns = moveLearnerColumn(columns, index, -1);
                      }),
                onDown: index == columns.length - 1
                    ? null
                    : () => setState(() {
                        columns = moveLearnerColumn(columns, index, 1);
                      }),
                onDelete: () => setState(() {
                  columns = [
                    for (final column in columns)
                      if (column.id != columns[index].id) column,
                  ];
                }),
              ),
        ],
      ),
    );
  }
}

class _ColumnTile extends StatelessWidget {
  const _ColumnTile({
    super.key,
    required this.column,
    required this.onRename,
    required this.onUp,
    required this.onDown,
    required this.onDelete,
  });

  final LearnerColumn column;
  final ValueChanged<String> onRename;
  final VoidCallback? onUp;
  final VoidCallback? onDown;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: appCardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            initialValue: column.name,
            decoration: const InputDecoration(labelText: 'Column name'),
            onFieldSubmitted: onRename,
          ),
          const SizedBox(height: 4),
          Text(
            learnerColumnTypeLabel(column.type),
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: colors.onAccentSoft),
          ),
          if (column.options.isNotEmpty)
            Text(
              column.options.join(', '),
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colors.muted),
            ),
          Row(
            children: [
              IconButton(
                tooltip: 'Move up',
                onPressed: onUp,
                icon: const Icon(Icons.arrow_upward),
              ),
              IconButton(
                tooltip: 'Move down',
                onPressed: onDown,
                icon: const Icon(Icons.arrow_downward),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Delete column',
                onPressed: onDelete,
                icon: const Icon(AppIcons.delete),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class AddLearnerColumnSheet extends StatefulWidget {
  const AddLearnerColumnSheet({super.key, required this.existing});

  final List<LearnerColumn> existing;

  @override
  State<AddLearnerColumnSheet> createState() => _AddLearnerColumnSheetState();
}

class _AddLearnerColumnSheetState extends State<AddLearnerColumnSheet> {
  final name = TextEditingController();
  final options = TextEditingController();
  String type = 'text';

  @override
  void dispose() {
    name.dispose();
    options.dispose();
    super.dispose();
  }

  void _save() {
    final column = addLearnerColumn(
      widget.existing,
      name: name.text,
      type: type,
      options: splitColumnOptions(options.text),
    );
    if (column == null) return;
    Navigator.pop(context, column);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Add column', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          TextField(
            controller: name,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Column name'),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in learnerColumnTypes)
                ChoiceChip(
                  label: Text(learnerColumnTypeLabel(item)),
                  selected: type == item,
                  onSelected: (_) => setState(() => type = item),
                ),
            ],
          ),
          if (type == 'dropdown') ...[
            const SizedBox(height: 8),
            TextField(
              controller: options,
              decoration: const InputDecoration(
                labelText: 'Options',
                hintText: 'Vocals, Guitar, Keyboard',
              ),
            ),
          ],
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(onPressed: _save, child: const Text('Add')),
          ),
        ],
      ),
    );
  }
}
