import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'academy.dart';
import 'app_theme.dart';
import 'auth_profile.dart' show renewOnlineListing, requireLogin;
import 'class_groups.dart';
import 'community_posts.dart';
import 'firestore_database.dart';
import 'madhura_board.dart' show openClass;
import 'madhura_post.dart';
import 'pinned_logo_header.dart';
import 'profile_photo.dart';

class JoinedClassInfo {
  const JoinedClassInfo({
    required this.title,
    required this.master,
    required this.schedule,
    required this.city,
    this.listing = const {},
  });

  final String title;
  final String master;
  final String schedule;
  final String city;
  final Map<String, dynamic> listing;
}

class ClassGroupInfo {
  const ClassGroupInfo({
    required this.id,
    required this.name,
    this.description = '',
    this.color = 'lilac',
    this.classNames = const [],
    this.learners = const [],
  });

  final String id;
  final String name;
  final String description;
  final String color;
  final List<String> classNames;
  final List<RosterPerson> learners;
}

class ManagePreview {
  const ManagePreview.learner(this.joined)
    : groups = const [],
      owned = const [],
      initialView = 'groups';

  const ManagePreview.master({
    required this.groups,
    required this.owned,
    this.initialView = 'groups',
  }) : joined = const [];

  final List<JoinedClassInfo> joined;
  final List<ClassGroupInfo> groups;
  final List<ClassGroupInfo> owned;
  final String initialView;
}

class ManagePostsPage extends StatelessWidget {
  const ManagePostsPage({super.key, this.preview});

  final ManagePreview? preview;

  @override
  Widget build(BuildContext context) {
    if (preview != null) {
      return _ManageScaffold(
        joined: preview!.joined,
        groups: preview!.groups,
        ownedClasses: preview!.owned,
        posts: const [],
        live: false,
        initialView: preview!.initialView,
      );
    }
    final user = signedInOrNull();
    if (user == null || user.isAnonymous) {
      return PinnedLogoPage(
        children: [
          Text('Manage', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          const Text('Sign in to manage your posts.'),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => requireLogin(context),
            child: const Text('Sign in'),
          ),
        ],
      );
    }
    return _LiveManage(uid: user.uid);
  }
}

class _LiveManage extends StatelessWidget {
  const _LiveManage({required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: firestore
          .collection('profiles')
          .doc(uid)
          .collection('joined')
          .limit(40)
          .snapshots(),
      builder: (context, joinedSnap) {
        final joined = [
          for (final doc in joinedSnap.data?.docs ?? [])
            JoinedClassInfo(
              title: (doc.data()['title'] ?? 'Class').toString(),
              master: (doc.data()['masterName'] ?? 'Master').toString(),
              schedule: (doc.data()['schedule'] ?? '').toString(),
              city: (doc.data()['city'] ?? '').toString(),
              listing: {...doc.data(), 'id': doc.id},
            ),
        ];
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: firestore
              .collection('groups')
              .where('ownerId', isEqualTo: uid)
              .limit(20)
              .snapshots(),
          builder: (context, groupSnap) {
            final groups = [
              for (final doc in groupSnap.data?.docs ?? [])
                ClassGroupInfo(
                  id: doc.id,
                  name: (doc.data()['name'] ?? 'Group').toString(),
                  description: (doc.data()['description'] ?? '').toString(),
                  color: (doc.data()['color'] ?? 'lilac').toString(),
                  classNames: [
                    for (final id in (doc.data()['classIds'] as List? ?? []))
                      id.toString(),
                  ],
                ),
            ];
            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: firestore
                  .collection('listings')
                  .where('creatorId', isEqualTo: uid)
                  .limit(40)
                  .snapshots(),
              builder: (context, posts) {
                final docs = posts.data?.docs ?? [];
                return _ManageScaffold(
                  joined: joined,
                  groups: groups,
                  ownedClasses: [
                    for (final doc in docs)
                      if ((doc.data()['listing_kind'] ?? '') != 'class_request')
                        ClassGroupInfo(
                          id: doc.id,
                          name: (doc.data()['title'] ?? 'Class').toString(),
                          description: (doc.data()['creatorName'] ?? 'You')
                              .toString(),
                          classNames: [(doc.data()['city'] ?? '').toString()],
                        ),
                  ],
                  posts: docs,
                  live: true,
                  uid: uid,
                );
              },
            );
          },
        );
      },
    );
  }
}

class _ManageScaffold extends StatefulWidget {
  const _ManageScaffold({
    required this.joined,
    required this.groups,
    required this.ownedClasses,
    required this.posts,
    required this.live,
    this.uid = '',
    this.initialView = 'groups',
  });

  final List<JoinedClassInfo> joined;
  final List<ClassGroupInfo> groups;
  final List<ClassGroupInfo> ownedClasses;
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> posts;
  final bool live;
  final String uid;
  final String initialView;

  @override
  State<_ManageScaffold> createState() => _ManageScaffoldState();
}

class _ManageScaffoldState extends State<_ManageScaffold> {
  late String view = widget.initialView;

  bool get showMasterTools =>
      widget.groups.isNotEmpty ||
      widget.ownedClasses.isNotEmpty ||
      widget.posts.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    return PinnedLogoPage(
      children: [
        Text('Manage', style: text.headlineSmall),
        const SizedBox(height: 4),
        Text(
          showMasterTools
              ? 'Your classes, groups, and the learners in them.'
              : 'Classes you have joined.',
          style: text.bodySmall?.copyWith(color: colors.muted),
        ),
        const SizedBox(height: 16),
        if (widget.joined.isNotEmpty || !showMasterTools) ...[
          Text('Classes you joined', style: text.titleMedium),
          const SizedBox(height: 8),
          if (widget.joined.isEmpty)
            Text(
              'You have not joined a class yet.',
              style: text.bodyMedium?.copyWith(color: colors.muted),
            )
          else
            for (final item in widget.joined) _JoinedTile(item: item),
        ],
        if (showMasterTools) ...[
          const SizedBox(height: 18),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'groups', label: Text('Groups')),
              ButtonSegment(value: 'classes', label: Text('Classes')),
            ],
            selected: {view},
            onSelectionChanged: (value) => setState(() => view = value.first),
          ),
          const SizedBox(height: 12),
          if (view == 'groups') ...[
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: () => showCreateGroupSheet(
                  context,
                  classes: widget.ownedClasses,
                ),
                icon: const Icon(Icons.add),
                label: const Text('Create group'),
              ),
            ),
            const SizedBox(height: 8),
            if (widget.groups.isEmpty)
              Text(
                'No groups yet.',
                style: text.bodyMedium?.copyWith(color: colors.muted),
              )
            else
              for (final group in widget.groups)
                _GroupTile(
                  group: group,
                  onOpen: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => GroupLearnersPage(group: group),
                    ),
                  ),
                ),
          ] else
            for (final room in widget.ownedClasses) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  room.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  'Master · ${room.description.isEmpty ? 'You' : room.description}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ClassLearnersPage(room: room),
                  ),
                ),
              ),
              for (final person in room.learners) _LearnerTile(person: person),
            ],
          if (widget.live && widget.uid.isNotEmpty) ...[
            const SizedBox(height: 8),
            _Academies(uid: widget.uid),
          ],
          const SizedBox(height: 8),
          Text('Your posts', style: text.titleMedium),
          const SizedBox(height: 8),
          if (widget.posts.isEmpty)
            Text(
              'You have not posted yet.',
              style: text.bodyMedium?.copyWith(color: colors.muted),
            )
          else
            for (final doc in widget.posts)
              _ManagedCard(id: doc.id, data: doc.data()),
        ],
      ],
    );
  }
}

class _JoinedTile extends StatelessWidget {
  const _JoinedTile({required this.item});

  final JoinedClassInfo item;

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      item.master,
      if (item.schedule.isNotEmpty) item.schedule,
      if (item.city.isNotEmpty) item.city,
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: const Icon(Icons.chevron_right),
        onTap: item.listing.isEmpty
            ? null
            : () => openClass(context, item.listing),
      ),
    );
  }
}

class _GroupTile extends StatelessWidget {
  const _GroupTile({required this.group, required this.onOpen});

  final ClassGroupInfo group;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final tint = groupColours[group.color] ?? groupColours['lilac']!;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: tint,
          child: const Icon(Icons.groups_outlined),
        ),
        title: Text(group.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          [
            if (group.description.isNotEmpty) group.description,
            '${group.classNames.length} ${group.classNames.length == 1 ? 'class' : 'classes'}',
          ].join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onOpen,
      ),
    );
  }
}

class GroupLearnersPage extends StatelessWidget {
  const GroupLearnersPage({super.key, required this.group});

  final ClassGroupInfo group;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final people = aggregateLearners({
      for (final name in group.classNames) name: group.learners,
    });
    final shown = group.learners.isEmpty ? people : group.learners;
    return PinnedLogoPage(
      children: [
        Text(group.name, style: text.headlineSmall),
        if (group.description.isNotEmpty)
          Text(group.description, style: text.bodyMedium),
        const SizedBox(height: 4),
        Text(
          'Master · ${group.description.isEmpty ? 'You' : 'You'}',
          style: text.bodySmall?.copyWith(color: AppPalette.of(context).muted),
        ),
        const SizedBox(height: 12),
        if (shown.isEmpty)
          const Text('No learners in this group yet.')
        else
          for (final person in shown)
            _LearnerTile(person: person, showClasses: true),
      ],
    );
  }
}

class _LearnerTile extends StatelessWidget {
  const _LearnerTile({required this.person, this.showClasses = false});

  final RosterPerson person;
  final bool showClasses;

  @override
  Widget build(BuildContext context) {
    final detail = [
      if (person.contact.isNotEmpty) person.contact,
      if (person.joined.isNotEmpty) 'Joined ${person.joined}',
      if (person.attendance.isNotEmpty) person.attendance,
      if (showClasses && person.classes.isNotEmpty) person.classes.join(', '),
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: ProfileAvatar(
          url: person.photo,
          name: person.name,
          radius: 22,
        ),
        title: Text(person.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(detail, maxLines: 3, overflow: TextOverflow.ellipsis),
        isThreeLine: detail.length > 40,
      ),
    );
  }
}

Future<void> showCreateGroupSheet(
  BuildContext context, {
  required List<ClassGroupInfo> classes,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => CreateGroupSheet(classes: classes),
  );
}

class CreateGroupSheet extends StatefulWidget {
  const CreateGroupSheet({
    super.key,
    required this.classes,
    this.onCreated,
    this.initialName = '',
  });

  final List<ClassGroupInfo> classes;
  final VoidCallback? onCreated;
  final String initialName;

  @override
  State<CreateGroupSheet> createState() => _CreateGroupSheetState();
}

class _CreateGroupSheetState extends State<CreateGroupSheet> {
  final name = TextEditingController();
  final description = TextEditingController();
  String color = 'lilac';
  final selected = <String>{};

  @override
  void initState() {
    super.initState();
    name.text = widget.initialName;
  }

  @override
  void dispose() {
    name.dispose();
    description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Create group', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          TextField(
            controller: name,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Group name'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: description,
            decoration: const InputDecoration(
              labelText: 'Description (optional)',
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final entry in groupColours.entries)
                ChoiceChip(
                  label: Text(entry.key),
                  selected: color == entry.key,
                  selectedColor: entry.value,
                  onSelected: (_) => setState(() => color = entry.key),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (widget.classes.isNotEmpty)
            Text('Classes', style: Theme.of(context).textTheme.titleSmall),
          for (final room in widget.classes)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: selected.contains(room.id),
              title: Text(
                room.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onChanged: (value) => setState(() {
                if (value == true) {
                  selected.add(room.id);
                } else {
                  selected.remove(room.id);
                }
              }),
            ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: name.text.trim().isEmpty
                  ? null
                  : () async {
                      await saveClassGroup(
                        name: name.text,
                        description: description.text,
                        color: color,
                        classIds: selected.toList(),
                      );
                      widget.onCreated?.call();
                      if (context.mounted) Navigator.pop(context);
                    },
              child: const Text('Save group'),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'A class can be in one group.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: colors.muted),
          ),
        ],
      ),
    );
  }
}

class ClassLearnersPage extends StatelessWidget {
  const ClassLearnersPage({super.key, required this.room});

  final ClassGroupInfo room;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return PinnedLogoPage(
      children: [
        Text(room.name, style: text.headlineSmall),
        Text(
          'Master · ${room.description.isEmpty ? 'You' : room.description}',
          style: text.bodyMedium?.copyWith(color: AppPalette.of(context).muted),
        ),
        const SizedBox(height: 12),
        if (room.learners.isEmpty)
          const Text('No learners in this class yet.')
        else
          for (final person in room.learners) _LearnerTile(person: person),
      ],
    );
  }
}

class _Academies extends StatelessWidget {
  const _Academies({required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: firestore
          .collection('academies')
          .where('ownerId', isEqualTo: uid)
          .limit(10)
          .snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Academy', style: Theme.of(context).textTheme.titleMedium),
            for (final doc in docs)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text((doc.data()['name'] ?? 'Academy').toString()),
                subtitle: const Text('Teachers, batches, students'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AcademyPage(academyId: doc.id),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ManagedCard extends StatelessWidget {
  const _ManagedCard({required this.id, required this.data});

  final String id;
  final Map<String, dynamic> data;

  String get kind {
    final listed =
        (data['listing_kind'] ?? data['listing_type'] ?? data['type'] ?? '')
            .toString();
    if (listed == 'class_request') return 'Request';
    if (listed == 'event') return 'Event';
    if (listed == 'competition') return 'Competition';
    return 'Class';
  }

  bool get online {
    final type = (data['listing_type'] ?? data['type'] ?? '').toString();
    return type == 'online_class' || type == 'online';
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final listing = {...data, 'id': id};
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              kind,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: colors.accent),
            ),
            Text(
              (data['title'] ?? 'Post').toString(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Wrap(
              spacing: 4,
              children: [
                TextButton(
                  onPressed: () => _edit(context, listing),
                  child: const Text('Edit'),
                ),
                if (online)
                  TextButton(
                    onPressed: () => renewOnlineListing(listing),
                    child: const Text('Renew'),
                  ),
                TextButton(
                  onPressed: () => openClass(context, listing),
                  child: Text(kind == 'Request' ? 'Responses' : 'View'),
                ),
                TextButton(
                  onPressed: () => _delete(context),
                  child: const Text('Delete'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _edit(BuildContext context, Map<String, dynamic> listing) async {
    if (kind == 'Request') {
      await openCommunityPost(
        context,
        'class_request',
        listingId: id,
        existing: listing,
      );
      return;
    }
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.92,
        child: MasterClassPostForm(existing: listing, listingId: id),
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this post?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    await firestore.collection('listings').doc(id).delete();
  }
}
