import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'firestore_database.dart';
import 'app_icons.dart';

bool _active(Map<String, dynamic> row) => !{
  'left',
  'removed',
  'inactive',
  'pending',
  'invited',
  'rejected',
}.contains((row['status'] ?? 'active').toString().trim().toLowerCase());

/// A person can appear in the roster and several classes. Link all known IDs.
int distinctAcademyPeople(Iterable<Map<String, dynamic>> rows) {
  final parents = <int>[];
  final aliases = <String, int>{};
  int root(int index) {
    while (parents[index] != index) {
      index = parents[index];
    }
    return index;
  }

  for (final row in rows.where(_active)) {
    final index = parents.length;
    parents.add(index);
    final uid = (row['userId'] ?? '').toString().trim();
    final mc = (row['mcId'] ?? '').toString().trim().toUpperCase();
    for (final key in [
      if (uid.isNotEmpty) 'uid:$uid',
      if (mc.isNotEmpty) 'mc:$mc',
    ]) {
      final old = aliases[key];
      if (old != null) parents[root(index)] = root(old);
      aliases[key] = index;
    }
  }
  return {for (var i = 0; i < parents.length; i++) root(i)}.length;
}

String summaryBranchFor(
  Map<String, dynamic> person,
  List<Map<String, dynamic>> branches,
) {
  final id = (person['branchId'] ?? '').toString();
  if (branches.any((branch) => branch['id'] == id)) return id;
  final name = (person['branchName'] ?? id).toString();
  final matches = branches.where((branch) => branch['name'] == name).toList();
  return name.isNotEmpty && matches.length == 1
      ? matches.first['id'].toString()
      : '';
}

class AcademyPeopleCount {
  const AcademyPeopleCount({
    required this.branchId,
    required this.branchName,
    required this.teachers,
    required this.students,
    required this.supervisors,
    required this.helpers,
  });
  final String branchId, branchName;
  final int teachers, students;
  final int? supervisors, helpers;
}

List<AcademyPeopleCount> academyBranchPeopleCounts({
  required List<Map<String, dynamic>> branches,
  required List<Map<String, dynamic>> teachers,
  required List<Map<String, dynamic>> students,
  required List<Map<String, dynamic>> staff,
  bool staffAvailable = true,
}) {
  final ids = [for (final branch in branches) branch['id'].toString()];
  bool assigned(Map<String, dynamic> row, String id) =>
      summaryBranchFor(row, branches) == id;
  final hasUnassigned = [
    ...teachers,
    ...students,
    ...staff,
  ].any((row) => _active(row) && assigned(row, ''));
  return [
    for (final id in [...ids, if (hasUnassigned) ''])
      AcademyPeopleCount(
        branchId: id,
        branchName: id.isEmpty
            ? 'Unassigned'
            : (branches.firstWhere((row) => row['id'] == id)['name'] ??
                      'Branch')
                  .toString(),
        teachers: distinctAcademyPeople(
          teachers.where((row) => assigned(row, id)),
        ),
        students: distinctAcademyPeople(
          students.where((row) => assigned(row, id)),
        ),
        supervisors: staffAvailable
            ? staff
                  .where(
                    (row) =>
                        _active(row) &&
                        assigned(row, id) &&
                        row['role'] == 'supervisor',
                  )
                  .length
            : null,
        helpers: staffAvailable
            ? staff
                  .where(
                    (row) =>
                        _active(row) &&
                        assigned(row, id) &&
                        row['role'] == 'helper',
                  )
                  .length
            : null,
      ),
  ];
}

Future<List<AcademyPeopleCount>> loadAcademyPeopleCounts(
  String academyId,
) async {
  final root = firestore.collection('academies').doc(academyId);
  const server = GetOptions(source: Source.server);
  final branches = await root.collection('branches').get(server);
  final teacherDocs = await root.collection('teachers').get(server);
  final tableDocs = await root.collection('teacherRows').get(server);
  final studentDocs = await root.collection('students').get(server);
  final teachers = [
    for (final doc in teacherDocs.docs)
      {...doc.data(), 'userId': doc.data()['userId'] ?? doc.id},
    for (final doc in tableDocs.docs) doc.data(),
  ];
  final students = [for (final doc in studentDocs.docs) doc.data()];
  final staff = <Map<String, dynamic>>[];
  var staffAvailable = true;
  try {
    final docs = await root.collection('branchStaff').get(server);
    staff.addAll(docs.docs.map((doc) => doc.data()));
  } catch (_) {
    staffAvailable = false;
  }
  // Fetch branches concurrently; retain every branch, even when it is empty.
  final branchPeople = await Future.wait(
    branches.docs.map((branch) async {
      final members = await branch.reference
          .collection('members')
          .where('role', isEqualTo: 'master')
          .get(server);
      final classes = await branch.reference.collection('classes').get(server);
      final learners = await Future.wait(
        classes.docs.map(
          (course) => course.reference.collection('learners').get(server),
        ),
      );
      return (
        teachers: [
          for (final doc in members.docs)
            {
              ...doc.data(),
              'userId': doc.data()['userId'] ?? doc.id,
              'branchId': branch.id,
            },
        ],
        students: [
          for (final group in learners)
            for (final doc in group.docs)
              {...doc.data(), 'branchId': branch.id},
        ],
      );
    }),
  );
  for (final branch in branchPeople) {
    teachers.addAll(branch.teachers);
    students.addAll(branch.students);
  }
  return academyBranchPeopleCounts(
    branches:
        [
          for (final doc in branches.docs) {...doc.data(), 'id': doc.id},
        ]..sort(
          (a, b) => (a['name'] ?? '').toString().compareTo(
            (b['name'] ?? '').toString(),
          ),
        ),
    teachers: teachers,
    students: students,
    staff: staff,
    staffAvailable: staffAvailable,
  );
}

class AcademyBranchCountsPanel extends StatefulWidget {
  const AcademyBranchCountsPanel({super.key, required this.academyId});
  final String academyId;
  @override
  State<AcademyBranchCountsPanel> createState() =>
      _AcademyBranchCountsPanelState();
}

class _AcademyBranchCountsPanelState extends State<AcademyBranchCountsPanel> {
  late Future<List<AcademyPeopleCount>> counts = loadAcademyPeopleCounts(
    widget.academyId,
  );
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          const Expanded(
            child: Text(
              'People by branch',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          IconButton(
            tooltip: 'Refresh branch counts',
            onPressed: () => setState(
              () => counts = loadAcademyPeopleCounts(widget.academyId),
            ),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      FutureBuilder<List<AcademyPeopleCount>>(
        future: counts,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Text(
              'Could not load branch counts. Tap refresh to retry.',
            );
          }
          if (!snapshot.hasData) return const LinearProgressIndicator();
          return AcademyBranchCountsList(rows: snapshot.data!);
        },
      ),
      const SizedBox(height: 16),
    ],
  );
}

class AcademyBranchCountsList extends StatelessWidget {
  const AcademyBranchCountsList({super.key, required this.rows});
  final List<AcademyPeopleCount> rows;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (rows.isEmpty) const Text('No branches yet.'),
      for (final row in rows)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.branchName,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    for (final entry in [
                      ('Teachers', row.teachers),
                      ('Students', row.students),
                      ('Supervisors', row.supervisors),
                      ('Helpers', row.helpers),
                    ])
                      AppCountPill(
                        icon: switch (entry.$1) {
                          'Teachers' => AppIcons.teacher,
                          'Students' => AppIcons.learners,
                          'Supervisors' => AppIcons.supervisor,
                          _ => AppIcons.helper,
                        },
                        tone: switch (entry.$1) {
                          'Students' => AppIconTone.orange,
                          'Supervisors' => AppIconTone.blue,
                          'Helpers' => AppIconTone.gold,
                          _ => AppIconTone.teal,
                        },
                        label: '${entry.$1}: ${entry.$2 ?? '—'}',
                      ),
                  ],
                ),
                if (row.supervisors == null)
                  const Text(
                    'Support staff counts unavailable. Check access and refresh.',
                  ),
              ],
            ),
          ),
        ),
    ],
  );
}
