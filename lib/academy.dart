import 'home_actions.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'app_footer.dart';
import 'app_theme.dart';
import 'class_roster.dart';
import 'firestore_database.dart';
import 'member_id.dart';
import 'attendance_place.dart';
import 'academy_branches.dart';
import 'add_teacher.dart';
import 'academy_staff.dart';
import 'academy_broadcast.dart';
import 'learner_table.dart';

int feeTotal({
  required int unitAmount,
  required String feePeriod,
  int months = 1,
}) {
  if (unitAmount <= 0) return 0;
  if (feePeriod == 'course') return unitAmount;
  final count = months < 1 ? 1 : months;
  return unitAmount * count;
}

int feePending({required int total, required int paid}) {
  final pending = total - paid;
  return pending < 0 ? 0 : pending;
}

String monthKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}';

class AcademyPage extends StatelessWidget {
  const AcademyPage({
    super.key,
    required this.academyId,
    this.teacherOnly = false,
    this.startOnBranches = false,
    this.initialTab = 0,
  });

  final String academyId;
  final bool teacherOnly;
  final bool startOnBranches;
  final int initialTab;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: firestore.collection('academies').doc(academyId).snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data();
        final name = (data?['name'] ?? 'Academy').toString();
        final user = FirebaseAuth.instance.currentUser;
        final founderId = (data?['ownerId'] ?? '').toString();
        if (!teacherOnly && user != null) {
          if (founderId == user.uid) {
            return AcademyDashboard(
              academyId: academyId,
              name: name,
              founderId: founderId,
              startOnBranches: startOnBranches,
              initialTab: initialTab,
            );
          }
          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: firestore
                .collection('academies')
                .doc(academyId)
                .collection('owners')
                .doc(user.uid)
                .snapshots(),
            builder: (context, ownership) => ownership.data?.exists == true
                ? AcademyDashboard(
                    academyId: academyId,
                    name: name,
                    founderId: founderId,
                    startOnBranches: startOnBranches,
                    initialTab: initialTab,
                  )
                : TeacherAcademyView(academyId: academyId, name: name),
          );
        }
        return TeacherAcademyView(academyId: academyId, name: name);
      },
    );
  }
}

class AcademyDashboard extends StatelessWidget {
  const AcademyDashboard({
    super.key,
    required this.academyId,
    required this.name,
    required this.founderId,
    this.startOnBranches = false,
    this.initialTab = 0,
  });

  final String academyId;
  final String name;
  final String founderId;
  final bool startOnBranches;
  final int initialTab;

  @override
  Widget build(BuildContext context) {
    final tab = startOnBranches ? 0 : initialTab.clamp(0, 5);
    return DefaultTabController(
      length: 6,
      initialIndex: tab,
      child: Scaffold(
        bottomNavigationBar: const AppFooter(),
        appBar: AppBar(
          title: Text(name),
          actions: [
            IconButton(
              tooltip: 'Delete academy',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Delete academy?'),
                    content: const Text('Delete all branches first. This removes the academy from the directory.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                      FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
                    ],
                  ),
                );
                if (confirmed != true) return;
                try {
                  final academy = firestore.collection('academies').doc(academyId);
                  final branches = await academy.collection('branches').limit(1).get();
                  if (branches.docs.isNotEmpty) {
                    throw StateError('Delete the academy branches first.');
                  }
                  await academy.delete();
                  if (context.mounted) Navigator.of(context).pop();
                } catch (error) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Could not delete academy: $error')),
                    );
                  }
                }
              },
            ),
            IconButton(
              tooltip: 'Broadcast message',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AcademyBroadcastPage(
                    academyId: academyId,
                    academyName: name,
                    owner: true,
                  ),
                ),
              ),
              icon: const Icon(Icons.campaign_outlined),
            ),
            IconButton(
              tooltip: 'Academy owners',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AcademyOwnersPage(
                    academyId: academyId,
                    academyName: name,
                    founderId: founderId,
                  ),
                ),
              ),
              icon: const Icon(Icons.admin_panel_settings_outlined),
            ),
            IconButton(
              tooltip: 'Academy photo',
              onPressed: () => editAcademyPhoto(context, academyId),
              icon: const Icon(Icons.add_a_photo_outlined),
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Branches'),
              Tab(text: 'Teachers'),
              Tab(text: 'Batches'),
              Tab(text: 'Students'),
              Tab(text: 'Summary'),
              Tab(text: 'Attendance'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            AcademyBranchesTab(academyId: academyId, owner: true),
            _TeachersTab(academyId: academyId),
            _BatchesTab(academyId: academyId),
            _StudentsTab(academyId: academyId),
            _SummaryTab(academyId: academyId),
            AcademyAttendancePlaces(academyId: academyId),
          ],
        ),
      ),
    );
  }
}

class _TeachersTab extends StatelessWidget {
  const _TeachersTab({required this.academyId});
  final String academyId;

  @override
  Widget build(BuildContext context) {
    final teachers = firestore
        .collection('academies')
        .doc(academyId)
        .collection('teachers');
    return Scaffold(
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: teachers.snapshots(),
        builder: (context, snapshot) {
          final docs = snapshot.data?.docs ?? [];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () => _magic(context),
                    icon: const Icon(Icons.auto_awesome),
                    label: const Text('Magic create'),
                  ),
                  OutlinedButton(
                    onPressed: () => _table(context),
                    child: const Text('Teacher table'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AddTeacherPage(academyId: academyId),
                      ),
                    ),
                    icon: const Icon(Icons.person_add_alt_1),
                    label: const Text('Add teacher'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => openLearnersTable(
                      context,
                      tableId: academyId,
                      title: 'Learners',
                    ),
                    icon: const Icon(Icons.table_chart_outlined),
                    label: const Text('Learners table'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _PendingTeacherInvites(academyId: academyId),
              if (docs.isEmpty)
                const AppEmpty(
                  icon: Icons.person_outline,
                  title: 'No teachers yet',
                  message: 'Invite a teacher, or use Magic create to start the table.',
                ),
              for (final doc in docs)
                ListTile(
                  title: Text((doc.data()['name'] ?? 'Teacher').toString()),
                  subtitle: Text(
                    'Salary ₹${doc.data()['salaryAmount'] ?? 0} / month',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton(
                        onPressed: () => _paySalary(context, doc.id, doc.data()),
                        child: const Text('Pay'),
                      ),
                      IconButton(
                        tooltip: 'Remove teacher',
                        icon: const Icon(Icons.person_remove_outlined),
                        onPressed: () => _removeTeacher(
                          context,
                          doc.reference,
                          (doc.data()['name'] ?? 'Teacher').toString(),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: EmbossedCircleButton(
        onTap: () => _invite(context),
        icon: Icons.add,
        color: const Color(0xFFF6D886),
        label: 'Teacher',
      ),
    );
  }

  Future<List<TeacherRow>> _savedRows() async {
    try {
      final saved = await firestore
          .collection('academies')
          .doc(academyId)
          .collection('teacherRows')
          .get();
      final teachers = await firestore
          .collection('academies')
          .doc(academyId)
          .collection('teachers')
          .get();
      final existing = [
        for (final doc in teachers.docs)
          TeacherRow(
            id: doc.id,
            mcId: (doc.data()['mcId'] ?? '').toString(),
            name: (doc.data()['name'] ?? 'Teacher').toString(),
            salaryAmount: (doc.data()['salaryAmount'] as num?)?.toInt() ?? 0,
            phone: (doc.data()['phone'] ?? '').toString(),
            branchId: (doc.data()['branchId'] ?? '').toString(),
            branchName: (doc.data()['branchName'] ?? '').toString(),
            userId: doc.id,
            hours: hoursFrom(doc.data()['hours']),
          ),
      ];
      final rows = [
        for (final doc in saved.docs)
          TeacherRow(
            id: doc.id,
            mcId: (doc.data()['mcId'] ?? '').toString(),
            name: (doc.data()['name'] ?? '').toString(),
            salaryAmount: (doc.data()['salaryAmount'] as num?)?.toInt() ?? 0,
            phone: (doc.data()['phone'] ?? '').toString(),
            branchId: (doc.data()['branchId'] ?? '').toString(),
            branchName: (doc.data()['branchName'] ?? '').toString(),
            userId: (doc.data()['userId'] ?? '').toString(),
            hours: hoursFrom(doc.data()['hours']),
          ),
      ];
      return prefillTeacherRows(rows, existing);
    } catch (_) {
      return const [];
    }
  }

  Future<void> _magic(BuildContext context) async {
    final rows = await _savedRows();
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MagicCreatePage(academyId: academyId, rows: rows),
      ),
    );
  }

  Future<void> _table(BuildContext context) async {
    final rows = await _savedRows();
    final checkins = <TeacherCheckIn>[];
    try {
      final snap = await firestore
          .collection('academies')
          .doc(academyId)
          .collection('checkins')
          .limit(200)
          .get();
      for (final doc in snap.docs) {
        final data = doc.data();
        checkins.add(
          TeacherCheckIn(
            id: doc.id,
            rowId: (data['rowId'] ?? '').toString(),
            teacherUid: (data['teacherUid'] ?? '').toString(),
            name: (data['name'] ?? '').toString(),
            kind: (data['kind'] ?? 'in').toString(),
            at:
                DateTime.tryParse((data['at'] ?? '').toString()) ??
                DateTime.now(),
            month: (data['month'] ?? '').toString(),
            branchId: (data['branchId'] ?? '').toString(),
            branchName: (data['branchName'] ?? '').toString(),
            address: (data['address'] ?? '').toString(),
            lat: (data['lat'] as num?)?.toDouble(),
            lng: (data['lng'] as num?)?.toDouble(),
            accuracy: (data['accuracy'] as num?)?.toDouble(),
          ),
        );
      }
    } catch (_) {}
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TeacherTablePage(
          rows: rows,
          checkins: checkins,
          branches: {
            for (final row in rows)
              if (row.branchName.isNotEmpty) row.branchName,
          }.toList(),
          month: monthKey(DateTime.now()),
        ),
      ),
    );
  }

  Future<void> _invite(BuildContext context) async {
    final values = await showDialog<List<String>>(
      context: context,
      builder: (_) => const FieldPromptDialog(
        title: 'Invite a teacher',
        confirm: 'Send',
        fields: [
          FieldPrompt('Name'),
          FieldPrompt('MC ID'),
          FieldPrompt('Phone'),
          FieldPrompt('Email'),
          FieldPrompt('Monthly salary (₹)', initial: '15000'),
        ],
      ),
    );
    if (values == null) return;
    final owner = FirebaseAuth.instance.currentUser;
    if (owner == null) return;
    final academy = await firestore.collection('academies').doc(academyId).get();
    if (!context.mounted) return;
    final academyName = (academy.data()?['name'] ?? 'Academy').toString();
    final inviteId = '${DateTime.now().microsecondsSinceEpoch}';
    String at(int index) => index < values.length ? values[index] : '';
    final payload = {
      'academyId': academyId,
      'academyName': academyName,
      'ownerId': owner.uid,
      'inviteMcId': at(1),
      'invitePhone': at(2),
      'inviteEmail': at(3).toLowerCase(),
      'teacherName': at(0),
      'salaryAmount': int.tryParse(at(4)) ?? 0,
      'status': 'invited',
      'createdAt': FieldValue.serverTimestamp(),
    };
    final batch = firestore.batch();
    batch.set(
      firestore
          .collection('academies')
          .doc(academyId)
          .collection('invites')
          .doc(inviteId),
      payload,
    );
    final emailKey = payload['inviteEmail'] as String;
    final mcKey = payload['inviteMcId'] as String;
    final phoneKey = payload['invitePhone'] as String;
    if (emailKey.isNotEmpty) {
      batch.set(
        firestore
            .collection('academyInvitesByEmail')
            .doc(emailKey)
            .collection('items')
            .doc(academyId),
        payload,
      );
    }
    if (mcKey.isNotEmpty) {
      batch.set(
        firestore
            .collection('academyInvitesByMc')
            .doc(mcKey)
            .collection('items')
            .doc(academyId),
        payload,
      );
    }
    if (phoneKey.isNotEmpty) {
      batch.set(
        firestore
            .collection('academyInvitesByPhone')
            .doc(phoneKey)
            .collection('items')
            .doc(academyId),
        payload,
      );
    }
    try {
      await batch.commit();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not send the invite. Check your connection and try again.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _removeTeacher(
    BuildContext context,
    DocumentReference<Map<String, dynamic>> teacher,
    String name,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Remove $name?'),
        content: const Text('They will no longer be a teacher at this academy.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await teacher.delete();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not remove the teacher. Check your connection and try again.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _paySalary(
    BuildContext context,
    String teacherUid,
    Map<String, dynamic> teacher,
  ) async {
    final values = await showDialog<List<String>>(
      context: context,
      builder: (_) => const FieldPromptDialog(
        title: 'Record salary payment',
        fields: [FieldPrompt('Amount paid now (₹)')],
      ),
    );
    if (values == null || values.isEmpty) return;
    final paidNow = int.tryParse(values.first) ?? 0;
    if (paidNow <= 0) return;
    final key = monthKey(DateTime.now());
    final ref = firestore
        .collection('academies')
        .doc(academyId)
        .collection('salaries')
        .doc('${teacherUid}_$key');
    final total = (teacher['salaryAmount'] as num?)?.toInt() ?? 0;
    try {
      await firestore.runTransaction((tx) async {
        final snap = await tx.get(ref);
        final already = (snap.data()?['paid'] as num?)?.toInt() ?? 0;
        tx.set(ref, {
          'teacherUid': teacherUid,
          'month': key,
          'total': total,
          'paid': already + paidNow,
          'teacherName': teacher['name'] ?? '',
        });
      });
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not record the payment. Check your connection and try again.',
            ),
          ),
        );
      }
    }
  }
}

class _PendingTeacherInvites extends StatelessWidget {
  const _PendingTeacherInvites({required this.academyId});

  final String academyId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: firestore
          .collection('academies')
          .doc(academyId)
          .collection('invites')
          .snapshots(),
      builder: (context, snapshot) {
        final pending = (snapshot.data?.docs ?? [])
            .where((doc) => (doc.data()['status'] ?? 'invited') == 'invited')
            .toList();
        if (pending.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Invites', style: Theme.of(context).textTheme.titleMedium),
            for (final doc in pending)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text((doc.data()['teacherName'] ?? 'Teacher').toString()),
                subtitle: Text(
                  [
                    (doc.data()['inviteMcId'] ?? '').toString(),
                    (doc.data()['inviteEmail'] ?? '').toString(),
                  ].where((part) => part.isNotEmpty).join(' · '),
                ),
                trailing: TextButton(
                  onPressed: () async {
                    final message = await markTeacherInviteAccepted(
                      academyId: academyId,
                      inviteId: doc.id,
                      invite: doc.data(),
                    );
                    if (!context.mounted || message.isEmpty) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(message)),
                    );
                  },
                  child: const Text('Mark accepted'),
                ),
              ),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }
}

class _BatchesTab extends StatelessWidget {
  const _BatchesTab({required this.academyId});
  final String academyId;

  @override
  Widget build(BuildContext context) {
    final batches = firestore
        .collection('academies')
        .doc(academyId)
        .collection('batches');
    return Scaffold(
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: batches.snapshots(),
        builder: (context, snapshot) {
          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return const AppEmpty(
              icon: Icons.groups_outlined,
              title: 'No batches yet',
              message: 'Add a batch and assign a teacher.',
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final doc in docs)
                ListTile(
                  title: Text((doc.data()['name'] ?? 'Batch').toString()),
                  subtitle: Text(
                    '${doc.data()['schedule'] ?? ''} · ${doc.data()['capacity'] ?? 0} seats',
                  ),
                ),
            ],
          );
        },
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: EmbossedCircleButton(
        onTap: () => _add(context),
        icon: Icons.add,
        color: const Color(0xFFF6D886),
        label: 'Batch',
      ),
    );
  }

  Future<void> _add(BuildContext context) async {
    final teachers = await firestore
        .collection('academies')
        .doc(academyId)
        .collection('teachers')
        .get();
    if (!context.mounted) return;
    final teacherChoices = [
      for (final doc in teachers.docs)
        (doc.id, (doc.data()['name'] ?? doc.id).toString()),
    ];
    final draft = await showDialog<_BatchDraft>(
      context: context,
      builder: (_) => _BatchDialog(teachers: teacherChoices),
    );
    if (draft == null || !context.mounted) return;
    try {
      await firestore.collection('academies').doc(academyId).collection('batches').add({
        'name': draft.name,
        'schedule': draft.schedule,
        'capacity': draft.capacity,
        'teacherUid': draft.teacherUid,
      });
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not add the batch. Check your connection and try again.',
            ),
          ),
        );
      }
    }
  }
}

class _BatchDraft {
  const _BatchDraft({
    required this.name,
    required this.schedule,
    required this.capacity,
    required this.teacherUid,
  });

  final String name;
  final String schedule;
  final int capacity;
  final String teacherUid;
}

class _BatchDialog extends StatefulWidget {
  const _BatchDialog({required this.teachers});

  final List<(String, String)> teachers;

  @override
  State<_BatchDialog> createState() => _BatchDialogState();
}

class _BatchDialogState extends State<_BatchDialog> {
  final name = TextEditingController();
  final schedule = TextEditingController(text: 'Mon, Wed · 17:00');
  final capacity = TextEditingController(text: '20');
  late String? teacherUid = widget.teachers.isEmpty ? null : widget.teachers.first.$1;

  @override
  void dispose() {
    name.dispose();
    schedule.dispose();
    capacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final choices = widget.teachers;
    final selected = choices.any((item) => item.$1 == teacherUid)
        ? teacherUid
        : (choices.isEmpty ? null : choices.first.$1);
    return AlertDialog(
      title: const Text('New batch'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Batch name'),
              onChanged: (_) => setState(() {}),
            ),
            TextField(
              controller: schedule,
              decoration: const InputDecoration(labelText: 'Schedule'),
            ),
            TextField(
              controller: capacity,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Capacity'),
            ),
            if (choices.isNotEmpty && selected != null)
              DropdownButtonFormField<String>(
                initialValue: selected,
                items: [
                  for (final item in choices)
                    DropdownMenuItem(value: item.$1, child: Text(item.$2)),
                ],
                onChanged: (value) => setState(() => teacherUid = value),
                decoration: const InputDecoration(labelText: 'Teacher'),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: selected == null || name.text.trim().isEmpty
              ? null
              : () => Navigator.pop(
                  context,
                  _BatchDraft(
                    name: name.text.trim(),
                    schedule: schedule.text.trim(),
                    capacity: int.tryParse(capacity.text.trim()) ?? 20,
                    teacherUid: selected,
                  ),
                ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _StudentsTab extends StatelessWidget {
  const _StudentsTab({required this.academyId});
  final String academyId;

  @override
  Widget build(BuildContext context) {
    final students = firestore
        .collection('academies')
        .doc(academyId)
        .collection('students');
    return Scaffold(
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: students.snapshots(),
        builder: (context, snapshot) {
          final docs = snapshot.data?.docs ?? [];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (docs.isEmpty)
                const ListTile(
                  title: Text('No students yet'),
                  subtitle: Text('Add a student and their fee.'),
                ),
              for (final doc in docs)
                _StudentTile(academyId: academyId, doc: doc),
              const SizedBox(height: 12),
              Text(
                'Branch classes',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              _BranchLearnerBoard(academyId: academyId),
            ],
          );
        },
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: EmbossedCircleButton(
        onTap: () => _add(context),
        icon: Icons.add,
        color: const Color(0xFFF6D886),
        label: 'Student',
      ),
    );
  }

  Future<void> _add(BuildContext context) async {
    final batches = await firestore
        .collection('academies')
        .doc(academyId)
        .collection('batches')
        .get();
    if (!context.mounted) return;
    final batchChoices = [
      for (final doc in batches.docs)
        (
          doc.id,
          (doc.data()['name'] ?? doc.id).toString(),
          (doc.data()['teacherUid'] ?? '').toString(),
        ),
    ];
    final draft = await showDialog<_StudentDraft>(
      context: context,
      builder: (_) => _StudentDialog(batches: batchChoices),
    );
    if (draft == null || !context.mounted) return;
    final id = draft.mcId.isEmpty
        ? 'student_${DateTime.now().millisecondsSinceEpoch}'
        : draft.mcId;
    try {
      await firestore
          .collection('academies')
          .doc(academyId)
          .collection('students')
          .doc(id)
          .set({
            'name': draft.name,
            'mcId': draft.mcId,
            'userId': '',
            'batchId': draft.batchId,
            'batchTeacherUid': draft.teacherUid,
            'unitAmount': draft.fee,
            'feePeriod': draft.period,
            'monthsBilled': 1,
            'amountPaid': 0,
            'status': 'active',
          });
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not add the learner. Check your connection and try again.',
            ),
          ),
        );
      }
    }
  }
}

class _StudentDraft {
  const _StudentDraft({
    required this.name,
    required this.mcId,
    required this.fee,
    required this.period,
    required this.batchId,
    required this.teacherUid,
  });

  final String name;
  final String mcId;
  final int fee;
  final String period;
  final String batchId;
  final String teacherUid;
}

class _StudentDialog extends StatefulWidget {
  const _StudentDialog({required this.batches});

  final List<(String, String, String)> batches;

  @override
  State<_StudentDialog> createState() => _StudentDialogState();
}

class _StudentDialogState extends State<_StudentDialog> {
  final name = TextEditingController();
  final mcId = TextEditingController();
  final fee = TextEditingController(text: '2000');
  var period = 'month';
  String? batchId;

  @override
  void initState() {
    super.initState();
    batchId = widget.batches.isEmpty ? null : widget.batches.first.$1;
  }

  @override
  void dispose() {
    name.dispose();
    mcId.dispose();
    fee.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final batchIds = widget.batches.map((item) => item.$1).toSet();
    final selectedBatch = batchIds.contains(batchId) ? batchId : null;
    return AlertDialog(
      title: const Text('Add student'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Name'),
              onChanged: (_) => setState(() {}),
            ),
            TextField(
              controller: mcId,
              decoration: const InputDecoration(labelText: 'MC ID'),
            ),
            TextField(
              controller: fee,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Fee amount (₹)'),
            ),
            DropdownButtonFormField<String>(
              initialValue: period == 'course' ? 'course' : 'month',
              items: const [
                DropdownMenuItem(value: 'month', child: Text('Per month')),
                DropdownMenuItem(
                  value: 'course',
                  child: Text('One-time course fee'),
                ),
              ],
              onChanged: (value) => setState(() => period = value ?? 'month'),
            ),
            if (widget.batches.isNotEmpty && selectedBatch != null)
              DropdownButtonFormField<String>(
                initialValue: selectedBatch,
                items: [
                  for (final item in widget.batches)
                    DropdownMenuItem(value: item.$1, child: Text(item.$2)),
                ],
                onChanged: (value) => setState(() => batchId = value),
                decoration: const InputDecoration(labelText: 'Batch'),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: name.text.trim().isEmpty
              ? null
              : () {
                  final match = widget.batches.where(
                    (item) => item.$1 == selectedBatch,
                  );
                  Navigator.pop(
                    context,
                    _StudentDraft(
                      name: name.text.trim(),
                      mcId: mcId.text.trim(),
                      fee: int.tryParse(fee.text.trim()) ?? 0,
                      period: period == 'course' ? 'course' : 'month',
                      batchId: selectedBatch ?? '',
                      teacherUid: match.isEmpty ? '' : match.first.$3,
                    ),
                  );
                },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _StudentTile extends StatelessWidget {
  const _StudentTile({required this.academyId, required this.doc});
  final String academyId;
  final QueryDocumentSnapshot<Map<String, dynamic>> doc;

  @override
  Widget build(BuildContext context) {
    final data = doc.data();
    final total = feeTotal(
      unitAmount: (data['unitAmount'] as num?)?.toInt() ?? 0,
      feePeriod: (data['feePeriod'] ?? 'month').toString(),
      months: (data['monthsBilled'] as num?)?.toInt() ?? 1,
    );
    final paid = (data['amountPaid'] as num?)?.toInt() ?? 0;
    final pending = feePending(total: total, paid: paid);
    final status = (data['status'] ?? 'active').toString();
    final approved = status == 'active' || status == 'approved';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text((data['name'] ?? 'Student').toString()),
          subtitle: Text(
            '${approved ? 'Enrolled' : 'Waiting for approval'} · Total ₹$total · Paid ₹$paid · Pending ₹$pending',
          ),
        ),
        Wrap(
          spacing: 4,
          children: [
            if (!approved)
              TextButton(
                onPressed: () => approveAcademyLearner(context, doc.reference),
                child: const Text('Approve'),
              ),
            TextButton(
              onPressed: () async {
                final next = paid + (pending > 0 ? pending : 0);
                try {
                  await doc.reference.update({
                    'amountPaid': next == paid ? paid + 1 : next,
                  });
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Could not update the fee. Check your connection and try again.',
                        ),
                      ),
                    );
                  }
                }
              },
              child: const Text('Mark paid'),
            ),
            IconButton(
              tooltip: 'Remove learner',
              icon: const Icon(Icons.person_remove_outlined),
              onPressed: () => removeAcademyLearner(context, doc.reference),
            ),
          ],
        ),
      ],
    );
  }
}

Future<void> approveAcademyLearner(
  BuildContext context,
  DocumentReference<Map<String, dynamic>> learner,
) async {
  try {
    await learner.update({'status': 'active'});
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not approve the learner. Check your connection and try again.',
          ),
        ),
      );
    }
  }
}

Future<void> removeAcademyLearner(
  BuildContext context,
  DocumentReference<Map<String, dynamic>> learner,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: const Text('Remove learner?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: const Text('Remove'),
        ),
      ],
    ),
  );
  if (confirmed != true) return;
  try {
    await learner.delete();
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not remove learner: $error')),
      );
    }
  }
}

class _BranchLearnerBoard extends StatelessWidget {
  const _BranchLearnerBoard({required this.academyId});

  final String academyId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: firestore
          .collection('academies')
          .doc(academyId)
          .collection('branches')
          .snapshots(),
      builder: (context, snapshot) {
        final branches = snapshot.data?.docs ?? [];
        if (branches.isEmpty) {
          return const ListTile(
            title: Text('No branches yet'),
            subtitle: Text('Branch classes and their learners show up here.'),
          );
        }
        return Column(
          children: [
            for (final branch in branches)
              _BranchClassLearners(
                academyId: academyId,
                branchId: branch.id,
                branchName: (branch.data()['name'] ?? 'Branch').toString(),
              ),
          ],
        );
      },
    );
  }
}

class _BranchClassLearners extends StatelessWidget {
  const _BranchClassLearners({
    required this.academyId,
    required this.branchId,
    required this.branchName,
  });

  final String academyId;
  final String branchId;
  final String branchName;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: firestore
          .collection('academies')
          .doc(academyId)
          .collection('branches')
          .doc(branchId)
          .collection('classes')
          .snapshots(),
      builder: (context, snapshot) {
        final classes = snapshot.data?.docs ?? [];
        if (classes.isEmpty) {
          return ListTile(
            title: Text(branchName),
            subtitle: const Text('No classes yet · Ongoing'),
          );
        }
        return Column(
          children: [
            for (final course in classes)
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: course.reference.collection('learners').snapshots(),
                builder: (context, learners) {
                  final people = learners.data?.docs ?? [];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListTile(
                        title: Text(
                          '$branchName · ${(course.data()['name'] ?? 'Class').toString()}',
                        ),
                        subtitle: const Text('Ongoing'),
                      ),
                      if (people.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(left: 16, bottom: 8),
                          child: Text('No learners enrolled.'),
                        ),
                      for (final person in people)
                        ListTile(
                          title: Text(
                            (person.data()['name'] ?? 'Learner').toString(),
                          ),
                          subtitle: Text(
                            (person.data()['status'] ?? 'active').toString() ==
                                    'pending'
                                ? 'Waiting for approval'
                                : 'Enrolled',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if ((person.data()['status'] ?? 'active')
                                      .toString() ==
                                  'pending')
                                TextButton(
                                  onPressed: () => approveAcademyLearner(
                                    context,
                                    person.reference,
                                  ),
                                  child: const Text('Approve'),
                                ),
                              IconButton(
                                tooltip: 'Remove learner',
                                icon: const Icon(Icons.person_remove_outlined),
                                onPressed: () => removeAcademyLearner(
                                  context,
                                  person.reference,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
          ],
        );
      },
    );
  }
}

class _SummaryTab extends StatelessWidget {
  const _SummaryTab({required this.academyId});
  final String academyId;

  @override
  Widget build(BuildContext context) {
    final root = firestore.collection('academies').doc(academyId);
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: root.collection('students').snapshots(),
      builder: (context, students) =>
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: root.collection('salaries').snapshots(),
            builder: (context, salaries) {
              var feeDue = 0, feePaid = 0;
              for (final doc in students.data?.docs ?? const []) {
                final data = doc.data();
                final total = feeTotal(
                  unitAmount: (data['unitAmount'] as num?)?.toInt() ?? 0,
                  feePeriod: (data['feePeriod'] ?? 'month').toString(),
                  months: (data['monthsBilled'] as num?)?.toInt() ?? 1,
                );
                feeDue += total;
                feePaid += (data['amountPaid'] as num?)?.toInt() ?? 0;
              }
              var salaryDue = 0, salaryPaid = 0;
              for (final doc in salaries.data?.docs ?? const []) {
                salaryDue += (doc.data()['total'] as num?)?.toInt() ?? 0;
                salaryPaid += (doc.data()['paid'] as num?)?.toInt() ?? 0;
              }
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _MoneyCard(
                    title: 'Student fees',
                    total: feeDue,
                    paid: feePaid,
                  ),
                  _MoneyCard(
                    title: 'Teacher salaries',
                    total: salaryDue,
                    paid: salaryPaid,
                  ),
                ],
              );
            },
          ),
    );
  }
}

class _MoneyCard extends StatelessWidget {
  const _MoneyCard({
    required this.title,
    required this.total,
    required this.paid,
  });
  final String title;
  final int total;
  final int paid;

  @override
  Widget build(BuildContext context) {
    final pending = feePending(total: total, paid: paid);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: appCardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          Text('Total ₹$total'),
          Text('Paid ₹$paid'),
          Text('Pending ₹$pending'),
        ],
      ),
    );
  }
}

class TeacherAcademyView extends StatelessWidget {
  const TeacherAcademyView({
    super.key,
    required this.academyId,
    required this.name,
  });
  final String academyId;
  final String name;

  @override
  Widget build(BuildContext context) {
    final uid = () {
      try {
        return FirebaseAuth.instance.currentUser?.uid ?? '';
      } catch (_) {
        return '';
      }
    }();
    final batches = firestore
        .collection('academies')
        .doc(academyId)
        .collection('batches')
        .where('teacherUid', isEqualTo: uid);
    return Scaffold(
      appBar: AppBar(title: Text(name)),
      bottomNavigationBar: const AppFooter(),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => TeacherCheckInPage(academyId: academyId),
              ),
            ),
            icon: const Icon(Icons.login),
            label: const Text('Check in'),
          ),
          const SizedBox(height: 16),
          Text('Your batches', style: Theme.of(context).textTheme.titleLarge),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: batches.snapshots(),
            builder: (context, snapshot) {
              final docs = snapshot.data?.docs ?? [];
              if (docs.isEmpty) return const Text('No batches assigned yet.');
              return Column(
                children: [
                  for (final doc in docs)
                    ListTile(
                      title: Text((doc.data()['name'] ?? 'Batch').toString()),
                      subtitle: Text((doc.data()['schedule'] ?? '').toString()),
                      trailing: Wrap(
                        spacing: 4,
                        children: [
                          TextButton(
                            onPressed: () => _attendance(context, doc.id),
                            child: const Text('Attendance'),
                          ),
                          TextButton(
                            onPressed: () => _announce(context, doc.id),
                            child: const Text('Announce'),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => leaveAcademy(context, academyId),
            icon: const Icon(Icons.logout),
            label: const Text('Leave academy'),
          ),
          const SizedBox(height: 16),
          Text('Salary', style: Theme.of(context).textTheme.titleLarge),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: firestore
                .collection('academies')
                .doc(academyId)
                .collection('salaries')
                .where('teacherUid', isEqualTo: uid)
                .snapshots(),
            builder: (context, snapshot) {
              final docs = snapshot.data?.docs ?? [];
              if (docs.isEmpty) return const Text('No salary record yet.');
              return Column(
                children: [
                  for (final doc in docs)
                    _MoneyCard(
                      title: (doc.data()['month'] ?? '').toString(),
                      total: (doc.data()['total'] as num?)?.toInt() ?? 0,
                      paid: (doc.data()['paid'] as num?)?.toInt() ?? 0,
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _attendance(BuildContext context, String batchId) async {
    final students = await firestore
        .collection('academies')
        .doc(academyId)
        .collection('students')
        .where('batchId', isEqualTo: batchId)
        .get();
    if (!context.mounted) return;
    final marks = <String, String>{
      for (final doc in students.docs) doc.id: 'present',
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Attendance'),
        content: StatefulBuilder(
          builder: (context, setLocal) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Your location is recorded when you mark attendance for this physical batch.',
              ),
              for (final doc in students.docs)
                SwitchListTile(
                  title: Text((doc.data()['name'] ?? doc.id).toString()),
                  value: marks[doc.id] != 'absent',
                  onChanged: (value) => setLocal(
                    () => marks[doc.id] = value ? 'present' : 'absent',
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final today = DateTime.now();
    final date =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final academy = await firestore
        .collection('academies')
        .doc(academyId)
        .get();
    final info = academy.data() ?? const <String, dynamic>{};
    await firestore
        .collection('academies')
        .doc(academyId)
        .collection('attendance')
        .doc('${batchId}_$date')
        .set({
          'batchId': batchId,
          'date': date,
          'marks': marks,
          'authorId': uid,
          'teacherUid': uid,
        });
    await saveAcademyAttendancePlace(
      academyId: academyId,
      batchId: batchId,
      date: date,
      placeLat: (info['lat'] as num?)?.toDouble(),
      placeLng: (info['lng'] as num?)?.toDouble(),
      placeAddress: (info['address'] ?? '').toString(),
    );
  }

  Future<void> _announce(BuildContext context, String batchId) async {
    final title = TextEditingController();
    final body = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Announcement'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: title,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            TextField(
              controller: body,
              decoration: const InputDecoration(labelText: 'Message'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    if (ok == true && title.text.trim().isNotEmpty) {
      final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
      await firestore
          .collection('academies')
          .doc(academyId)
          .collection('announcements')
          .add({
            'batchId': batchId,
            'title': title.text.trim(),
            'body': body.text.trim(),
            'authorId': uid,
            'teacherUid': uid,
            'createdAt': DateTime.now().toUtc().toIso8601String(),
          });
    }
    title.dispose();
    body.dispose();
  }
}

class AcademyInvitesSection extends StatefulWidget {
  const AcademyInvitesSection({super.key});

  @override
  State<AcademyInvitesSection> createState() => _AcademyInvitesSectionState();
}

class _AcademyInvitesSectionState extends State<AcademyInvitesSection> {
  String email = '';
  String mcId = '';
  String phone = '';

  @override
  void initState() {
    super.initState();
    _loadKeys();
  }

  Future<void> _loadKeys() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) return;
    email = (user.email ?? '').trim().toLowerCase();
    try {
      final data = (await firestore.collection('profiles').doc(user.uid).get())
          .data();
      mcId = (data?['mcId'] ?? '').toString().trim();
      phone = (data?['phoneNumber'] ?? '').toString().trim();
    } catch (_) {}
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (email.isNotEmpty)
          _InviteInbox(
            stream: firestore
                .collection('academyInvitesByEmail')
                .doc(email)
                .collection('items')
                .snapshots(),
          ),
        if (mcId.isNotEmpty)
          _InviteInbox(
            stream: firestore
                .collection('academyInvitesByMc')
                .doc(mcId)
                .collection('items')
                .snapshots(),
          ),
        if (phone.isNotEmpty)
          _InviteInbox(
            stream: firestore
                .collection('academyInvitesByPhone')
                .doc(phone)
                .collection('items')
                .snapshots(),
          ),
        BranchInvitesSection(email: email, mcId: mcId),
        AcademyOwnerInvitesSection(email: email),
      ],
    );
  }
}

class _InviteInbox extends StatelessWidget {
  const _InviteInbox({required this.stream});

  final Stream<QuerySnapshot<Map<String, dynamic>>> stream;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        final invited = (snapshot.data?.docs ?? [])
            .where((doc) => doc.data()['status'] == 'invited')
            .toList();
        final teaching = (snapshot.data?.docs ?? [])
            .where((doc) => doc.data()['status'] == 'accepted')
            .toList();
        if (invited.isEmpty && teaching.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (invited.isNotEmpty)
              Text(
                'Academy invites',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            for (final doc in invited)
              ListTile(
                title: Text(
                  (doc.data()['academyName'] ?? 'Academy').toString(),
                ),
                subtitle: const Text('You are invited to teach'),
                trailing: FilledButton(
                  onPressed: () => acceptAcademyInvite(doc),
                  child: const Text('Accept'),
                ),
              ),
            for (final doc in teaching)
              ListTile(
                title: Text(
                  (doc.data()['academyName'] ?? 'Academy').toString(),
                ),
                subtitle: const Text('Teacher view'),
                trailing: TextButton(
                  onPressed: () => openAcademy(
                    context,
                    (doc.data()['academyId'] ?? doc.id).toString(),
                    teacher: true,
                  ),
                  child: const Text('Open'),
                ),
              ),
          ],
        );
      },
    );
  }
}

Future<void> acceptAcademyInvite(
  DocumentSnapshot<Map<String, dynamic>> invite,
) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return;
  final data = invite.data() ?? {};
  final academyId = (data['academyId'] ?? invite.id).toString();
  var mcId = '';
  try {
    mcId = await ensureMemberId(user);
  } catch (_) {}
  await invite.reference.update({'status': 'accepted', 'teacherUid': user.uid});
  await firestore
      .collection('academies')
      .doc(academyId)
      .collection('teachers')
      .doc(user.uid)
      .set({
        'userId': user.uid,
        'name': (data['teacherName'] ?? user.displayName ?? 'Teacher')
            .toString(),
        'salaryAmount': (data['salaryAmount'] as num?)?.toInt() ?? 0,
        'status': 'active',
        'mcId': mcId,
        'email': user.email ?? '',
      });
}

Future<String> createAcademyForListing({
  required String listingId,
  required String name,
  required String address,
  required String ownerId,
  String? imageRef,
  String? thumbRef,
}) async {
  final ref = firestore.collection('academies').doc();
  await ref.set({
    'name': name,
    'address': address,
    'ownerId': ownerId,
    'listingId': listingId,
    if (imageRef != null && imageRef.isNotEmpty) 'image_ref': imageRef,
    if (thumbRef != null && thumbRef.isNotEmpty) 'thumb_ref': thumbRef,
    'createdAt': FieldValue.serverTimestamp(),
  });
  await firestore.collection('listings').doc(listingId).set({
    'is_academy': true,
    'academyId': ref.id,
  }, SetOptions(merge: true));
  return ref.id;
}

/// Opens the right academy screen for the signed-in person.
void openAcademy(
  BuildContext context,
  String academyId, {
  bool teacher = false,
}) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => AcademyPage(academyId: academyId, teacherOnly: teacher),
    ),
  );
}

/// Keeps the fee helpers referenced the same way as class fees.
int studentFeePending(Map<String, dynamic> data) {
  final total = feeTotal(
    unitAmount: (data['unitAmount'] as num?)?.toInt() ?? 0,
    feePeriod: (data['feePeriod'] ?? 'month').toString(),
    months: (data['monthsBilled'] as num?)?.toInt() ?? 1,
  );
  return feePending(
    total: total,
    paid: (data['amountPaid'] as num?)?.toInt() ?? 0,
  );
}

// FeeLine is the class-roster model these academy totals mirror.
typedef AcademyFee = FeeLine;
