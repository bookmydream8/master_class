import 'app_icons.dart';
import 'app_surfaces.dart';

import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'firestore_database.dart';

String learnerFeeMonth(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}';
String learnerFeeId(String path, String month, {String enrollmentId = ''}) =>
    '${base64Url.encode(utf8.encode('$path#$enrollmentId')).replaceAll('=', '')}_$month';
num _amount(Map<String, dynamic> data, String field) =>
    data[field] is num ? data[field] as num : 0;

num studentBilledTotal(Map<String, dynamic> data) {
  if (data['feeBilledTotal'] is num) return data['feeBilledTotal'] as num;
  final months = _amount(data, 'monthsBilled');
  return _amount(data, 'unitAmount') *
      (data['feePeriod'] == 'course'
          ? 1
          : months < 1
          ? 1
          : months);
}

void checkFeeEnrollment(Map<String, dynamic> student, String expectedId) {
  if ((student['feeAccountId'] ?? '') != expectedId) {
    throw StateError(
      'Enrollment changed. Reopen the branch before recording fees.',
    );
  }
}

/// Changes only the selected month's contribution; legacy balances stay unallocated.
Map<String, dynamic> monthlyFeeBalanceUpdate(
  Map<String, dynamic> student,
  Map<String, dynamic>? previous, {
  required int billed,
  required int paid,
}) {
  if (billed < 0 || paid < 0) {
    throw ArgumentError('Fee amounts cannot be negative');
  }
  return {
    'feeBilledTotal':
        studentBilledTotal(student) +
        billed -
        _amount(previous ?? {}, 'billed'),
    'amountPaid':
        _amount(student, 'amountPaid') + paid - _amount(previous ?? {}, 'paid'),
  };
}

Map<String, dynamic> _feeRecord(
  DocumentReference<Map<String, dynamic>> person,
  Map<String, dynamic> data,
  String month,
  int billed,
  int paid,
) => {
  'learnerPath': person.path,
  'learnerId': person.id,
  'enrollmentId': (data['feeAccountId'] ?? '').toString(),
  'name': (data['name'] ?? 'Learner').toString(),
  'mcId': (data['mcId'] ?? '').toString(),
  'branchId': (data['branchId'] ?? '').toString(),
  'branchName': (data['branchName'] ?? '').toString(),
  'month': month,
  'billed': billed,
  'paid': paid,
  'updatedAt': FieldValue.serverTimestamp(),
};

/// New monthly enrollments start a dated ledger without duplicating their totals.
void addStudentWithMonthlyFee(
  WriteBatch batch,
  DocumentReference<Map<String, dynamic>> root,
  DocumentReference<Map<String, dynamic>> student,
  Map<String, dynamic> data, {
  DateTime? now,
}) {
  final enrollmentId = root.collection('students').doc().id;
  final enrolled = {
    ...data,
    'feeAccountId': enrollmentId,
    'feeBilledTotal': studentBilledTotal(data),
  };
  batch.set(student, enrolled);
  if (data['feePeriod'] != 'month') return;
  final month = learnerFeeMonth(now ?? DateTime.now());
  batch.set(
    root
        .collection('learnerFees')
        .doc(learnerFeeId(student.path, month, enrollmentId: enrollmentId)),
    _feeRecord(
      student,
      enrolled,
      month,
      _amount(data, 'unitAmount').toInt(),
      _amount(data, 'amountPaid').toInt(),
    ),
  );
}

Future<void> saveMonthlyLearnerFee(
  String academyId,
  DocumentReference<Map<String, dynamic>> person,
  String month,
  int billed,
  int paid, {
  required String expectedEnrollmentId,
  String branchId = '',
  String branchName = '',
}) async {
  if (!RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(month)) {
    throw ArgumentError('Choose a valid month');
  }
  if (FirebaseAuth.instance.currentUser == null) {
    throw StateError('Sign in first');
  }
  await firestore.runTransaction((transaction) async {
    final learner = await transaction.get(person);
    final data = learner.data();
    if (data == null) throw StateError('Learner no longer enrolled');
    checkFeeEnrollment(data, expectedEnrollmentId);
    final ledger = firestore
        .collection('academies')
        .doc(academyId)
        .collection('learnerFees')
        .doc(
          learnerFeeId(
            person.path,
            month,
            enrollmentId: (data['feeAccountId'] ?? '').toString(),
          ),
        );
    final old = await transaction.get(ledger);
    final balances = monthlyFeeBalanceUpdate(
      data,
      old.data(),
      billed: billed,
      paid: paid,
    );
    transaction.update(person, balances);
    transaction.set(ledger, {
      ..._feeRecord(person, data, month, billed, paid),
      if (branchId.isNotEmpty) 'branchId': branchId,
      if (branchName.isNotEmpty) 'branchName': branchName,
    });
  });
}

typedef FeeLearner = ({
  DocumentReference<Map<String, dynamic>> reference,
  Map<String, dynamic> data,
});

class MonthlyLearnerFeeDialog extends StatefulWidget {
  const MonthlyLearnerFeeDialog({
    super.key,
    required this.academyId,
    required this.branchId,
    required this.branchName,
    required this.month,
    required this.learners,
    required this.records,
  });
  final String academyId, branchId, branchName, month;
  final List<FeeLearner> learners;
  final List<Map<String, dynamic>> records;
  @override
  State<MonthlyLearnerFeeDialog> createState() => _MonthlyFeeDialogState();
}

class _MonthlyFeeDialogState extends State<MonthlyLearnerFeeDialog> {
  final billed = TextEditingController();
  final paid = TextEditingController();
  int selected = 0;
  bool saving = false;
  String? error;

  @override
  void initState() {
    super.initState();
    _fill();
  }

  void _fill() {
    final person = widget.learners[selected];
    final existing = widget.records.where(
      (row) =>
          row['learnerPath'] == person.reference.path &&
          (row['enrollmentId'] ?? '') == (person.data['feeAccountId'] ?? ''),
    );
    billed.text =
        '${existing.isEmpty ? (person.data['feePeriod'] == 'course' ? 0 : _amount(person.data, 'unitAmount')) : existing.first['billed']}';
    paid.text = '${existing.isEmpty ? 0 : existing.first['paid']}';
  }

  @override
  void dispose() {
    billed.dispose();
    paid.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final due = int.tryParse(billed.text.trim());
    final received = int.tryParse(paid.text.trim());
    if (due == null || received == null || due < 0 || received < 0) {
      setState(() => error = 'Enter valid, non-negative whole amounts.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final learner = widget.learners[selected];
      await saveMonthlyLearnerFee(
        widget.academyId,
        learner.reference,
        widget.month,
        due,
        received,
        expectedEnrollmentId: (learner.data['feeAccountId'] ?? '').toString(),
        branchId: widget.branchId,
        branchName: widget.branchName,
      );
      if (mounted) Navigator.pop(context);
    } on StateError catch (failure) {
      if (mounted) {
        setState(() {
          saving = false;
          error = failure.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          error =
              'Could not save fees. Check connection and owner permissions.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: AlertDialog(
      title: Text('Learner fees · ${widget.month}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<int>(
              initialValue: selected,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Learner'),
              items: [
                for (var i = 0; i < widget.learners.length; i++)
                  DropdownMenuItem(
                    value: i,
                    child: Text(
                      '${widget.learners[i].data['name'] ?? 'Learner'} · ${widget.learners[i].data['mcId'] ?? widget.learners[i].reference.id}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: saving
                  ? null
                  : (value) => setState(() {
                      selected = value ?? 0;
                      error = null;
                      _fill();
                    }),
            ),
            TextField(
              controller: billed,
              enabled: !saving,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                prefixIcon: Icon(AppIcons.fees),
                labelText: 'Fees billed for month (₹)',
              ),
            ),
            TextField(
              controller: paid,
              enabled: !saving,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                prefixIcon: Icon(AppIcons.fees),
                labelText: 'Total paid for month (₹)',
              ),
            ),
            const Text(
              'Enter the total received for this month. Saving again replaces that month’s total.',
            ),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: saving ? null : _save,
          child: Text(saving ? 'Saving…' : 'Save'),
        ),
      ],
    ),
  );
}

class AcademyMonthlyFeesPage extends StatefulWidget {
  const AcademyMonthlyFeesPage({
    super.key,
    required this.academyId,
    required this.learners,
    this.branchId = '',
    this.branchName = '',
  });
  final String academyId;
  final List<FeeLearner> learners;
  final String branchId;
  final String branchName;
  @override
  State<AcademyMonthlyFeesPage> createState() => _AcademyMonthlyFeesPageState();
}

class _AcademyMonthlyFeesPageState extends State<AcademyMonthlyFeesPage> {
  DateTime month = DateTime.now();
  Future<void> _record(List<Map<String, dynamic>> records) => showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => MonthlyLearnerFeeDialog(
      academyId: widget.academyId,
      branchId: widget.branchId,
      branchName: widget.branchName,
      month: learnerFeeMonth(month),
      learners: widget.learners,
      records: records,
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppPageBar(title: const Text('Monthly learner fees')),
    body: Column(
      children: [
        ListTile(
          title: Text(learnerFeeMonth(month)),
          subtitle: Text(widget.branchName),
          trailing: const Icon(AppIcons.schedule),
          onTap: () async {
            final chosen = await showDatePicker(
              context: context,
              initialDate: month,
              firstDate: DateTime(2000),
              lastDate: DateTime(DateTime.now().year + 1, 12, 31),
            );
            if (chosen != null && mounted) setState(() => month = chosen);
          },
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Earlier cumulative balances remain unallocated. Record each month explicitly; months are not billed automatically.',
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            key: ValueKey(learnerFeeMonth(month)),
            stream: firestore
                .collection('academies')
                .doc(widget.academyId)
                .collection('learnerFees')
                .where('month', isEqualTo: learnerFeeMonth(month))
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Center(
                  child: Text(
                    'Could not load fees. Check owner access and deployed finance rules.',
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final records = [
                for (final doc in snapshot.data!.docs)
                  if (doc.data()['branchId'] == widget.branchId) doc.data(),
              ];
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  FilledButton.icon(
                    onPressed: widget.learners.isEmpty
                        ? null
                        : () => _record(records),
                    icon: const Icon(AppIcons.fees),
                    label: const Text('Record learner fees'),
                  ),
                  if (records.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('No fees recorded for this month.'),
                    ),
                  for (final row in records)
                    Card(
                      color: const Color(0xFFFFF0D4),
                      child: ListTile(
                        textColor: const Color(0xFF4C3516),
                        title: Text((row['name'] ?? 'Learner').toString()),
                        subtitle: Text(
                          'Billed ₹${row['billed']} · Paid ₹${row['paid']} · Pending ₹${(_amount(row, 'billed') - _amount(row, 'paid')).clamp(0, double.infinity)}',
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}
