import 'app_icons.dart';

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'academy.dart';
import 'academy_management_actions.dart';
import 'academy_branches.dart';
import 'auth_profile.dart' show requireLogin;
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
            error ??= 'Could not load your academies. Check your connection and try again.';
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Academies', style: Theme.of(context).textTheme.titleLarge),
        TextButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('Add new academy'),
          onPressed: () => createAcademyFromSchedule(context),
        ),
        if (memberships.isEmpty && error == null)
          const Text('No academies added yet.'),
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
        if (academy.hasError) {
          return const Text('Could not load academy. Please try again.');
        }
        if (academy.connectionState == ConnectionState.waiting &&
            !academy.hasData) {
          return const LinearProgressIndicator();
        }
        if (data == null) return const SizedBox.shrink();
        return AcademyScheduleCard(
          name: name.isEmpty ? 'Academy' : name,
          place: place,
          onDelete: membership.role == 'owner'
              ? () => deleteAcademyFromSchedule(context, membership.id)
              : null,
          onOpen: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => AcademyPage(academyId: membership.id),
            ),
          ),
        );
      },
    );
  }
}

Future<void> createAcademyFromSchedule(BuildContext context) async {
  if (!await requireLogin(context) || !context.mounted) return;
  final id = await createIndependentAcademy(context);
  if (id != null && context.mounted) {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => AcademyPage(academyId: id)));
  }
}

/// My Schedule links to academy management without loading branch rosters.
class AcademyScheduleCard extends StatelessWidget {
  const AcademyScheduleCard({
    super.key,
    required this.name,
    this.place = '',
    this.onOpen,
    this.onDelete,
  });
  final String name;
  final String place;
  final VoidCallback? onOpen;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const Icon(AppIcons.academy),
    title: Text(name),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onDelete != null)
          IconButton(
            tooltip: 'Delete academy',
            icon: const Icon(AppIcons.delete),
            onPressed: onDelete,
          ),
        const Icon(Icons.chevron_right),
      ],
    ),
    onTap: onOpen,
  );
}
