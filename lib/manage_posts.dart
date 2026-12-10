import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'academy.dart';
import 'app_theme.dart';
import 'auth_profile.dart' show renewOnlineListing, requireLogin;
import 'class_groups.dart';
import 'learner_table.dart';
import 'class_roster.dart';
import 'class_roster_pages.dart';
import 'community_posts.dart';
import 'firestore_database.dart';
import 'listing_visibility.dart';
import 'madhura_board.dart' show openClass;
import 'madhura_post.dart';
import 'pinned_logo_header.dart';
import 'profile_photo.dart';
import 'spark_logic.dart';

class JoinedClassInfo {
  const JoinedClassInfo({
    required this.title,
    required this.master,
    required this.schedule,
    required this.city,
    this.listing = const {},
    this.paid = 0,
    this.due = 0,
    this.attended = 0,
    this.sessions = 0,
    this.nextDue = '',
  });

  final String title;
  final String master;
  final String schedule;
  final String city;
  final Map<String, dynamic> listing;
  final int paid;
  final int due;
  final int attended;
  final int sessions;
  final String nextDue;

  int get pending => (due - paid).clamp(0, due);

  JoinedClassInfo copyWith({
    int? paid,
    int? due,
    int? attended,
    int? sessions,
    String? nextDue,
  }) => JoinedClassInfo(
    title: title,
    master: master,
    schedule: schedule,
    city: city,
    listing: listing,
    paid: paid ?? this.paid,
    due: due ?? this.due,
    attended: attended ?? this.attended,
    sessions: sessions ?? this.sessions,
    nextDue: nextDue ?? this.nextDue,
  );
}

class ClassGroupInfo {
  const ClassGroupInfo({
    required this.id,
    required this.name,
    this.description = '',
    this.color = 'lilac',
    this.classNames = const [],
    this.learners = const [],
    this.feeAmount = 0,
    this.feePeriod = 'month',
  });

  final String id;
  final String name;
  final String description;
  final String color;
  final List<String> classNames;
  final List<RosterPerson> learners;
  final int feeAmount;
  final String feePeriod;
}

class ManagePreview {
  const ManagePreview.learner(this.joined)
    : groups = const [],
      owned = const [],
      initialView = 'groups',
      salaryPaid = 0;

  const ManagePreview.master({
    required this.groups,
    required this.owned,
    this.initialView = 'groups',
    this.salaryPaid = 0,
  }) : joined = const [];

  final List<JoinedClassInfo> joined;
  final List<ClassGroupInfo> groups;
  final List<ClassGroupInfo> owned;
  final String initialView;
  final int salaryPaid;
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
        salaryPaid: preview!.salaryPaid,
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
                          feeAmount: classFeeAmount(doc.data()),
                          feePeriod: classFeePeriod(doc.data()),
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
    this.salaryPaid = 0,
  });

  final List<JoinedClassInfo> joined;
  final List<ClassGroupInfo> groups;
  final List<ClassGroupInfo> ownedClasses;
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> posts;
  final bool live;
  final String uid;
  final String initialView;
  final int salaryPaid;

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
          if (widget.live)
            _LiveEarnings(classes: widget.ownedClasses, groups: widget.groups)
          else
            EarningsCard(
              summary: summarizeEarnings(
                classes: {
                  for (final room in widget.ownedClasses)
                    room.name: room.learners,
                },
                groups: {
                  for (final group in widget.groups) group.name: group.learners,
                },
                salaryPaid: widget.salaryPaid,
              ),
            ),
          const SizedBox(height: 14),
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
                onPressed: () =>
                    showCreateGroupSheet(context, classes: widget.ownedClasses),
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
            for (final room in widget.ownedClasses)
              _ClassBlock(room: room, live: widget.live),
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
              ManagedListingCard(id: doc.id, data: doc.data()),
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
    final needsLoad =
        item.sessions == 0 &&
        item.due == 0 &&
        (item.listing['id'] ?? '').toString().isNotEmpty;
    if (!needsLoad) return _JoinedCard(item: item);
    return FutureBuilder<JoinedClassInfo>(
      future: _loadJoinedProgress(item),
      builder: (context, snapshot) => _JoinedCard(item: snapshot.data ?? item),
    );
  }
}

Future<JoinedClassInfo> _loadJoinedProgress(JoinedClassInfo item) async {
  try {
    final roster = await ClassRosterStore.instance.load(
      listingId: (item.listing['id'] ?? '').toString(),
      feeAmount: classFeeAmount(item.listing),
      feePeriod: classFeePeriod(item.listing),
    );
    final user = signedInOrNull();
    final mine = roster.enrollments.where((entry) => entry.userId == user?.uid);
    if (mine.isEmpty) return item;
    final person = personFromEnrollment(roster, mine.first);
    return item.copyWith(
      paid: person.paid,
      due: person.due,
      attended: person.attended,
      sessions: person.sessions,
      nextDue: person.nextDue,
    );
  } catch (_) {
    return item;
  }
}

class _JoinedCard extends StatelessWidget {
  const _JoinedCard({required this.item});

  final JoinedClassInfo item;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final subtitle = [
      item.master,
      if (item.schedule.isNotEmpty) item.schedule,
      if (item.city.isNotEmpty) item.city,
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => LearnerClassProgressPage(item: item),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall,
                    ),
                  ),
                  Icon(Icons.chevron_right, color: colors.muted),
                ],
              ),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(color: colors.muted),
              ),
              const SizedBox(height: 8),
              PaymentProgress(
                paid: item.paid,
                due: item.due,
                attended: item.attended,
                sessions: item.sessions,
                nextDue: item.nextDue,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LearnerClassProgressPage extends StatelessWidget {
  const LearnerClassProgressPage({super.key, required this.item});

  final JoinedClassInfo item;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final listing = item.listing;
    return PinnedLogoPage(
      children: [
        Text(item.title, style: text.headlineSmall),
        const SizedBox(height: 4),
        Text(
          [
            item.master,
            if (item.schedule.isNotEmpty) item.schedule,
            if (item.city.isNotEmpty) item.city,
          ].join(' · '),
          style: text.bodyMedium?.copyWith(color: colors.muted),
        ),
        const SizedBox(height: 16),
        Text('Payment', style: text.titleMedium),
        const SizedBox(height: 8),
        PaymentProgress(
          paid: item.paid,
          due: item.due,
          attended: item.attended,
          sessions: item.sessions,
          nextDue: item.nextDue,
        ),
        const SizedBox(height: 16),
        Text('Progress', style: text.titleMedium),
        const SizedBox(height: 8),
        Text(
          item.sessions == 0
              ? 'Sessions will show here once the master marks attendance.'
              : '${item.attended} of ${item.sessions} sessions attended',
          style: text.bodyMedium,
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            minHeight: 10,
            value: item.sessions == 0
                ? 0
                : (item.attended / item.sessions).clamp(0, 1),
            backgroundColor: colors.accentSoft,
            color: colors.accent,
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (listing.isNotEmpty)
              OutlinedButton(
                onPressed: () => openClass(context, listing),
                child: const Text('Class page'),
              ),
            OutlinedButton(
              onPressed: () => _openExisting(context, fees: true),
              child: const Text('Fees'),
            ),
            OutlinedButton(
              onPressed: () => _openExisting(context, fees: false),
              child: const Text('Attendance'),
            ),
          ],
        ),
      ],
    );
  }

  void _openExisting(BuildContext context, {required bool fees}) {
    final listing = item.listing['id'] == null
        ? {...item.listing, 'id': item.title, 'title': item.title}
        : item.listing;
    try {
      if (fees) {
        openFees(context, listing, asMaster: false);
      } else {
        openAttendance(context, listing, asMaster: false);
      }
    } catch (_) {}
  }
}

class PaymentProgress extends StatelessWidget {
  const PaymentProgress({
    super.key,
    required this.paid,
    required this.due,
    required this.attended,
    required this.sessions,
    this.nextDue = '',
  });

  final int paid;
  final int due;
  final int attended;
  final int sessions;
  final String nextDue;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final pending = (due - paid).clamp(0, due);
    final settled = due > 0 && paid >= due;
    final pay = due == 0
        ? 'No fee recorded yet'
        : settled
        ? 'Paid ₹$paid'
        : 'Paid ₹$paid of ₹$due · Due ₹$pending';
    final dueLine = pending > 0 && nextDue.isNotEmpty
        ? 'Next due $nextDue'
        : '';
    final fraction = sessions == 0
        ? 0.0
        : (attended / sessions).clamp(0, 1).toDouble();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(pay, style: text.bodyMedium),
        if (dueLine.isNotEmpty)
          Text(dueLine, style: text.bodySmall?.copyWith(color: colors.muted)),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            minHeight: 8,
            value: fraction,
            backgroundColor: colors.accentSoft,
            color: colors.accent,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          sessions == 0 ? 'No sessions yet' : '$attended of $sessions sessions',
          style: text.bodySmall?.copyWith(color: colors.muted),
        ),
      ],
    );
  }
}

class EarningsCard extends StatelessWidget {
  const EarningsCard({super.key, required this.summary, this.onOpenFees});

  final EarningsSummary summary;
  final VoidCallback? onOpenFees;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('This month', style: text.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Collected ₹${summary.collected} · Pending fees ₹${summary.pending}',
              style: text.bodyMedium,
            ),
            if (summary.salaryPaid > 0)
              Text(
                'Academy salary paid ₹${summary.salaryPaid}',
                style: text.bodySmall?.copyWith(color: colors.muted),
              ),
            const SizedBox(height: 8),
            for (final line in summary.classes)
              Text(
                '${line.label} · ₹${line.collected} collected · ₹${line.pending} pending',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall,
              ),
            for (final line in summary.groups)
              Text(
                '${line.label} · ₹${line.collected} collected · ₹${line.pending} pending',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(color: colors.muted),
              ),
            if (onOpenFees != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: onOpenFees,
                  child: const Text('All class fees'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LiveEarnings extends StatelessWidget {
  const _LiveEarnings({required this.classes, required this.groups});

  final List<ClassGroupInfo> classes;
  final List<ClassGroupInfo> groups;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<EarningsSummary>(
      future: _load(),
      builder: (context, snapshot) {
        final summary =
            snapshot.data ??
            summarizeEarnings(
              classes: {for (final room in classes) room.name: room.learners},
              groups: {for (final group in groups) group.name: group.learners},
            );
        return EarningsCard(
          summary: summary,
          onOpenFees: () {
            try {
              openAllClassFees(context);
            } catch (_) {}
          },
        );
      },
    );
  }

  Future<EarningsSummary> _load() async {
    final loaded = <String, List<RosterPerson>>{};
    for (final room in classes) {
      if (room.learners.isNotEmpty) {
        loaded[room.name] = room.learners;
        continue;
      }
      try {
        final roster = await ClassRosterStore.instance.load(
          listingId: room.id,
          feeAmount: room.feeAmount,
          feePeriod: room.feePeriod,
        );
        loaded[room.name] = peopleFromRoster(roster);
      } catch (_) {
        loaded[room.name] = room.learners;
      }
    }
    var salary = 0;
    try {
      salary = await _salaryPaidThisMonth();
    } catch (_) {}
    final byId = {
      for (final room in classes) room.id: loaded[room.name] ?? room.learners,
    };
    return summarizeEarnings(
      classes: loaded,
      groups: {
        for (final group in groups)
          group.name: group.learners.isNotEmpty
              ? group.learners
              : [for (final id in group.classNames) ...?byId[id]],
      },
      salaryPaid: salary,
    );
  }

  Future<int> _salaryPaidThisMonth() async {
    final user = signedInOrNull();
    if (user == null) return 0;
    final academies = await firestore
        .collection('academies')
        .where('ownerId', isEqualTo: user.uid)
        .limit(10)
        .get();
    final key = monthKey(DateTime.now());
    var paid = 0;
    for (final academy in academies.docs) {
      final salaries = await academy.reference.collection('salaries').get();
      for (final salary in salaries.docs) {
        if ((salary.data()['month'] ?? '').toString() != key) continue;
        paid += (salary.data()['paid'] as num?)?.toInt() ?? 0;
      }
    }
    return paid;
  }
}

class _ClassBlock extends StatelessWidget {
  const _ClassBlock({required this.room, required this.live});

  final ClassGroupInfo room;
  final bool live;

  @override
  Widget build(BuildContext context) {
    if (!live || room.learners.isNotEmpty) return _ClassLearners(room: room);
    return FutureBuilder<List<RosterPerson>>(
      future: _load(),
      builder: (context, snapshot) => _ClassLearners(
        room: ClassGroupInfo(
          id: room.id,
          name: room.name,
          description: room.description,
          color: room.color,
          classNames: room.classNames,
          learners: snapshot.data ?? room.learners,
          feeAmount: room.feeAmount,
          feePeriod: room.feePeriod,
        ),
      ),
    );
  }

  Future<List<RosterPerson>> _load() async {
    try {
      final roster = await ClassRosterStore.instance.load(
        listingId: room.id,
        feeAmount: room.feeAmount,
        feePeriod: room.feePeriod,
      );
      return peopleFromRoster(roster);
    } catch (_) {
      return room.learners;
    }
  }
}

class _ClassLearners extends StatelessWidget {
  const _ClassLearners({required this.room});

  final ClassGroupInfo room;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(room.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            'Master · ${room.description.isEmpty ? 'You' : room.description}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => ClassLearnersPage(room: room)),
          ),
        ),
        if (room.learners.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'No learners yet.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colors.muted),
            ),
          )
        else
          for (final person in room.learners) _LearnerTile(person: person),
      ],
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
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final detail = [
      if (person.contact.isNotEmpty) person.contact,
      if (person.joined.isNotEmpty) 'Joined ${person.joined}',
      if (showClasses && person.classes.isNotEmpty) person.classes.join(', '),
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ProfileAvatar(url: person.photo, name: person.name, radius: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall,
                  ),
                  if (detail.isNotEmpty)
                    Text(
                      detail,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(color: colors.muted),
                    ),
                  const SizedBox(height: 6),
                  PaymentProgress(
                    paid: person.paid,
                    due: person.due,
                    attended: person.attended,
                    sessions: person.sessions,
                    nextDue: person.nextDue,
                  ),
                ],
              ),
            ),
          ],
        ),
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
        if (!snapshot.hasData) return const SizedBox.shrink();
        if (docs.isEmpty) {
          return Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () => openLearnersTable(
                context,
                tableId: uid,
                title: 'Learners',
              ),
              icon: const Icon(Icons.table_chart_outlined),
              label: const Text('Learners table'),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Academy', style: Theme.of(context).textTheme.titleMedium),
            for (final doc in docs) ...[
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
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () => openLearnersTable(
                    context,
                    tableId: doc.id,
                    title: 'Learners',
                  ),
                  icon: const Icon(Icons.table_chart_outlined),
                  label: const Text('Learners table'),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class ManagedListingCard extends StatelessWidget {
  const ManagedListingCard({super.key, required this.id, required this.data});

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
            if (listingStatusLabel(data).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFE8ED),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    listingStatusLabel(data),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
              ),
            Wrap(
              spacing: 4,
              children: [
                TextButton(
                  onPressed: () => _edit(context, listing),
                  child: const Text('Edit'),
                ),
                TextButton(
                  onPressed: () => _setHidden(data['hidden'] != true),
                  child: Text(data['hidden'] == true ? 'Show' : 'Hide'),
                ),
                if (online)
                  TextButton(
                    onPressed: () =>
                        _setAutoHide(data['hide_after_start'] == false),
                    child: Text(
                      data['hide_after_start'] == false
                          ? 'Hide when it starts'
                          : 'Keep listed',
                    ),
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

  Future<void> _setHidden(bool hidden) async {
    await firestore.collection('listings').doc(id).update({
      'hidden': hidden,
      'listed_until': Timestamp.fromDate(
        listedUntil(
          hidden: hidden,
          hideAfterStart: data['hide_after_start'] == true,
          online: online,
          start: listingStart(data),
        ),
      ),
    });
  }

  Future<void> _setAutoHide(bool hideAfterStart) async {
    final hidden = data['hidden'] == true;
    await firestore.collection('listings').doc(id).update({
      'hide_after_start': hideAfterStart,
      'listed_until': Timestamp.fromDate(
        listedUntil(
          hidden: hidden,
          hideAfterStart: hideAfterStart,
          online: online,
          start: listingStart(data),
        ),
      ),
    });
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
