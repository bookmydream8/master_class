import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'academy.dart';
import 'app_theme.dart';
import 'auth_profile.dart' show renewOnlineListing, requireLogin;
import 'community_posts.dart';
import 'firestore_database.dart';
import 'madhura_board.dart' show openClass;
import 'madhura_post.dart';
import 'pinned_logo_header.dart';

class ManagePostsPage extends StatelessWidget {
  const ManagePostsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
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
    return PinnedLogoPage(
      children: [
        Text('Manage', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Your classes, events, competitions, and requests.',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppPalette.of(context).muted),
        ),
        const SizedBox(height: 12),
        _Academies(uid: user.uid),
        const SizedBox(height: 8),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: firestore
              .collection('listings')
              .where('creatorId', isEqualTo: user.uid)
              .limit(40)
              .snapshots(),
          builder: (context, snapshot) {
            final docs = snapshot.data?.docs ?? [];
            if (docs.isEmpty) {
              return const Text('You have not posted yet.');
            }
            return Column(
              children: [
                for (final doc in docs)
                  _ManagedCard(id: doc.id, data: doc.data()),
              ],
            );
          },
        ),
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
