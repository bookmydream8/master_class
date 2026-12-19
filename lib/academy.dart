import 'app_icons.dart';
import 'app_surfaces.dart';
import 'academy_management_actions.dart';
import 'academy_export.dart';
import 'academy_fees.dart';
import 'academy_people_table.dart';
import 'branch_support_staff.dart';
import 'branch_invitations.dart';
import 'academy_people_summary.dart';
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
import 'roster_pages.dart';
import 'academy_staff.dart';
import 'academy_broadcast.dart';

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
              imageRef: (data?['image_ref'] ?? data?['thumb_ref'] ?? '')
                  .toString(),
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
                    imageRef: (data?['image_ref'] ?? data?['thumb_ref'] ?? '')
                        .toString(),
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
    this.imageRef = '',
    this.startOnBranches = false,
    this.initialTab = 0,
  });

  final String academyId;
  final String name;
  final String founderId;
  final String imageRef;
  final bool startOnBranches;
  final int initialTab;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const AppFooter(),
      appBar: AppPageBar(
        title: Text(name),
        actions: [
          TextButton(
            onPressed: () async {
              final id = await createIndependentAcademy(context);
              if (id != null && context.mounted) {
                await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => AcademyPage(academyId: id)),
                );
              }
            },
            child: const AppActionLabel(
              icon: AppIcons.academy,
              label: 'Create new academy',
            ),
          ),
        ],
      ),
      body: _AcademyOutline(
        key: ValueKey('$academyId-$startOnBranches-$initialTab'),
        academyId: academyId,
        name: name,
        founderId: founderId,
        imageRef: imageRef,
      ),
    );
  }
}

class AcademyBranchManagementPage extends StatelessWidget {
  const AcademyBranchManagementPage({
    super.key,
    required this.academyId,
    required this.branchId,
    required this.branchName,
  });
  final String academyId;
  final String branchId;
  final String branchName;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppPageBar(title: Text(branchName)),
    body: _AcademyOutline(
      academyId: academyId,
      name: '',
      founderId: '',
      imageRef: '',
      branchFilter: branchId,
    ),
  );
}

class _AcademyOutline extends StatelessWidget {
  const _AcademyOutline({
    super.key,
    required this.academyId,
    required this.name,
    required this.founderId,
    required this.imageRef,
    this.branchFilter,
  });

  final String academyId;
  final String name;
  final String founderId;
  final String imageRef;
  final String? branchFilter;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final tools = _TeachersTab(academyId: academyId);
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: firestore
          .collection('academies')
          .doc(academyId)
          .collection('branches')
          .snapshots(),
      builder: (context, branchSnap) {
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: firestore
              .collection('academies')
              .doc(academyId)
              .collection('teachers')
              .snapshots(),
          builder: (context, teacherSnap) {
            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: firestore
                  .collection('academies')
                  .doc(academyId)
                  .collection('teacherRows')
                  .snapshots(),
              builder: (context, savedTeachers) {
                return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: firestore
                      .collection('academies')
                      .doc(academyId)
                      .collection('students')
                      .snapshots(),
                  builder: (context, studentSnap) {
                    final branches = branchSnap.data?.docs ?? [];
                    final primary =
                        teacherSnap.data?.docs ??
                        <QueryDocumentSnapshot<Map<String, dynamic>>>[];
                    final knownIds = {
                      for (final doc in primary) doc.id,
                      for (final doc in primary)
                        (doc.data()['userId'] ?? '').toString(),
                    }..remove('');
                    final knownCodes = {
                      for (final doc in primary)
                        (doc.data()['mcId'] ?? '').toString(),
                    }..remove('');
                    final teachers = [
                      ...primary,
                      for (final row
                          in savedTeachers.data?.docs ??
                              <QueryDocumentSnapshot<Map<String, dynamic>>>[])
                        if (!knownIds.contains(row.id) &&
                            !knownIds.contains(
                              (row.data()['userId'] ?? '').toString(),
                            ) &&
                            !knownCodes.contains(
                              (row.data()['mcId'] ?? '').toString(),
                            ))
                          row,
                    ];
                    final students = studentSnap.data?.docs ?? [];
                    final branchIds = branches.map((doc) => doc.id).toSet();
                    String branchFor(Map<String, dynamic> data) {
                      final id = (data['branchId'] ?? '').toString();
                      if (branchIds.contains(id)) return id;
                      final name = (data['branchName'] ?? id).toString();
                      final matches = branches
                          .where((branch) => branch.data()['name'] == name)
                          .toList();
                      return name.isNotEmpty && matches.length == 1
                          ? matches.first.id
                          : '';
                    }

                    bool assigned(Map<String, dynamic> data) =>
                        branchFor(data).isNotEmpty;
                    final looseTeachers = teachers
                        .where((doc) => !assigned(doc.data()))
                        .toList();
                    final looseStudents = students
                        .where((doc) => !assigned(doc.data()))
                        .toList();
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                      children: [
                        if (branchFilter == null) ...[
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 28,
                                backgroundColor: colors.accentSoft,
                                child: Text(
                                  name.isEmpty
                                      ? 'A'
                                      : name.characters.first.toUpperCase(),
                                  style: text.titleLarge?.copyWith(
                                    color: colors.onAccentSoft,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(name, style: text.headlineSmall),
                              ),
                            ],
                          ),
                          if (imageRef.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                'Photo saved',
                                style: text.bodySmall?.copyWith(
                                  color: colors.muted,
                                ),
                              ),
                            ),
                          const SizedBox(height: 8),
                          _AcademySwitcher(currentId: academyId),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilledButton.icon(
                                onPressed: () => openBranchEditor(
                                  context,
                                  academyId: academyId,
                                ),
                                icon: const Icon(AppIcons.addBranch),
                                label: const Text('Add branch'),
                              ),
                              OutlinedButton(
                                onPressed: () => tools._table(context),
                                child: const AppActionLabel(
                                  icon: AppIcons.table,
                                  label: 'Teacher table',
                                ),
                              ),
                              AcademyExportButton(academyId: academyId),
                              OutlinedButton(
                                onPressed: () => tools._magic(context),
                                child: const Text('Magic create'),
                              ),
                              OutlinedButton(
                                onPressed: () => openAcademyLearnersTable(
                                  context,
                                  academyId,
                                ),
                                child: const AppActionLabel(
                                  icon: AppIcons.learners,
                                  label: 'Learners table',
                                ),
                              ),
                              OutlinedButton(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        _BatchesTab(academyId: academyId),
                                  ),
                                ),
                                child: const AppActionLabel(
                                  icon: AppIcons.batches,
                                  label: 'Batches',
                                ),
                              ),
                              OutlinedButton(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => AcademySummaryPage(
                                      academyId: academyId,
                                    ),
                                  ),
                                ),
                                child: const AppActionLabel(
                                  icon: AppIcons.summary,
                                  label: 'Summary',
                                ),
                              ),
                              OutlinedButton(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => Scaffold(
                                      appBar: AppPageBar(
                                        title: const Text('Attendance'),
                                      ),
                                      body: AcademyAttendancePlaces(
                                        academyId: academyId,
                                      ),
                                    ),
                                  ),
                                ),
                                child: const AppActionLabel(
                                  icon: AppIcons.attendance,
                                  label: 'Attendance',
                                ),
                              ),
                              IconButton(
                                tooltip: 'Broadcast',
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => AcademyBroadcastPage(
                                      academyId: academyId,
                                      academyName: name,
                                      owner: true,
                                    ),
                                  ),
                                ),
                                icon: const Icon(AppIcons.broadcast),
                              ),
                              IconButton(
                                tooltip: 'Owners',
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => AcademyOwnersPage(
                                      academyId: academyId,
                                      academyName: name,
                                      founderId: founderId,
                                    ),
                                  ),
                                ),
                                icon: const Icon(AppIcons.admin),
                              ),
                              IconButton(
                                tooltip: 'Photo',
                                onPressed: () =>
                                    editAcademyPhoto(context, academyId),
                                icon: const Icon(AppIcons.camera),
                              ),
                              OutlinedButton.icon(
                                onPressed: () =>
                                    updateAcademy(context, academyId, name),
                                icon: const Icon(AppIcons.edit),
                                label: const Text('Update academy'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _PendingTeacherInvites(academyId: academyId),
                        ],
                        if (branchFilter != null &&
                            branches.every(
                              (branch) => branch.id != branchFilter,
                            ))
                          const Text('This branch is no longer available.'),
                        if (branchFilter == null &&
                            branches.isEmpty &&
                            looseTeachers.isEmpty &&
                            looseStudents.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Text(
                              'No branches yet. Add a branch to organise teachers and learners.',
                            ),
                          ),
                        if (branchFilter == null &&
                            (looseTeachers.isNotEmpty ||
                                looseStudents.isNotEmpty))
                          _PeopleTile(
                            title: 'Unassigned',
                            teachers: looseTeachers,
                            students: looseStudents,
                            academyId: academyId,
                            tools: tools,
                          ),
                        for (final branch in branches.where(
                          (branch) =>
                              branchFilter == null || branch.id == branchFilter,
                        ))
                          _PeopleTile(
                            initiallyExpanded: branchFilter != null,
                            title: (branch.data()['name'] ?? 'Branch')
                                .toString(),
                            subtitle: [
                              (branch.data()['city'] ?? '').toString(),
                              (branch.data()['address'] ?? '').toString(),
                            ].where((part) => part.isNotEmpty).join(' · '),
                            teachers: teachers
                                .where(
                                  (doc) => branchFor(doc.data()) == branch.id,
                                )
                                .toList(),
                            students: students
                                .where(
                                  (doc) => branchFor(doc.data()) == branch.id,
                                )
                                .toList(),
                            academyId: academyId,
                            branchId: branch.id,
                            branchName: (branch.data()['name'] ?? 'Branch')
                                .toString(),
                            tools: tools,
                          ),
                      ],
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}

class _AcademySwitcher extends StatelessWidget {
  const _AcademySwitcher({required this.currentId});

  final String currentId;

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const SizedBox.shrink();
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: firestore
          .collection('academies')
          .where('ownerId', isEqualTo: user.uid)
          .limit(20)
          .snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        if (docs.length < 2) return const SizedBox.shrink();
        return Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () async {
              final choice = await showDialog<String>(
                context: context,
                builder: (dialog) => SimpleDialog(
                  title: const Text('Your academies'),
                  children: [
                    for (final doc in docs)
                      SimpleDialogOption(
                        onPressed: () => Navigator.pop(dialog, doc.id),
                        child: Text(
                          (doc.data()['name'] ?? 'Academy').toString(),
                        ),
                      ),
                    SimpleDialogOption(
                      onPressed: () =>
                          Navigator.pop(dialog, '__create_academy__'),
                      child: const AppActionLabel(
                        icon: AppIcons.academy,
                        label: 'Create new academy',
                      ),
                    ),
                  ],
                ),
              );
              if (choice == null || !context.mounted || choice == currentId) {
                return;
              }
              if (choice == '__create_academy__') {
                final id = await createIndependentAcademy(context);
                if (id != null && context.mounted) {
                  await Navigator.of(context).pushReplacement(
                    MaterialPageRoute(
                      builder: (_) => AcademyPage(academyId: id),
                    ),
                  );
                }
                return;
              }
              await Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => AcademyPage(academyId: choice),
                ),
              );
            },
            icon: const Icon(Icons.swap_horiz),
            label: const Text('Switch academy'),
          ),
        );
      },
    );
  }
}

class _PeopleTile extends StatelessWidget {
  const _PeopleTile({
    required this.title,
    required this.teachers,
    required this.students,
    required this.academyId,
    required this.tools,
    this.subtitle = '',
    this.branchId = '',
    this.branchName = '',
    this.initiallyExpanded = false,
  });
  final String title, subtitle, academyId, branchId, branchName;
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> teachers, students;
  final _TeachersTab tools;
  final bool initiallyExpanded;

  Future<QueryDocumentSnapshot<Map<String, dynamic>>?> _select(
    BuildContext context,
    bool teacher,
  ) => showDialog<QueryDocumentSnapshot<Map<String, dynamic>>>(
    context: context,
    builder: (dialog) => SimpleDialog(
      title: Text(teacher ? 'Select teacher' : 'Select learner'),
      children: [
        for (final person in teacher ? teachers : students)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialog, person),
            child: Text(
              '${person.data()['name'] ?? 'Person'} · ${person.data()['mcId'] ?? person.id}',
            ),
          ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(dialog),
          child: const Text('Cancel'),
        ),
      ],
    ),
  );

  Future<List<FeeLearner>> _learners() async {
    final people = <FeeLearner>[
      for (final doc in students) (reference: doc.reference, data: doc.data()),
    ];
    if (branchId.isNotEmpty) {
      final classes = await firestore
          .collection('academies')
          .doc(academyId)
          .collection('branches')
          .doc(branchId)
          .collection('classes')
          .get();
      for (final course in classes.docs) {
        final learners = await course.reference.collection('learners').get();
        people.addAll([
          for (final doc in learners.docs)
            (
              reference: doc.reference,
              data: {
                ...doc.data(),
                'branchId': branchId,
                'branchName': branchName,
              },
            ),
        ]);
      }
    }
    return people;
  }

  Future<void> _fees(BuildContext context) async {
    try {
      final learners = await _learners();
      if (context.mounted) {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AcademyMonthlyFeesPage(
              academyId: academyId,
              branchId: branchId,
              branchName: branchName,
              learners: learners,
            ),
          ),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load branch learners.')),
        );
      }
    }
  }

  Future<void> _delete(BuildContext context) async {
    final teacher = await showDialog<bool>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('Delete from branch'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Teacher'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Student / Learner'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (teacher == null || !context.mounted) return;
    try {
      if (!teacher) {
        final people = await _learners();
        if (!context.mounted) return;
        final learner = await showDialog<FeeLearner>(
          context: context,
          builder: (dialog) => SimpleDialog(
            title: const Text('Select learner to delete'),
            children: [
              for (final person in people)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(dialog, person),
                  child: Text(
                    '${person.data['name'] ?? 'Learner'} · ${person.data['mcId'] ?? person.reference.id}',
                  ),
                ),
              SimpleDialogOption(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('Cancel'),
              ),
            ],
          ),
        );
        if (learner != null && context.mounted) {
          await removeAcademyLearner(context, learner.reference);
        }
        return;
      }
      final person = await _select(context, true);
      if (person == null || !context.mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text('Delete ${person.data()['name'] ?? 'teacher'}?'),
          content: const Text(
            'Remove this teacher from the branch roster. Saved salary and attendance records remain.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const AppActionLabel(
                icon: AppIcons.delete,
                label: 'Delete',
              ),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      final root = firestore.collection('academies').doc(academyId);
      final uid = (person.data()['userId'] ?? '').toString();
      final code = (person.data()['mcId'] ?? '').toString();
      final batch = firestore.batch();
      batch.delete(person.reference);
      for (final group in ['teachers', 'teacherRows']) {
        final docs = await root.collection(group).get();
        for (final doc in docs.docs) {
          final same =
              doc.reference.path == person.reference.path ||
              (uid.isNotEmpty &&
                  (doc.id == uid || doc.data()['userId'] == uid)) ||
              (code.isNotEmpty && doc.data()['mcId'] == code);
          if (same &&
              (doc.data()['branchId'] ?? '') ==
                  (person.data()['branchId'] ?? '')) {
            batch.delete(doc.reference);
          }
        }
      }
      if (uid.isNotEmpty && branchId.isNotEmpty) {
        final member = await root
            .collection('branches')
            .doc(branchId)
            .collection('members')
            .doc(uid)
            .get();
        if (member.exists && member.data()?['role'] == 'master') {
          batch.delete(member.reference);
        }
      }
      await batch.commit();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not delete person. Check owner access and try again.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _approve(BuildContext context) async {
    try {
      final people = await _learners();
      if (!context.mounted) return;
      final choice = await showDialog<FeeLearner>(
        context: context,
        builder: (dialog) => SimpleDialog(
          title: const Text('Approve learner'),
          children: [
            for (final person in people.where(
              (person) => ![
                'active',
                'approved',
              ].contains((person.data['status'] ?? 'active').toString()),
            ))
              SimpleDialogOption(
                onPressed: () => Navigator.pop(dialog, person),
                child: Text((person.data['name'] ?? 'Learner').toString()),
              ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Cancel'),
            ),
          ],
        ),
      );
      if (choice != null && context.mounted) {
        await approveAcademyLearner(context, choice.reference);
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not load learners for approval.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final heading = Row(
      children: [
        Expanded(child: Text(title)),
        if (branchId.isNotEmpty)
          PopupMenuButton<String>(
            tooltip: 'Branch options',
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'update', child: Text('Update branch')),
              PopupMenuItem(value: 'delete', child: Text('Delete branch')),
            ],
            onSelected: (action) async {
              if (action == 'delete') {
                await deleteAcademyBranch(context, academyId, branchId);
                return;
              }
              try {
                final doc = await firestore
                    .collection('academies')
                    .doc(academyId)
                    .collection('branches')
                    .doc(branchId)
                    .get();
                if (context.mounted) {
                  await openBranchEditor(
                    context,
                    academyId: academyId,
                    branchId: branchId,
                    initial: branchDraftFrom(doc.data()),
                  );
                }
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Could not load branch.')),
                  );
                }
              }
            },
          ),
      ],
    );
    final content = <Widget>[
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (branchId.isNotEmpty) ...[
            OutlinedButton.icon(
              onPressed: () => openBranchInvitations(
                context,
                academyId: academyId,
                branchId: branchId,
                branchName: branchName,
                allowAdmins: true,
              ),
              icon: const Icon(AppIcons.addPerson),
              label: const Text('Invite'),
            ),
            for (final teacher in [true, false])
              FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => RosterPersonPage(
                      academyId: academyId,
                      teachers: teacher,
                      branchId: branchId,
                      branchName: branchName,
                    ),
                  ),
                ),
                icon: Icon(teacher ? AppIcons.addPerson : AppIcons.teacher),
                label: Text(teacher ? 'Add teacher' : 'Add student'),
              ),
            for (final role in branchSupportRoles.keys)
              FilledButton.icon(
                onPressed: () => editBranchSupportStaff(
                  context,
                  academyId: academyId,
                  branchId: branchId,
                  branchName: branchName,
                  role: role,
                ),
                icon: Icon(
                  role == 'supervisor' ? AppIcons.supervisor : AppIcons.helper,
                ),
                label: Text('Add ${branchSupportRoles[role]!.toLowerCase()}'),
              ),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => MagicRosterPage(
                    academyId: academyId,
                    branchId: branchId,
                    branchName: branchName,
                  ),
                ),
              ),
              icon: const Icon(AppIcons.magic),
              label: const Text('Magic create'),
            ),
          ],
          OutlinedButton(
            onPressed: teachers.isEmpty
                ? null
                : () async {
                    final person = await _select(context, true);
                    if (person != null && context.mounted) {
                      await editAcademyTeacher(
                        context,
                        academyId: academyId,
                        teacherId: person.id,
                        tableRow: person.reference.parent.id == 'teacherRows',
                        data: person.data(),
                      );
                    }
                  },
            child: const AppActionLabel(
              icon: AppIcons.edit,
              label: 'Update teacher',
            ),
          ),
          OutlinedButton(
            onPressed: teachers.isEmpty
                ? null
                : () async {
                    final person = await _select(context, true);
                    if (person != null && context.mounted) {
                      await tools._paySalary(context, person.id, person.data());
                    }
                  },
            child: const AppActionLabel(
              icon: AppIcons.salary,
              label: 'Pay salary',
            ),
          ),
          OutlinedButton(
            onPressed: students.isEmpty
                ? null
                : () async {
                    final person = await _select(context, false);
                    if (person != null && context.mounted) {
                      await editAcademyStudent(
                        context,
                        academyId: academyId,
                        studentId: person.id,
                        data: person.data(),
                      );
                    }
                  },
            child: const AppActionLabel(
              icon: AppIcons.edit,
              label: 'Update learner',
            ),
          ),
          OutlinedButton(
            onPressed: () => _approve(context),
            child: const AppActionLabel(
              icon: AppIcons.approve,
              label: 'Approve learner',
            ),
          ),
          OutlinedButton.icon(
            onPressed: () => _fees(context),
            icon: const Icon(AppIcons.fees),
            label: const Text('Monthly learner fees'),
          ),
          OutlinedButton.icon(
            onPressed: () => _delete(context),
            icon: const Icon(AppIcons.removePerson),
            label: const Text('Delete teacher / learner'),
          ),
        ],
      ),
      const SizedBox(height: 12),
      const Align(
        alignment: Alignment.centerLeft,
        child: Text(
          'Teachers table',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      AcademyPeopleTable(
        teachers: true,
        rows: [
          for (final doc in teachers)
            {...doc.data(), if (branchId.isNotEmpty) 'branchName': branchName},
        ],
      ),
      if (branchId.isNotEmpty) ...[
        const SizedBox(height: 12),
        BranchSupportStaffSection(
          key: ValueKey('support-staff-$academyId-$branchId'),
          academyId: academyId,
          branchId: branchId,
          branchName: branchName,
          onPay: (id, data) => tools._paySalary(context, id, data),
        ),
      ],
      const SizedBox(height: 12),
      const Align(
        alignment: Alignment.centerLeft,
        child: Text(
          'Learners table',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      AcademyPeopleTable(
        teachers: false,
        rows: [
          for (final doc in students)
            {...doc.data(), if (branchId.isNotEmpty) 'branchName': branchName},
        ],
      ),
      if (branchId.isNotEmpty)
        _BranchClassLearners(
          academyId: academyId,
          branchId: branchId,
          branchName: branchName,
          manage: false,
        ),
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: initiallyExpanded
          ? Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  heading,
                  if (subtitle.isNotEmpty) Text(subtitle),
                  const SizedBox(height: 12),
                  ...content,
                ],
              ),
            )
          : ExpansionTile(
              title: heading,
              subtitle: Text(
                subtitle.isEmpty
                    ? '${teachers.length} teachers · ${students.length} learners'
                    : subtitle,
              ),
              childrenPadding: const EdgeInsets.all(12),
              children: content,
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
                    icon: const Icon(AppIcons.magic),
                    label: const Text('Magic create'),
                  ),
                  OutlinedButton(
                    onPressed: () => _table(context),
                    child: const AppActionLabel(
                      icon: AppIcons.table,
                      label: 'Teacher table',
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AddTeacherPage(academyId: academyId),
                      ),
                    ),
                    icon: const Icon(AppIcons.addPerson),
                    label: const Text('Add teacher'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () =>
                        openAcademyLearnersTable(context, academyId),
                    icon: const Icon(AppIcons.table),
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
                        onPressed: () =>
                            _paySalary(context, doc.id, doc.data()),
                        child: const AppActionLabel(
                          icon: AppIcons.salary,
                          label: 'Pay',
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete teacher',
                        icon: const Icon(AppIcons.removePerson),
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
      final savedUids = {for (final row in rows) row.userId}..remove('');
      final savedCodes = {for (final row in rows) row.mcId}..remove('');
      return [
        ...rows,
        ...existing.where(
          (row) =>
              !savedUids.contains(row.userId) && !savedCodes.contains(row.mcId),
        ),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _magic(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => MagicRosterPage(academyId: academyId)),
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

  Future<void> _removeTeacher(
    BuildContext context,
    DocumentReference<Map<String, dynamic>> teacher,
    String name,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Remove $name?'),
        content: const Text(
          'They will no longer be a teacher at this academy.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const AppActionLabel(
              icon: AppIcons.removePerson,
              label: 'Remove',
            ),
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
          if (teacher['staffRole'] != null) 'staffRole': teacher['staffRole'],
          // Preserve a recorded branch instead of moving historical payments
          // when the teacher is later transferred to another branch.
          'branchId': snap.exists
              ? (snap.data()?['branchId'] ?? '')
              : (teacher['branchId'] ?? ''),
          'branchName': snap.exists
              ? (snap.data()?['branchName'] ?? '')
              : (teacher['branchName'] ?? ''),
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
                title: Text(
                  (doc.data()['teacherName'] ?? 'Teacher').toString(),
                ),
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
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(message)));
                  },
                  child: const AppActionLabel(
                    icon: AppIcons.approve,
                    label: 'Mark accepted',
                  ),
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
              icon: AppIcons.learners,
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
      await firestore
          .collection('academies')
          .doc(academyId)
          .collection('batches')
          .add({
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
  late String? teacherUid = widget.teachers.isEmpty
      ? null
      : widget.teachers.first.$1;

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
          child: const AppActionLabel(icon: AppIcons.save, label: 'Save'),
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
          child: const AppActionLabel(
            icon: AppIcons.removePerson,
            label: 'Remove',
          ),
        ),
      ],
    ),
  );
  if (confirmed != true) return;
  try {
    await learner.delete();
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not remove the learner. Check your connection and try again.',
          ),
        ),
      );
    }
  }
}

class _BranchClassLearners extends StatelessWidget {
  const _BranchClassLearners({
    required this.academyId,
    required this.branchId,
    required this.branchName,
    this.manage = true,
  });

  final String academyId;
  final String branchId;
  final String branchName;
  final bool manage;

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
                  if (!manage) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            (course.data()['name'] ?? 'Class').toString(),
                          ),
                        ),
                        AcademyPeopleTable(
                          teachers: false,
                          rows: [
                            for (final person in people)
                              {
                                ...person.data(),
                                'branchName': branchName,
                                'className': course.data()['name'],
                              },
                          ],
                        ),
                      ],
                    );
                  }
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
                          trailing: manage
                              ? Row(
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
                                        child: const AppActionLabel(
                                          icon: AppIcons.approve,
                                          label: 'Approve',
                                        ),
                                      ),
                                    IconButton(
                                      tooltip: 'Delete learner',
                                      icon: const Icon(AppIcons.removePerson),
                                      onPressed: () => removeAcademyLearner(
                                        context,
                                        person.reference,
                                      ),
                                    ),
                                  ],
                                )
                              : null,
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

class AcademySummaryPage extends StatelessWidget {
  const AcademySummaryPage({super.key, required this.academyId});
  final String academyId;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppPageBar(title: const Text('Academy summary')),
    body: _SummaryTab(academyId: academyId),
  );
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
                final total = studentBilledTotal(data).toInt();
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
                  AcademyBranchCountsPanel(academyId: academyId),
                  _MoneyCard(
                    title: 'Student fees',
                    total: feeDue,
                    paid: feePaid,
                  ),
                  _MoneyCard(
                    title: 'Staff salaries',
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
      appBar: AppPageBar(title: Text(name)),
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
            icon: const Icon(AppIcons.login),
            label: const Text('Check in'),
          ),
          const SizedBox(height: 16),
          Text('Branches', style: Theme.of(context).textTheme.titleLarge),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: firestore
                .collection('academies')
                .doc(academyId)
                .collection('branches')
                .snapshots(),
            builder: (context, snapshot) {
              final docs = snapshot.data?.docs ?? [];
              if (docs.isEmpty) return const Text('No branches yet.');
              return Column(
                children: [
                  for (final doc in docs)
                    ExpansionTile(
                      title: Text((doc.data()['name'] ?? 'Branch').toString()),
                      subtitle: Text(
                        [
                          (doc.data()['city'] ?? '').toString(),
                          'View only',
                        ].where((part) => part.isNotEmpty).join(' · '),
                      ),
                      children: [
                        _BranchClassLearners(
                          academyId: academyId,
                          branchId: doc.id,
                          branchName: (doc.data()['name'] ?? 'Branch')
                              .toString(),
                          manage: false,
                        ),
                      ],
                    ),
                ],
              );
            },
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
                            child: const AppActionLabel(
                              icon: AppIcons.attendance,
                              label: 'Attendance',
                            ),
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
            icon: const Icon(AppIcons.logout),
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
            child: const AppActionLabel(icon: AppIcons.save, label: 'Save'),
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
                  child: const AppActionLabel(
                    icon: AppIcons.approve,
                    label: 'Accept',
                  ),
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
  final total = studentBilledTotal(data).toInt();
  return feePending(
    total: total,
    paid: (data['amountPaid'] as num?)?.toInt() ?? 0,
  );
}

// FeeLine is the class-roster model these academy totals mirror.
typedef AcademyFee = FeeLine;
