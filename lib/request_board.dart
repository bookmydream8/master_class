import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_theme.dart';
import 'auth_profile.dart' show requireLogin;
import 'card_thumb.dart';
import 'catalogue_pages.dart';
import 'class_reminders.dart';
import 'firestore_database.dart';
import 'madhura_board.dart' as board;
import 'notification_inbox.dart';
import 'pinned_logo_header.dart';

const requestsSeenKey = 'requests_seen_at';
const requestsAlertedKey = 'requests_alerted_at';

bool isClassRequest(Map<String, dynamic> data) =>
    data['listing_kind'] == 'class_request' ||
    data['listing_type'] == 'class_request';

User? signedInUser() {
  try {
    return FirebaseAuth.instance.currentUser;
  } catch (_) {
    return null;
  }
}

int voteCountOf(Map<String, dynamic> data) {
  final value = data['vote_count'];
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse('$value') ?? 0;
}

List<Map<String, dynamic>> requestListings(
  Iterable<Map<String, dynamic>> items, {
  String city = '',
  String sort = 'votes',
}) {
  final requests = items.where((item) {
    if (!isClassRequest(item)) return false;
    return listingInCity(item, city);
  }).toList();
  requests.sort((a, b) {
    if (sort == 'newest') {
      return (b['createdAt'] ?? '').toString().compareTo(
        (a['createdAt'] ?? '').toString(),
      );
    }
    final votes = voteCountOf(b).compareTo(voteCountOf(a));
    if (votes != 0) return votes;
    return (b['createdAt'] ?? '').toString().compareTo(
      (a['createdAt'] ?? '').toString(),
    );
  });
  return requests;
}

Future<void> toggleRequestVote({
  required String listingId,
  required bool voted,
  required int current,
}) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return;
  final vote = firestore
      .collection('class_requests_votes')
      .doc(listingId)
      .collection('votes')
      .doc(user.uid);
  final listing = firestore.collection('listings').doc(listingId);
  final batch = firestore.batch();
  if (voted) {
    batch.delete(vote);
    batch.update(listing, {'vote_count': current <= 0 ? 0 : current - 1});
  } else {
    batch.set(vote, {
      'uid': user.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(listing, {'vote_count': current + 1});
  }
  await batch.commit();
}

Future<void> watchNewClassRequests({String city = ''}) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final alerted = prefs.getString(requestsAlertedKey) ?? '';
    final snap = await firestore
        .collection('listings')
        .where('listing_kind', isEqualTo: 'class_request')
        .limit(30)
        .get();
    final fresh = snap.docs.where((doc) {
      final data = doc.data();
      final created = (data['createdAt'] ?? '').toString();
      if (created.isEmpty || created.compareTo(alerted) <= 0) return false;
      return listingInCity(data, city);
    }).toList();
    if (fresh.isEmpty) return;
    fresh.sort(
      (a, b) => (b.data()['createdAt'] ?? '').toString().compareTo(
        (a.data()['createdAt'] ?? '').toString(),
      ),
    );
    final newest = (fresh.first.data()['createdAt'] ?? '').toString();
    final title = (fresh.first.data()['title'] ?? 'New class request')
        .toString();
    await showRequestAlert(
      'New class request',
      fresh.length == 1 ? title : '$title and ${fresh.length - 1} more',
    );
    await postInboxNote(
      title: 'New class request',
      body: fresh.length == 1
          ? title
          : '${fresh.length} new requests near you. $title',
      kind: 'class_request',
      noteId: 'request_${newest.hashCode}',
    );
    await prefs.setString(requestsAlertedKey, newest);
  } catch (_) {}
}

Future<void> markRequestsSeen() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    requestsSeenKey,
    DateTime.now().toUtc().toIso8601String(),
  );
}

class RequestedClassesRail extends StatelessWidget {
  const RequestedClassesRail({
    super.key,
    required this.listings,
    required this.city,
    required this.onViewAll,
  });

  final List<Map<String, dynamic>> listings;
  final String city;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final top = requestListings(listings, city: city).take(3).toList();
    if (top.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSectionHeader(
          title: 'Requested classes',
          compact: true,
          subtitle: 'What learners are asking for',
          action: 'View all',
          onAction: onViewAll,
        ),
        const SizedBox(height: 8),
        for (final data in top) RequestCard(data: data),
      ],
    );
  }
}

class RequestedClassesPage extends StatefulWidget {
  const RequestedClassesPage({
    super.key,
    required this.listings,
    this.initialCity = '',
  });

  final List<Map<String, dynamic>> listings;
  final String initialCity;

  @override
  State<RequestedClassesPage> createState() => _RequestedClassesPageState();
}

class _RequestedClassesPageState extends State<RequestedClassesPage> {
  late String city = widget.initialCity;
  String sort = 'votes';
  int shown = cataloguePageSize;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final items = requestListings(widget.listings, city: city, sort: sort);
    final visible = items.take(shown).toList();
    return PinnedLogoPage(
      children: [
        Text('Requested classes', style: text.headlineSmall),
        const SizedBox(height: 8),
        CityMenu(
          city: city,
          onChanged: (value) => setState(() {
            city = value;
            shown = cataloguePageSize;
          }),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: sort,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Sort'),
          items: const [
            DropdownMenuItem(value: 'votes', child: Text('Most voted')),
            DropdownMenuItem(value: 'newest', child: Text('Newest')),
          ],
          onChanged: (value) => setState(() {
            sort = value ?? 'votes';
            shown = cataloguePageSize;
          }),
        ),
        const SizedBox(height: 12),
        if (visible.isEmpty)
          Text(
            'No requests for this city yet.',
            style: text.bodyMedium?.copyWith(color: colors.muted),
          )
        else
          for (final data in visible) RequestCard(data: data),
        if (visible.length < items.length)
          ShowMoreButton(
            onPressed: () => setState(() => shown += cataloguePageSize),
          ),
      ],
    );
  }
}

class RequestCard extends StatelessWidget {
  const RequestCard({super.key, required this.data});

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final title = (data['title'] ?? 'Class request').toString();
    final category =
        board.categoryIds.entries
            .where((entry) => entry.value == data['category'])
            .map((entry) => entry.key)
            .firstOrNull ??
        (data['category'] ?? 'Class').toString();
    final budget = data['preferredBudget'];
    final timing = (data['preferredTiming'] ?? '').toString();
    final city = displayCity((data['city'] ?? '').toString());
    final id = (data['id'] ?? '').toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CardThumb(
                url: listingImageUrl(data),
                categoryId: (data['category'] ?? '').toString(),
                width: 64,
                height: 64,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(
                [
                  category,
                  if (budget is num && budget > 0) '₹${budget.toInt()}',
                  if (timing.isNotEmpty) timing,
                  city,
                ].join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(color: colors.muted),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  RequestVoteButton(listingId: id, count: voteCountOf(data)),
                  ResponseCount(listingId: id),
                ],
              ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RequestVoteButton extends StatelessWidget {
  const RequestVoteButton({
    super.key,
    required this.listingId,
    required this.count,
  });

  final String listingId;
  final int count;

  @override
  Widget build(BuildContext context) {
    final user = signedInUser();
    if (user == null || listingId.startsWith('demo_')) {
      return _VoteChip(
        count: count,
        voted: false,
        onTap: () => requireLogin(context),
      );
    }
    final vote = firestore
        .collection('class_requests_votes')
        .doc(listingId)
        .collection('votes')
        .doc(user.uid);
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: vote.snapshots(),
      builder: (context, snapshot) {
        final voted = snapshot.data?.exists == true;
        return _VoteChip(
          count: count,
          voted: voted,
          onTap: () => toggleRequestVote(
            listingId: listingId,
            voted: voted,
            current: count,
          ),
        );
      },
    );
  }
}

class _VoteChip extends StatelessWidget {
  const _VoteChip({
    required this.count,
    required this.voted,
    required this.onTap,
  });

  final int count;
  final bool voted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    return ActionChip(
      avatar: Icon(
        voted ? Icons.favorite : Icons.favorite_border,
        size: 18,
        color: colors.accent,
      ),
      label: Text("I'm interested · $count"),
      onPressed: onTap,
    );
  }
}

class ResponseCount extends StatelessWidget {
  const ResponseCount({super.key, required this.listingId});

  final String listingId;

  @override
  Widget build(BuildContext context) {
    if (listingId.startsWith('demo_')) {
      return Text('0 responses', style: Theme.of(context).textTheme.labelSmall);
    }
    return FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
      future: firestore
          .collection('community_responses')
          .doc(listingId)
          .collection('members')
          .limit(20)
          .get(),
      builder: (context, snapshot) {
        final count = snapshot.data?.docs.length ?? 0;
        return Text(
          '$count ${count == 1 ? 'response' : 'responses'}',
          style: Theme.of(context).textTheme.labelSmall,
        );
      },
    );
  }
}
