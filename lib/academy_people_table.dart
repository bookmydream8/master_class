import 'app_surfaces.dart';

import 'package:flutter/material.dart';

import 'academy_fees.dart';
import 'academy_staff.dart';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_database.dart';

Future<void> openAcademyLearnersTable(BuildContext context, String academyId) =>
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AcademyLearnersTablePage(academyId: academyId),
      ),
    );

class AcademyLearnersTablePage extends StatefulWidget {
  const AcademyLearnersTablePage({super.key, required this.academyId});
  final String academyId;
  @override
  State<AcademyLearnersTablePage> createState() =>
      _AcademyLearnersTablePageState();
}

class _AcademyLearnersTablePageState extends State<AcademyLearnersTablePage> {
  late final Future<List<Map<String, dynamic>>> rows = _load();
  Future<List<Map<String, dynamic>>> _load() async {
    final root = firestore.collection('academies').doc(widget.academyId);
    final students = await root
        .collection('students')
        .get(const GetOptions(source: Source.server));
    final all = [for (final doc in students.docs) doc.data()];
    final branches = await root.collection('branches').get();
    for (final branch in branches.docs) {
      final classes = await branch.reference.collection('classes').get();
      for (final course in classes.docs) {
        final learners = await course.reference.collection('learners').get();
        all.addAll([
          for (final doc in learners.docs)
            {
              ...doc.data(),
              'branchName': branch.data()['name'],
              'className': course.data()['name'],
            },
        ]);
      }
    }
    return all;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppPageBar(title: const Text('Learners table')),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: rows,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text(
              'Could not load learners. Check owner access and connection.',
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: AcademyPeopleTable(teachers: false, rows: snapshot.data!),
        );
      },
    ),
  );
}

/// Branch rosters display data only; management actions belong to the branch.
class AcademyPeopleTable extends StatelessWidget {
  const AcademyPeopleTable({
    super.key,
    required this.teachers,
    required this.rows,
  });
  final bool teachers;
  final List<Map<String, dynamic>> rows;

  @override
  Widget build(BuildContext context) {
    final columns = teachers
        ? ['MC ID', 'Name', 'Phone', 'Email', 'Branch', 'Salary', 'Work Days']
        : [
            'MC ID',
            'Name',
            'Phone',
            'Email',
            'Branch',
            'Class',
            'Batch',
            'Grade',
            'Fee',
            'Paid',
            'Pending',
            'Status',
          ];
    final background = teachers
        ? const Color(0xFFE6F1FC)
        : const Color(0xFFFFF1D9);
    return Container(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.antiAlias,
      width: double.infinity,
      child: rows.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                teachers
                    ? 'No teachers in this branch.'
                    : 'No learners in this branch.',
              ),
            )
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingTextStyle: const TextStyle(
                  color: Color(0xFF17324D),
                  fontWeight: FontWeight.bold,
                ),
                dataTextStyle: const TextStyle(color: Color(0xFF17324D)),
                headingRowColor: WidgetStatePropertyAll(
                  teachers ? const Color(0xFFC7DFF5) : const Color(0xFFFFDCA4),
                ),
                dataRowColor: WidgetStatePropertyAll(background),
                columns: [
                  for (final column in columns) DataColumn(label: Text(column)),
                ],
                rows: [
                  for (final row in rows)
                    DataRow(
                      cells: [
                        DataCell(Text((row['mcId'] ?? '').toString())),
                        DataCell(Text((row['name'] ?? '').toString())),
                        DataCell(Text((row['phone'] ?? '').toString())),
                        DataCell(Text((row['email'] ?? '').toString())),
                        DataCell(
                          Text(
                            (row['branchName'] ?? '').toString().isEmpty
                                ? 'Unassigned'
                                : row['branchName'].toString(),
                          ),
                        ),
                        if (teachers) ...[
                          DataCell(Text('₹${row['salaryAmount'] ?? 0}')),
                          DataCell(
                            Text(scheduleSummary(hoursFrom(row['hours']))),
                          ),
                        ] else ...[
                          DataCell(Text((row['className'] ?? '').toString())),
                          DataCell(Text((row['batchId'] ?? '').toString())),
                          DataCell(Text((row['gradeLevel'] ?? '').toString())),
                          DataCell(
                            Text(
                              '₹${row['unitAmount'] ?? 0} / ${row['feePeriod'] ?? 'month'}',
                            ),
                          ),
                          DataCell(Text('₹${row['amountPaid'] ?? 0}')),
                          DataCell(
                            Text(
                              '₹${(studentBilledTotal(row) - ((row['amountPaid'] as num?) ?? 0)).clamp(0, double.infinity)}',
                            ),
                          ),
                          DataCell(Text((row['status'] ?? '').toString())),
                        ],
                      ],
                    ),
                ],
              ),
            ),
    );
  }
}
