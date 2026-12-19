import 'app_icons.dart';
import 'app_surfaces.dart';

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'app_footer.dart';
import 'auth_profile.dart' show requireLogin;
import 'city_areas.dart';
import 'expertise.dart';
import 'category_style.dart';
import 'firestore_database.dart';
import 'listing_visibility.dart';
import 'profile_photo.dart';
import 'spark_logic.dart';
import 'spark_pages.dart';

const masterCategoryNames = <String, String>{
  'music': 'Music',
  'language': 'Language',
  'foreign_languages': 'Foreign Languages',
  'yoga': 'Yoga',
  'meditation': 'Meditation',
  'bhagavat_geeta': 'Bhagavat Geeta',
  'workshop': 'Workshop',
  'arts': 'Arts',
  'adult': 'Adult',
  'sports': 'Sports',
  'curriculum': 'Curriculum',
  'trading': 'Trading / Stock',
  'ai_tools': 'AI Tools',
};

void Function(BuildContext context, Map<String, dynamic> data)?
openMasterListing;

class PublicMaster {
  const PublicMaster({
    required this.id,
    required this.name,
    required this.categoryId,
    required this.skills,
    required this.city,
    this.area = '',
    this.nearbyAreas = const [],
    this.pictureUrl = '',
    this.experience = '',
    this.rating = 0,
    this.verified = false,
    this.classCount = 0,
    this.classes = const [],
    this.mcId = '',
  });

  final String id;
  final String name;
  final String categoryId;
  final List<String> skills;
  final String city;
  final String area;
  final List<String> nearbyAreas;
  final String pictureUrl;
  final String experience;
  final double rating;
  final bool verified;
  final int classCount;
  final List<Map<String, dynamic>> classes;
  final String mcId;

  String get categoryName => masterCategoryNames[categoryId] ?? categoryId;
}

PublicMaster publicMasterFromMap(String id, Map<String, dynamic> data) {
  final skills = data['skills'];
  final classes = data['classes'];
  return PublicMaster(
    id: id,
    name: (data['name'] ?? 'Master').toString(),
    categoryId: (data['categoryId'] ?? '').toString(),
    skills: skills is List
        ? skills.map((item) => item.toString()).toList()
        : const [],
    city: (data['city'] ?? '').toString(),
    area: (data['area'] ?? '').toString(),
    nearbyAreas: readStoredAreas(data),
    pictureUrl: (data['pictureUrl'] ?? '').toString(),
    experience: (data['experience'] ?? '').toString(),
    rating: (data['rating'] as num?)?.toDouble() ?? 0,
    verified: data['verified'] == true,
    classCount: (data['classCount'] as num?)?.toInt() ?? 0,
    classes: classes is List
        ? classes
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList()
        : const [],
    mcId: (data['mcId'] ?? '').toString(),
  );
}

int compareMasters(PublicMaster a, PublicMaster b) {
  if (a.verified != b.verified) return a.verified ? -1 : 1;
  return b.rating.compareTo(a.rating);
}

/// One or two masters from each category, verified and higher rated first.
List<PublicMaster> pickDefaultMasters(
  List<PublicMaster> all, {
  int limit = 10,
}) {
  final groups = <String, List<PublicMaster>>{};
  for (final master in all) {
    groups.putIfAbsent(master.categoryId, () => []).add(master);
  }
  for (final group in groups.values) {
    group.sort(compareMasters);
  }
  final categories = groups.keys.toList()..sort();
  final picked = <PublicMaster>[];
  for (final category in categories) {
    if (picked.length >= limit) break;
    picked.add(groups[category]!.first);
  }
  for (final category in categories) {
    if (picked.length >= limit) break;
    final group = groups[category]!;
    if (group.length > 1) picked.add(group[1]);
  }
  return picked.take(limit).toList();
}

/// Fields a public master card is allowed to store. `nearbyAreas` is not one
/// of them, so a write that includes it is rejected and the search list stays
/// empty.
const masterCardFieldNames = <String>{
  'name',
  'pictureUrl',
  'city',
  'area',
  'areas',
  'categoryId',
  'skills',
  'experience',
  'rating',
  'verified',
  'classCount',
  'updatedAt',
};

bool masterCardShapeAllowed(Map<String, dynamic> data) {
  if (data.containsKey('nearbyAreas')) return false;
  if (!masterCardFieldNames.containsAll(data.keys)) return false;
  final name = data['name'];
  final skills = data['skills'];
  final areas = data['areas'];
  return name is String &&
      name.isNotEmpty &&
      name.length <= 120 &&
      data['pictureUrl'] is String &&
      data['city'] is String &&
      data['area'] is String &&
      (areas == null || areas is List) &&
      data['categoryId'] is String &&
      skills is List &&
      skills.length <= 12 &&
      data['experience'] is String &&
      data['rating'] is num &&
      data['verified'] is bool &&
      data['classCount'] is int;
}

Map<String, Object> masterCardData({
  required String name,
  required String pictureUrl,
  required String city,
  required List<String> areas,
  required String categoryId,
  required List<String> skills,
  required String experience,
  required num rating,
  required bool verified,
  required int classCount,
}) {
  final storedAreas = sortAreas(areas);
  final safeName = name.trim().isEmpty ? 'Master' : name.trim();
  final safeRating = rating < 0 ? 0 : (rating > 5 ? 5 : rating);
  final safeCount = classCount < 0
      ? 0
      : (classCount > 10000 ? 10000 : classCount);
  return {
    'name': safeName.length > 120 ? safeName.substring(0, 120) : safeName,
    'pictureUrl': pictureUrl.length > 1000
        ? pictureUrl.substring(0, 1000)
        : pictureUrl,
    'city': city.length > 100 ? city.substring(0, 100) : city,
    'area': firstArea(storedAreas),
    'areas': storedAreas,
    'categoryId': categoryId.length > 40
        ? categoryId.substring(0, 40)
        : categoryId,
    'skills': skills.take(12).toList(),
    'experience': experience.length > 200
        ? experience.substring(0, 200)
        : experience,
    'rating': safeRating,
    'verified': verified,
    'classCount': safeCount,
  };
}

bool masterMatchesQuery(PublicMaster master, String query) {
  final words = query
      .trim()
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty);
  if (words.isEmpty) return true;
  final haystack = [
    master.name,
    master.categoryName,
    master.categoryId,
    master.city,
    master.area,
    master.experience,
    master.mcId,
    ...master.skills,
    ...master.nearbyAreas,
  ].join(' ').toLowerCase();
  return words.every(haystack.contains);
}

List<PublicMaster> filterMasters(
  List<PublicMaster> all, {
  String query = '',
  String? categoryId,
  String city = '',
  String area = '',
}) {
  final place = city.trim().toLowerCase();
  return all.where((master) {
    if (!masterMatchesFilter(
      filter: categoryId,
      categoryId: master.categoryId,
      skills: master.skills,
      categoryNames: masterCategoryNames,
    )) {
      return false;
    }
    if (place.isNotEmpty && !master.city.toLowerCase().contains(place)) {
      return false;
    }
    if (!masterServesArea(
      chosen: area,
      areas: master.nearbyAreas,
      legacyArea: master.area,
    )) {
      return false;
    }
    return masterMatchesQuery(master, query);
  }).toList()..sort(compareMasters);
}

/// Why the Masters list is empty. A blank screen hides a failed card write.
String mastersEmptyReason({
  String? loadError,
  String? publishError,
  required bool searching,
  required String query,
  required int loaded,
}) {
  final load = (loadError ?? '').trim();
  if (load.isNotEmpty) return load;
  if (loaded == 0) {
    final publish = (publishError ?? '').trim();
    if (publish.isNotEmpty) {
      return 'No discoverable masters are listed. Your master card was not saved: $publish';
    }
    return 'No discoverable masters yet. Turn on Master in Profile to appear in search.';
  }
  if (!searching) return '';
  final text = query.trim();
  if (text.isNotEmpty) return 'No masters match “$text”.';
  return 'No masters match these filters.';
}

const seedMasters = <PublicMaster>[
  PublicMaster(
    id: 'demo_master_music',
    name: 'Meera Rao',
    categoryId: 'music',
    skills: ['Hindustani', 'Vocal'],
    city: 'Bangalore',
    area: 'Indiranagar',
    experience: '12 years',
    rating: 4.9,
    verified: true,
    classCount: 3,
  ),
  PublicMaster(
    id: 'demo_master_language',
    name: 'Divya Rao',
    categoryId: 'language',
    skills: ['Kannada', 'Hindi'],
    city: 'Bangalore',
    area: 'Malleswaram',
    experience: '8 years',
    rating: 4.8,
    verified: true,
    classCount: 2,
  ),
  PublicMaster(
    id: 'demo_master_yoga',
    name: 'Ananya Shetty',
    categoryId: 'yoga',
    skills: ['Hatha', 'Beginners'],
    city: 'Bangalore',
    area: 'Jayanagar',
    experience: '10 years',
    rating: 4.9,
    verified: false,
    classCount: 2,
  ),
  PublicMaster(
    id: 'demo_master_arts',
    name: 'Ritu Malhotra',
    categoryId: 'arts',
    skills: ['Watercolour', 'Sketching'],
    city: 'Bangalore',
    area: 'Indiranagar',
    experience: '9 years',
    rating: 4.7,
    verified: false,
    classCount: 2,
  ),
  PublicMaster(
    id: 'demo_master_sports',
    name: 'Sanjay Gowda',
    categoryId: 'sports',
    skills: ['Badminton'],
    city: 'Bangalore',
    area: 'HSR Layout',
    experience: '6 years',
    rating: 4.6,
    verified: false,
    classCount: 1,
  ),
  PublicMaster(
    id: 'demo_master_curriculum',
    name: 'Sneha Iyengar',
    categoryId: 'curriculum',
    skills: ['Maths', 'CBSE'],
    city: 'Bangalore',
    area: 'Whitefield',
    experience: '11 years',
    rating: 4.8,
    verified: true,
    classCount: 2,
  ),
  PublicMaster(
    id: 'demo_master_meditation',
    name: 'Suresh Pai',
    categoryId: 'meditation',
    skills: ['Breath', 'Sound'],
    city: 'Bangalore',
    area: 'Jayanagar',
    experience: '15 years',
    rating: 4.9,
    verified: false,
    classCount: 1,
  ),
  PublicMaster(
    id: 'demo_master_workshop',
    name: 'Ayesha Siddiqui',
    categoryId: 'workshop',
    skills: ['Speaking'],
    city: 'Bangalore',
    area: 'Whitefield',
    experience: '7 years',
    rating: 4.5,
    verified: false,
    classCount: 1,
  ),
  PublicMaster(
    id: 'demo_master_french',
    name: 'Julien Pereira',
    categoryId: 'foreign_languages',
    skills: ['French'],
    city: 'Bangalore',
    area: 'Koramangala',
    experience: '9 years',
    rating: 4.7,
    verified: false,
    classCount: 2,
  ),
  PublicMaster(
    id: 'demo_master_trading',
    name: 'Nikhil Thomas',
    categoryId: 'trading',
    skills: ['Markets'],
    city: 'Bangalore',
    area: 'Bellandur',
    experience: '5 years',
    rating: 4.4,
    verified: false,
    classCount: 1,
  ),
  PublicMaster(
    id: 'demo_master_ai',
    name: 'Rohan Deshpande',
    categoryId: 'ai_tools',
    skills: ['Prompting'],
    city: 'Bangalore',
    area: 'Koramangala',
    experience: '4 years',
    rating: 4.6,
    verified: false,
    classCount: 1,
  ),
  PublicMaster(
    id: 'demo_master_geeta',
    name: 'Lakshmi Bhat',
    categoryId: 'bhagavat_geeta',
    skills: ['Bhagavat Geeta'],
    city: 'Bangalore',
    area: 'Basavanagudi',
    experience: '20 years',
    rating: 4.8,
    verified: false,
    classCount: 1,
  ),
];

Future<void> publishMasterProfile() async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return;
  final profile =
      (await firestore.collection('profiles').doc(user.uid).get()).data() ?? {};
  final card = firestore.collection('master_profiles').doc(user.uid);
  if ((profile['role'] ?? '') != 'Master' &&
      (profile['role'] ?? '') != 'Both') {
    try {
      await card.delete();
    } catch (_) {}
    return;
  }
  final interests = profile['topicInterests'];
  final skills = interests is List
      ? interests.map((item) => item.toString()).take(12).toList()
      : <String>[];
  final categoryId = categoryIdForSkills(skills, masterCategoryNames);
  final listings = await firestore
      .collection('listings')
      .where('creatorId', isEqualTo: user.uid)
      .limit(40)
      .get();
  final classes = listings.docs
      .where((doc) => doc.data()['listing_kind'] == null)
      .length;
  final existing = await card.get();
  final experience = (profile['expertDetails'] ?? '').toString();
  // Replace the card. A merged write kept nearbyAreas, which the rules reject,
  // so the card was never saved and search had nothing to show.
  await card.set({
    ...masterCardData(
      name: (profile['name'] ?? user.displayName ?? '').toString(),
      pictureUrl: (profile['pictureUrl'] ?? user.photoURL ?? '').toString(),
      city: (profile['city'] ?? '').toString(),
      areas: readStoredAreas(profile),
      categoryId: categoryId,
      skills: skills,
      experience: experience,
      rating: (profile['rating'] as num?) ?? 0,
      verified: existing.data()?['verified'] == true,
      classCount: classes,
    ),
    'updatedAt': FieldValue.serverTimestamp(),
  });
}

class MastersPage extends StatefulWidget {
  const MastersPage({super.key});

  @override
  State<MastersPage> createState() => _MastersPageState();
}

class _MastersPageState extends State<MastersPage> {
  final search = TextEditingController();
  final city = TextEditingController();
  String area = '';
  String? categoryId;
  int shown = 10;
  List<PublicMaster> live = const [];
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? subscription;
  String? loadError;
  String? publishError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    search.dispose();
    subscription?.cancel();
    city.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      await publishMasterProfile().timeout(const Duration(seconds: 10));
      if (mounted) setState(() => publishError = null);
    } catch (error) {
      if (mounted) {
        setState(
          () => publishError = 'Your master card could not be published. Check your connection and try again.',
        );
      }
    }
    if (!mounted) return;
    try {
      subscription = firestore
          .collection('master_profiles')
          .snapshots()
          .listen(
            (snap) {
              if (!mounted) return;
              setState(() {
                loadError = null;
                live = snap.docs
                    .map((doc) => publicMasterFromMap(doc.id, doc.data()))
                    .toList();
              });
            },
            onError: (Object error) {
              if (mounted) {
                setState(
                  () => loadError = 'Could not load masters. Check your connection and try again.',
                );
              }
            },
          );
    } catch (error) {
      if (mounted) {
        setState(
          () => loadError =
              'Could not load masters. Check your connection and try again.',
        );
      }
    }
  }

  List<PublicMaster> get directory => live;

  @override
  Widget build(BuildContext context) {
    final searching =
        search.text.trim().isNotEmpty ||
        city.text.trim().isNotEmpty ||
        area.trim().isNotEmpty ||
        categoryId != null;
    final filtered = searching
        ? filterMasters(
            directory,
            query: search.text,
            categoryId: categoryId,
            city: city.text,
            area: area,
          )
        : pickDefaultMasters(directory);
    final areaChoices =
        (directory
            .where(
              (master) =>
                  city.text.trim().isEmpty ||
                  master.city.toLowerCase().contains(
                    city.text.trim().toLowerCase(),
                  ),
            )
            .expand(
              (master) => readStoredAreas({
                'areas': master.nearbyAreas,
                'area': master.area,
              }),
            )
            .where((name) => name.trim().isNotEmpty)
            .toSet()
            .toList()
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())));
    final visible = filtered.take(shown).toList();
    return Scaffold(
      appBar: AppPageBar(title: const Text('Masters')),
      bottomNavigationBar: const AppFooter(selected: 2),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          TextField(
            controller: search,
            onChanged: (_) => setState(() => shown = 10),
            decoration: const InputDecoration(
              hintText: 'Name, skill, or category',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: '',
            items: [
              const DropdownMenuItem(value: '', child: Text('All cities')),
              for (final place
                  in (directory
                      .map((master) => master.city.trim())
                      .where((place) => place.isNotEmpty)
                      .toSet()
                      .toList()
                    ..sort()))
                DropdownMenuItem(value: place, child: Text(place)),
            ],
            onChanged: (value) => setState(() {
              city.text = value ?? '';
              area = '';
              shown = 10;
            }),
            decoration: const InputDecoration(
              labelText: 'City',
              prefixIcon: Icon(AppIcons.physical),
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            key: ValueKey('area-${city.text}-$area'),
            initialValue: areaChoices.contains(area) ? area : '',
            items: [
              const DropdownMenuItem(value: '', child: Text('All areas')),
              for (final name in areaChoices)
                DropdownMenuItem(value: name, child: Text(name)),
            ],
            onChanged: (value) => setState(() {
              area = value ?? '';
              shown = 10;
            }),
            decoration: const InputDecoration(
              labelText: 'Area',
              prefixIcon: Icon(AppIcons.physical),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: const Text('All'),
                    selected: categoryId == null,
                    onSelected: (_) => setState(() {
                      categoryId = null;
                      shown = 10;
                    }),
                  ),
                ),
                for (final entry in masterCategoryNames.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(entry.value),
                      selected: categoryId == entry.key,
                      onSelected: (_) => setState(() {
                        categoryId = categoryId == entry.key ? null : entry.key;
                        shown = 10;
                      }),
                    ),
                  ),
                for (final skill in customExpertiseFilters(
                  directory.map((master) => master.skills),
                  masterCategoryNames,
                ))
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(skill),
                      selected: categoryId == skill,
                      onSelected: (_) => setState(() {
                        categoryId = categoryId == skill ? null : skill;
                        shown = 10;
                      }),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (!searching && live.isNotEmpty)
            Text(
              'A mix across subjects',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          if (visible.isEmpty || (loadError ?? '').trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                mastersEmptyReason(
                  loadError: loadError,
                  publishError: publishError,
                  searching: searching,
                  query: search.text,
                  loaded: live.length,
                ),
              ),
            )
          else if ((publishError ?? '').trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Your master card was not updated: $publishError'),
            ),
          for (final master in visible) _MasterCard(master: master),
          if (visible.length < filtered.length)
            TextButton(
              onPressed: () => setState(() => shown += 10),
              child: const Text('More masters'),
            ),
        ],
      ),
    );
  }
}

class _MasterCard extends StatelessWidget {
  const _MasterCard({required this.master});
  final PublicMaster master;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: ProfileAvatar(
              url: master.pictureUrl,
              name: master.name,
              radius: 24,
            ),
            title: Row(
              children: [
                Flexible(
                  child: Text(master.name, overflow: TextOverflow.ellipsis),
                ),
                if (master.verified)
                  const Icon(
                    Icons.verified,
                    color: Color(0xFF1A6B73),
                    size: 18,
                  ),
              ],
            ),
            subtitle: Text(
              '${master.categoryName} · ${master.skills.join(', ')}\n${master.experience.isEmpty ? '' : '${master.experience} · '}${master.area.isEmpty ? master.city : '${master.area}, ${master.city}'} · ${master.rating.toStringAsFixed(1)} · ${master.classCount} classes',
            ),
            isThreeLine: true,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => MasterPublicPage(master: master),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: MasterMessageButton(master: master),
          ),
        ],
      ),
    );
  }
}

class MasterPublicPage extends StatelessWidget {
  const MasterPublicPage({super.key, required this.master});
  final PublicMaster master;

  @override
  Widget build(BuildContext context) {
    final live = firestore
        .collection('listings')
        .where('creatorId', isEqualTo: master.id)
        .limit(20);
    return Scaffold(
      appBar: AppPageBar(title: Text(master.name)),
      bottomNavigationBar: const AppFooter(selected: 2),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              ProfileAvatar(
                url: master.pictureUrl,
                name: master.name,
                radius: 32,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            master.name,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        if (master.verified)
                          const Icon(Icons.verified, color: Color(0xFF1A6B73)),
                      ],
                    ),
                    Text('${master.categoryName} · ${master.city}'),
                    if (master.experience.isNotEmpty) Text(master.experience),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              FollowButton(masterId: master.id, masterName: master.name),
              MasterMessageButton(master: master),
              SharePosterButton(
                title: master.name,
                subtitle: master.categoryName,
                detail: master.city,
                link: masterShareLink(master.id),
                color: categoryStyleForId(master.categoryId).tint,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Classes', style: Theme.of(context).textTheme.titleMedium),
          if (master.id.startsWith('demo_'))
            Text('${master.classCount} classes in ${master.skills.join(', ')}.')
          else
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: live.snapshots(),
              builder: (context, snapshot) {
                final docs = (snapshot.data?.docs ?? [])
                    .where((doc) => isPubliclyListed(doc.data()))
                    .toList();
                if (docs.isEmpty) return const Text('No classes posted yet.');
                return Column(
                  children: [
                    for (final doc in docs)
                      ListTile(
                        title: Text(
                          (doc.data()['title'] ?? 'Class').toString(),
                        ),
                        subtitle: Text(
                          (doc.data()['city'] ?? 'Online').toString(),
                        ),
                        onTap: () => openMasterListing?.call(context, {
                          ...doc.data(),
                          'id': doc.id,
                        }),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

String directChatId(String a, String b) {
  final pair = [a, b]..sort();
  return '${pair[0]}__${pair[1]}';
}

class MasterMessageButton extends StatelessWidget {
  const MasterMessageButton({super.key, required this.master});

  final PublicMaster master;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: master.id.startsWith('demo_')
          ? () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Sample Masters cannot receive messages.'),
              ),
            )
          : () => openMasterMessage(context, master),
      icon: const Icon(AppIcons.messages),
      label: const Text('Message'),
    );
  }
}

Future<void> openMasterMessage(
  BuildContext context,
  PublicMaster master,
) async {
  if (!await requireLogin(context) || !context.mounted) return;
  final user = FirebaseAuth.instance.currentUser;
  if (user == null || user.uid == master.id) return;
  await Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => DirectChatPage(master: master)));
}

class DirectChatPage extends StatefulWidget {
  DirectChatPage({super.key, required PublicMaster master})
    : peerId = master.id,
      peerName = master.name;

  const DirectChatPage.forPeer({
    super.key,
    required this.peerId,
    required this.peerName,
  });

  final String peerId;
  final String peerName;

  @override
  State<DirectChatPage> createState() => _DirectChatPageState();
}

class _DirectChatPageState extends State<DirectChatPage> {
  final text = TextEditingController();
  bool sending = false;
  String? error;

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  String get chatId {
    final user = FirebaseAuth.instance.currentUser;
    return directChatId(user?.uid ?? '', widget.peerId);
  }

  DocumentReference<Map<String, dynamic>> get chat =>
      firestore.collection('direct_chats').doc(chatId);

  Future<void> send() async {
    final user = FirebaseAuth.instance.currentUser;
    final body = text.text.trim();
    if (user == null || body.isEmpty || sending) return;
    setState(() {
      sending = true;
      error = null;
    });
    try {
      final preview = {
        'updatedAt': FieldValue.serverTimestamp(),
        'lastText': body,
      };
      try {
        await chat.update(preview);
      } on FirebaseException catch (failure) {
        if (failure.code != 'not-found' &&
            failure.code != 'permission-denied') {
          rethrow;
        }
        final members = [user.uid, widget.peerId]..sort();
        await chat.set({...preview, 'members': members});
      }
      await chat.collection('messages').add({
        'authorId': user.uid,
        'text': body,
        'createdAt': FieldValue.serverTimestamp(),
      });
      await chat.collection('reads').doc(user.uid).set({
        'at': FieldValue.serverTimestamp(),
      });
      if (mounted) text.clear();
    } on FirebaseException catch (failure) {
      if (mounted) setState(() => error = failure.message ?? failure.code);
    } catch (_) {
      if (mounted) setState(() => error = 'Could not send. Try again.');
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      appBar: AppPageBar(title: Text(widget.peerName)),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: chat
                  .collection('messages')
                  .orderBy('createdAt', descending: true)
                  .limit(30)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Text(
                      'Messages will appear after the first message is sent.',
                    ),
                  );
                }
                final docs = snapshot.data?.docs ?? [];
                if (docs.isEmpty) {
                  return const Center(child: Text('Say hello.'));
                }
                return ListView.builder(
                  reverse: true,
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final data = docs[index].data();
                    final mine = data['authorId'] == user?.uid;
                    return ListTile(
                      title: Text(
                        (data['text'] ?? '').toString(),
                        textAlign: mine ? TextAlign.end : TextAlign.start,
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                children: [
                  if (error != null)
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: text,
                          decoration: const InputDecoration(
                            hintText: 'Message',
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: sending ? null : send,
                        icon: const Icon(Icons.send),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One inbox for conversations started by learners or Masters.
class MessagesPage extends StatelessWidget {
  const MessagesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) {
      return Scaffold(
        appBar: AppPageBar(title: const Text('Messages')),
        body: const Center(child: Text('Sign in to see your messages.')),
        bottomNavigationBar: const AppFooter(),
      );
    }
    return Scaffold(
      appBar: AppPageBar(title: const Text('Messages')),
      bottomNavigationBar: const AppFooter(),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: firestore
            .collection('direct_chats')
            .where('members', arrayContains: user.uid)
            .limit(80)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Could not load messages. Try again later.'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final chats = snapshot.data!.docs.toList()
            ..sort((a, b) {
              final left = a.data()['updatedAt'];
              final right = b.data()['updatedAt'];
              if (left is Timestamp && right is Timestamp) {
                return right.compareTo(left);
              }
              return 0;
            });
          if (chats.isEmpty) {
            return const Center(
              child: Text(
                'No conversations yet. Message a Master to start one.',
              ),
            );
          }
          return ListView.builder(
            itemCount: chats.length,
            itemBuilder: (context, index) {
              final chat = chats[index].data();
              final members =
                  (chat['members'] as List?)
                      ?.map((id) => id.toString())
                      .toList() ??
                  [];
              final peerId = members.where((id) => id != user.uid).firstOrNull;
              if (peerId == null) return const SizedBox.shrink();
              return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                future: firestore.collection('profiles').doc(peerId).get(),
                builder: (context, profile) {
                  final peerName = (profile.data?.data()?['name'] ?? 'Member')
                      .toString();
                  return ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.person_outline),
                    ),
                    title: Text(peerName),
                    subtitle: Text(
                      (chat['lastText'] ?? '').toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => DirectChatPage.forPeer(
                          peerId: peerId,
                          peerName: peerName,
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
