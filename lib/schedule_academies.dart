import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'academy.dart';
import 'academy_staff.dart';
import 'app_theme.dart';
import 'firestore_database.dart';

class AcademyMembership {
  const AcademyMembership({
    required this.id,
    required this.role,
    this.name = '',
  });

  final String id;
  final String role;
  final String name;
}

class AcademySchedulePreview {
  const AcademySchedulePreview({
    required this.name,
    required this.role,
    this.place = '',
    this.branches = const [],
  });

  final String name;
  final String role;
  final String place;
  final List<ScheduleBranchLine> branches;
}

class ScheduleBranchLine {
  const ScheduleBranchLine({required this.name, this.classes = const []});

  final String name;
  final List<String> classes;
}

/// Owner wins over teacher, and teacher wins over learner, when the same
/// academy shows up from more than one membership.
List<AcademyMembership> mergeAcademyMemberships({
  required Map<String, String> owned,
  required Set<String> teaching,
  required Set<String> learning,
}) {
  final ids = {...owned.keys, ...teaching, ...learning};
  final merged = [
    for (final id in ids)
      AcademyMembership(
        id: id,
        name: owned[id] ?? '',
        role: owned.containsKey(id)
            ? 'owner'
            : teaching.contains(id)
            ? 'teacher'
            : 'learner',
      ),
  ];
  merged.sort((a, b) {
    final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    if (byName != 0) return byName;
    return a.id.compareTo(b.id);
  });
  return merged;
}

/// Live academies for the signed-in person: ones they own, teach, or learn in
/// when the membership document stores their user id.
class AcademyScheduleSection extends StatefulWidget {
  const AcademyScheduleSection({super.key, required this.uid});

  final String uid;

  @override
  State<AcademyScheduleSection> createState() => _AcademyScheduleSectionState();
}

class _AcademyScheduleSectionState extends State<AcademyScheduleSection> {
  final ownedNames = <String, String>{};
  final coOwnerIds = <String>{};
  final teacherIds = <String>{};
  final memberIds = <String>{};
  final learning = <String>{};
  final subscriptions =
      <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[];
  String? error;

  @override
  void initState() {
    super.initState();
    _listen(
      firestore
          .collection('academies')
          .where('ownerId', isEqualTo: widget.uid)
          .limit(20)
          .snapshots(),
      (snap) {
        ownedNames
          ..clear()
          ..addAll({
            for (final doc in snap.docs)
              doc.id: (doc.data()['name'] ?? '').toString(),
          });
        error = null;
      },
      reportError: true,
    );
    _listen(
      firestore
          .collectionGroup('owners')
          .where('userId', isEqualTo: widget.uid)
          .limit(20)
          .snapshots(),
      (snap) {
        coOwnerIds
          ..clear()
          ..addAll(_academyIds(snap));
      },
    );
    _listen(
      firestore
          .collectionGroup('teachers')
          .where('userId', isEqualTo: widget.uid)
          .limit(20)
          .snapshots(),
      (snap) {
        teacherIds
          ..clear()
          ..addAll(_academyIds(snap));
      },
    );
    _listen(
      firestore
          .collectionGroup('members')
          .where('userId', isEqualTo: widget.uid)
          .limit(20)
          .snapshots(),
      (snap) {
        memberIds
          ..clear()
          ..addAll(_academyIds(snap));
      },
    );
    _listen(
      firestore
          .collectionGroup('students')
          .where('userId', isEqualTo: widget.uid)
          .limit(20)
          .snapshots(),
      (snap) {
        learning
          ..clear()
          ..addAll(_academyIds(snap));
      },
    );
  }

  /// Keeps academy membership and skips other `members` collections, such as
  /// community responses.
  Set<String> _academyIds(QuerySnapshot<Map<String, dynamic>> snap) {
    final ids = <String>{};
    for (final doc in snap.docs) {
      CollectionReference<Object?>? collection = doc.reference.parent;
      DocumentReference<Object?>? current = doc.reference;
      while (collection != null) {
        if (collection.id == 'academies') {
          final id = current?.id ?? '';
          if (id.isNotEmpty) ids.add(id);
          break;
        }
        current = collection.parent;
        collection = current?.parent;
      }
    }
    return ids;
  }

  void _listen(
    Stream<QuerySnapshot<Map<String, dynamic>>> stream,
    void Function(QuerySnapshot<Map<String, dynamic>> snap) apply, {
    bool reportError = false,
  }) {
    subscriptions.add(
      stream.listen(
        (snap) {
          if (!mounted) return;
          setState(() => apply(snap));
        },
        onError: (Object _) {
          if (!mounted || !reportError) return;
          setState(() {
            error ??=
                'Could not load your academies. Check your connection and try again.';
          });
        },
      ),
    );
  }

  @override
  void dispose() {
    for (final sub in subscriptions) {
      sub.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final memberships = mergeAcademyMemberships(
      owned: {
        ...ownedNames,
        for (final id in coOwnerIds) id: ownedNames[id] ?? '',
      },
      teaching: {...teacherIds, ...memberIds},
      learning: learning,
    );
    if (memberships.isEmpty && error == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Academies', style: Theme.of(context).textTheme.titleLarge),
        if (error != null) Text(error!),
        for (final membership in memberships)
          _LiveAcademyCard(membership: membership),
        const SizedBox(height: 16),
      ],
    );
  }
}

class _LiveAcademyCard extends StatelessWidget {
  const _LiveAcademyCard({required this.membership});

  final AcademyMembership membership;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: firestore.collection('academies').doc(membership.id).snapshots(),
      builder: (context, academy) {
        final data = academy.data?.data();
        final name = (data?['name'] ?? membership.name).toString();
        final place = (data?['address'] ?? data?['city'] ?? '').toString();
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: firestore
              .collection('academies')
              .doc(membership.id)
              .collection('branches')
              .snapshots(),
          builder: (context, branches) => _BranchClassCard(
            academyId: membership.id,
            name: name.isEmpty ? 'Academy' : name,
            place: place,
            role: membership.role,
            branches: branches.data?.docs ?? const [],
          ),
        );
      },
    );
  }
}

class _BranchClassCard extends StatefulWidget {
  const _BranchClassCard({
    required this.academyId,
    required this.name,
    required this.place,
    required this.role,
    required this.branches,
  });

  final String academyId;
  final String name;
  final String place;
  final String role;
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> branches;

  @override
  State<_BranchClassCard> createState() => _BranchClassCardState();
}

class _BranchClassCardState extends State<_BranchClassCard> {
  final classes = <String, List<String>>{};
  final subscriptions =
      <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[];

  @override
  void initState() {
    super.initState();
    _bind();
  }

  @override
  void didUpdateWidget(_BranchClassCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.branches.map((doc) => doc.id).join(',');
    final after = widget.branches.map((doc) => doc.id).join(',');
    if (before != after) _bind();
  }

  void _bind() {
    for (final sub in subscriptions) {
      sub.cancel();
    }
    subscriptions.clear();
    final known = widget.branches.map((doc) => doc.id).toSet();
    classes.removeWhere((id, _) => !known.contains(id));
    for (final branch in widget.branches) {
      subscriptions.add(
        branch.reference.collection('classes').snapshots().listen(
          (snap) {
            if (!mounted) return;
            setState(() {
              classes[branch.id] = [
                for (final doc in snap.docs)
                  (doc.data()['name'] ?? 'Class').toString(),
              ];
            });
          },
          onError: (_) {},
        ),
      );
    }
  }

  @override
  void dispose() {
    for (final sub in subscriptions) {
      sub.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final owner = widget.role == 'owner';
    return AcademyScheduleCard(
      name: widget.name,
      place: widget.place,
      role: widget.role,
      branches: [
        for (final branch in widget.branches)
          ScheduleBranchLine(
            name: (branch.data()['name'] ?? 'Branch').toString(),
            classes: classes[branch.id] ?? const [],
          ),
      ],
      onAddBranch: owner
          ? () => openBranchEditor(context, academyId: widget.academyId)
          : null,
      onTeachers: owner ? () => _open(context, 1) : null,
      onLearners: owner ? () => _open(context, 3) : null,
    );
  }

  void _open(BuildContext context, int tab) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AcademyPage(
          academyId: widget.academyId,
          initialTab: tab,
        ),
      ),
    );
  }
}

class AcademyScheduleCard extends StatelessWidget {
  const AcademyScheduleCard({
    super.key,
    required this.name,
    required this.role,
    this.place = '',
    this.branches = const [],
    this.onAddBranch,
    this.onTeachers,
    this.onLearners,
  });

  final String name;
  final String role;
  final String place;
  final List<ScheduleBranchLine> branches;
  final VoidCallback? onAddBranch;
  final VoidCallback? onTeachers;
  final VoidCallback? onLearners;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final owner = role == 'owner';
    final roleLabel = owner
        ? 'Owner'
        : role == 'teacher'
        ? 'Teacher'
        : 'Learner';
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.physicalWell,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name, style: text.titleMedium),
          const SizedBox(height: 4),
          Text(
            [
              roleLabel,
              if (!owner) 'View only',
              if (place.isNotEmpty) place,
            ].join(' · '),
            style: text.bodySmall?.copyWith(color: colors.muted),
          ),
          const SizedBox(height: 8),
          if (branches.isEmpty)
            Text('No branches yet', style: text.bodyMedium)
          else
            for (final branch in branches) ...[
              Text(branch.name, style: text.titleSmall),
              if (branch.classes.isEmpty)
                Text('No classes yet · Ongoing', style: text.bodySmall)
              else
                for (final title in branch.classes)
                  Text('$title · Ongoing', style: text.bodyMedium),
              const SizedBox(height: 6),
            ],
          if (owner) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: onAddBranch,
                  icon: const Icon(Icons.add_location_alt_outlined),
                  label: const Text('Add branch'),
                ),
                OutlinedButton(
                  onPressed: onTeachers,
                  child: const Text('Teachers'),
                ),
                OutlinedButton(
                  onPressed: onLearners,
                  child: const Text('Learners'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
