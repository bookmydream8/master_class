import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'card_thumb.dart';
import 'firestore_database.dart';
import 'madhura_board.dart' as board;
import 'nearby_home.dart';
import 'request_board.dart';
import 'seed/bangalore_demo.dart';

bool directoryFirebaseReady() {
  try {
    return Firebase.apps.isNotEmpty;
  } catch (_) {
    return false;
  }
}

/// Dated listings in the default Home window. Undated rows stay visible.
bool inHomeWindow(Map<String, dynamic> item) {
  final days = daysUntilStart(item);
  if (days >= 9999) return true;
  return days >= 0 && days <= 15;
}

List<Map<String, dynamic>> onlineTabListings(
  List<Map<String, dynamic>> items,
) {
  final rows = items.where((item) {
    if (isDemoListing(item) || isClassRequest(item)) return false;
    return board.listingFormat(item) == 'online' && inHomeWindow(item);
  }).toList();
  rows.sort((a, b) => daysUntilStart(a).compareTo(daysUntilStart(b)));
  return rows;
}

List<Map<String, dynamic>> demoTabListings(List<Map<String, dynamic>> items) {
  final rows = items.where((item) {
    if (!isDemoListing(item)) return false;
    final format = board.listingFormat(item);
    if (format == 'competition' || format == 'event') return false;
    return inHomeWindow(item);
  }).toList();
  rows.sort((a, b) => daysUntilStart(a).compareTo(daysUntilStart(b)));
  return rows;
}

List<Map<String, dynamic>> homeCompetitions(
  List<Map<String, dynamic>> items,
  String city,
) {
  final rows = items.where((item) {
    if (board.listingFormat(item) != 'competition') return false;
    final days = daysUntilStart(item);
    if (days < 0 || days > 60) return false;
    final listed = (item['city'] ?? '').toString();
    return city.isEmpty || listed.isEmpty || sameCity(listed, city);
  }).toList();
  rows.sort((a, b) => daysUntilStart(a).compareTo(daysUntilStart(b)));
  return rows;
}

List<Map<String, dynamic>> eventTabListings(
  List<Map<String, dynamic>> items,
  String city,
) {
  final rows = items.where((item) {
    if (board.listingFormat(item) != 'event') return false;
    final days = daysUntilStart(item);
    if (days < 0 || days > 15) return false;
    final listed = (item['city'] ?? '').toString();
    return city.isEmpty || listed.isEmpty || sameCity(listed, city);
  }).toList();
  rows.sort((a, b) => daysUntilStart(a).compareTo(daysUntilStart(b)));
  return rows;
}

const homeTabNames = [
  'Online',
  'Demo',
  'Request',
  'Physical',
  'Academy',
  'Events',
];

bool homeTabHasItems(
  String tab,
  List<Map<String, dynamic>> listings, {
  required String physicalCity,
  required String eventCity,
  bool academyHasItems = false,
}) {
  switch (tab) {
    case 'Online':
      return onlineTabListings(listings).isNotEmpty;
    case 'Demo':
      return demoTabListings(listings).isNotEmpty;
    case 'Request':
      return requestListings(listings, city: physicalCity).isNotEmpty;
    case 'Physical':
      return rankPhysicalSessions(
        listings.where((item) => !isDemoListing(item)).toList(),
        today: DateTime.now(),
        city: physicalCity,
      ).isNotEmpty;
    case 'Events':
      return eventTabListings(listings, eventCity).isNotEmpty;
    case 'Academy':
      return academyHasItems;
    default:
      return false;
  }
}

/// Picks a Home tab, preferring one that already has something to show.
String pickStartingTab({
  required Random random,
  required List<Map<String, dynamic>> listings,
  required String physicalCity,
  required String eventCity,
  bool academyHasItems = false,
}) {
  final filled = [
    for (final tab in homeTabNames)
      if (homeTabHasItems(
        tab,
        listings,
        physicalCity: physicalCity,
        eventCity: eventCity,
        academyHasItems: academyHasItems,
      ))
        tab,
  ];
  final pool = filled.isEmpty ? homeTabNames : filled;
  return pool[random.nextInt(pool.length)];
}

/// Home discovery. Tabs are Online, Demo, Request, Physical, Academy, and Events.
class HomeDirectoryTabs extends StatefulWidget {
  const HomeDirectoryTabs({
    super.key,
    required this.listings,
    required this.physicalCity,
    required this.eventCity,
    required this.onOpenListing,
    this.initialTab,
    this.random,
    this.locate = true,
    this.previewAcademies,
  });

  final List<Map<String, dynamic>> listings;
  final String physicalCity;
  final String eventCity;
  final ValueChanged<Map<String, dynamic>> onOpenListing;

  /// When set, tests and screenshots open this tab instead of a random one.
  final String? initialTab;
  final Random? random;
  final bool locate;
  final List<NearbyAcademy>? previewAcademies;

  @override
  State<HomeDirectoryTabs> createState() => _HomeDirectoryTabsState();
}

class _HomeDirectoryTabsState extends State<HomeDirectoryTabs> {
  static const _tabs = homeTabNames;
  late int _selected = _startIndex();
  bool _choseRandomly = false;
  bool _locked = false;
  bool _expanded = false;
  GeoPointKm? _origin;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _requests;
  late Future<List<NearbyAcademy>> _academies = _loadAcademies();
  final _tabKeys = List.generate(_tabs.length, (_) => GlobalKey());

  @override
  void initState() {
    super.initState();
    if (widget.locate && directoryFirebaseReady()) {
      deviceOrigin(widget.physicalCity).then((value) {
        if (mounted) setState(() => _origin = value);
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealTab());
  }

  int _startIndex() {
    final requested = widget.initialTab;
    if (requested != null && _tabs.contains(requested)) {
      return _tabs.indexOf(requested);
    }
    _choseRandomly = true;
    final academyKnown =
        widget.previewAcademies != null || !directoryFirebaseReady();
    final name = pickStartingTab(
      random: widget.random ?? Random(),
      listings: widget.listings,
      physicalCity: widget.physicalCity,
      eventCity: widget.eventCity,
      academyHasItems:
          academyKnown &&
          (widget.previewAcademies?.isNotEmpty ??
              sampleNearbyAcademies().isNotEmpty),
    );
    return _tabs.indexOf(name);
  }

  void _revealTab() {
    final context = _tabKeys[_selected].currentContext;
    if (context == null) return;
    Scrollable.ensureVisible(
      context,
      alignment: 0.8,
      duration: Duration.zero,
    );
  }

  @override
  void didUpdateWidget(covariant HomeDirectoryTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.physicalCity != widget.physicalCity) {
      _academies = _loadAcademies();
    }
  }

  Future<List<NearbyAcademy>> _loadAcademies() async {
    final preview = widget.previewAcademies;
    if (preview != null) return preview;
    try {
      if (!directoryFirebaseReady()) {
        final ranked = rankAcademies(
          sampleNearbyAcademies(),
          origin: cityCenter(widget.physicalCity),
          city: widget.physicalCity,
        );
        final seen = <String>{};
        return ranked.where((place) => seen.add(place.id)).toList();
      }
      final origin = await deviceOrigin(widget.physicalCity);
      final places = await loadNearbyAcademies();
      final ranked = rankAcademies(
        places,
        origin: origin,
        city: widget.physicalCity,
      );
      final seen = <String>{};
      final placesWithLocation = ranked
          .where((place) => seen.add(place.id))
          .toList();
      if (placesWithLocation.isNotEmpty &&
          _choseRandomly &&
          !_locked &&
          !homeTabHasItems(
            _tabs[_selected],
            widget.listings,
            physicalCity: widget.physicalCity,
            eventCity: widget.eventCity,
          )) {
        _selected = _tabs.indexOf('Academy');
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() {});
            _revealTab();
          }
        });
      }
      return placesWithLocation;
    } catch (_) {
      return const [];
    }
  }

  List<Map<String, dynamic>> _mergedRequests(
    List<Map<String, dynamic>> remote,
  ) {
    final byId = <String, Map<String, dynamic>>{};
    for (final item in widget.listings.where(isClassRequest)) {
      final id = (item['id'] ?? item['title'] ?? '').toString();
      byId[id] = item;
    }
    for (final item in remote) {
      byId[(item['id'] ?? '').toString()] = item;
    }
    return requestListings(byId.values, city: widget.physicalCity);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected = _tabs[_selected];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var index = 0; index < _tabs.length; index++)
                KeyedSubtree(
                  key: _tabKeys[index],
                  child: _TabButton(
                  label: _tabs[index],
                  selected: _selected == index,
                  color: _tabTint(_tabs[index]),
                  ink: _tabInk(_tabs[index]),
                  onTap: () {
                    _locked = true;
                    setState(() {
                      _selected = index;
                      _expanded = false;
                    });
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => _revealTab(),
                    );
                  },
                ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Divider(height: 1, color: scheme.outlineVariant),
        const SizedBox(height: 10),
        if (selected == 'Online')
          _ClassCards(
            items: onlineTabListings(widget.listings),
            expanded: _expanded,
            tint: _tabTint('Online'),
            emptyTitle: 'No online classes yet',
            emptyMessage: 'Online sessions will show up here.',
            icon: Icons.laptop_mac_outlined,
            onOpen: widget.onOpenListing,
            onToggle: () => setState(() => _expanded = !_expanded),
          )
        else if (selected == 'Demo')
          _ClassCards(
            items: demoTabListings(widget.listings),
            expanded: _expanded,
            tint: _tabTint('Demo'),
            emptyTitle: 'No demo classes yet',
            emptyMessage: 'Trial and demo sessions will show up here.',
            icon: Icons.play_circle_outline,
            badge: 'Demo',
            onOpen: widget.onOpenListing,
            onToggle: () => setState(() => _expanded = !_expanded),
          )
        else if (selected == 'Request')
          _RequestTab(
            listings: widget.listings,
            city: widget.physicalCity,
            expanded: _expanded,
            onToggle: () => setState(() => _expanded = !_expanded),
            requests: _requests,
            onListen: (stream) => _requests = stream,
            merge: _mergedRequests,
          )
        else if (selected == 'Physical')
          _PhysicalTab(
            listings: widget.listings,
            city: widget.physicalCity,
            origin: _origin,
            expanded: _expanded,
            onOpen: widget.onOpenListing,
            onToggle: () => setState(() => _expanded = !_expanded),
          )
        else if (selected == 'Academy')
          _AcademyTab(
            academies: _academies,
            expanded: _expanded,
            onToggle: () => setState(() => _expanded = !_expanded),
          )
        else
          _ClassCards(
            items: eventTabListings(widget.listings, widget.eventCity),
            expanded: _expanded,
            tint: _tabTint('Events'),
            emptyTitle: 'No events coming up',
            emptyMessage: 'Events in this city will show up here.',
            icon: Icons.event_outlined,
            badge: 'Event',
            onOpen: widget.onOpenListing,
            onToggle: () => setState(() => _expanded = !_expanded),
          ),
      ],
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.label,
    required this.selected,
    required this.color,
    required this.ink,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final Color ink;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Material(
        color: selected ? color : Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Text(
              label,
              style: TextStyle(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? ink : AppPalette.of(context).ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ClassCards extends StatelessWidget {
  const _ClassCards({
    required this.items,
    required this.expanded,
    required this.tint,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.icon,
    required this.onOpen,
    required this.onToggle,
    this.badge,
  });

  final List<Map<String, dynamic>> items;
  final bool expanded;
  final Color tint;
  final String emptyTitle;
  final String emptyMessage;
  final IconData icon;
  final ValueChanged<Map<String, dynamic>> onOpen;
  final VoidCallback onToggle;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return DirectoryEmpty(
        title: emptyTitle,
        message: emptyMessage,
        tint: tint,
        icon: icon,
      );
    }
    final visible = expanded ? items : items.take(3);
    return Column(
      children: [
        for (final item in visible)
          _PastelClassCard(
            data: item,
            tint: tint,
            badge: badge,
            onTap: () => onOpen(item),
          ),
        if (items.length > 3)
          TextButton(
            onPressed: onToggle,
            child: Text(expanded ? 'Fewer' : 'More'),
          ),
      ],
    );
  }
}

class _PastelClassCard extends StatelessWidget {
  const _PastelClassCard({
    required this.data,
    required this.tint,
    required this.onTap,
    this.badge,
  });

  final Map<String, dynamic> data;
  final Color tint;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final title = (data['title'] ?? 'Class').toString();
    final master = (data['creatorName'] ?? 'Master').toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: tint,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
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
                        if (badge != null)
                          Text(
                            badge!,
                            style: text.labelSmall?.copyWith(
                              color: AppPalette.of(context).onAccentSoft,
                            ),
                          ),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall,
                        ),
                        Text(
                          '$master · ${listingWhenLabel(data)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(
                            color: AppPalette.of(context).muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
        ),
      ),
    );
  }
}

class _RequestTab extends StatelessWidget {
  const _RequestTab({
    required this.listings,
    required this.city,
    required this.expanded,
    required this.onToggle,
    required this.requests,
    required this.onListen,
    required this.merge,
  });

  final List<Map<String, dynamic>> listings;
  final String city;
  final bool expanded;
  final VoidCallback onToggle;
  final Stream<QuerySnapshot<Map<String, dynamic>>>? requests;
  final ValueChanged<Stream<QuerySnapshot<Map<String, dynamic>>>> onListen;
  final List<Map<String, dynamic>> Function(List<Map<String, dynamic>> remote)
  merge;

  @override
  Widget build(BuildContext context) {
    if (!directoryFirebaseReady()) {
      return _RequestList(
        items: merge(const []),
        expanded: expanded,
        onToggle: onToggle,
      );
    }
    final stream = requests ??
        firestore
            .collection('listings')
            .where('listing_kind', isEqualTo: 'class_request')
            .limit(80)
            .snapshots();
    if (requests == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => onListen(stream));
    }
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError && !snapshot.hasData) {
          return _RequestList(
            items: merge(const []),
            expanded: expanded,
            onToggle: onToggle,
          );
        }
        final remote = <Map<String, dynamic>>[
          for (final doc in snapshot.data?.docs ??
              const <QueryDocumentSnapshot<Map<String, dynamic>>>[])
            {...doc.data(), 'id': doc.id},
        ];
        return _RequestList(
          items: merge(remote),
          expanded: expanded,
          onToggle: onToggle,
        );
      },
    );
  }
}

class _RequestList extends StatelessWidget {
  const _RequestList({
    required this.items,
    required this.expanded,
    required this.onToggle,
  });

  final List<Map<String, dynamic>> items;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const DirectoryEmpty(
        title: 'No class requests yet',
        message: 'When learners ask for a class, it will show up here.',
        tint: Color(0xFFFFF1D5),
        icon: Icons.campaign_outlined,
      );
    }
    final visible = expanded ? items : items.take(3);
    return Column(
      children: [
        for (final item in visible) RequestCard(data: item),
        if (items.length > 3)
          TextButton(
            onPressed: onToggle,
            child: Text(expanded ? 'Fewer' : 'More'),
          ),
      ],
    );
  }
}

class _PhysicalTab extends StatelessWidget {
  const _PhysicalTab({
    required this.listings,
    required this.city,
    required this.origin,
    required this.expanded,
    required this.onOpen,
    required this.onToggle,
  });

  final List<Map<String, dynamic>> listings;
  final String city;
  final GeoPointKm? origin;
  final bool expanded;
  final ValueChanged<Map<String, dynamic>> onOpen;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final sessions = rankPhysicalSessions(
      listings.where((item) => !isDemoListing(item)).toList(),
      today: DateTime.now(),
      origin: origin,
      city: city,
    );
    if (sessions.isEmpty) {
      return const DirectoryEmpty(
        title: 'No physical classes nearby',
        message: 'In-person sessions near you will show up here.',
        tint: Color(0xFFE7F6EF),
        icon: Icons.place_outlined,
      );
    }
    final visible = expanded ? sessions : sessions.take(3).toList();
    return Column(
      children: [
        PhysicalTicketList(sessions: visible, onOpen: onOpen),
        if (sessions.length > 3)
          TextButton(
            onPressed: onToggle,
            child: Text(expanded ? 'Fewer' : 'More'),
          ),
      ],
    );
  }
}

class _AcademyTab extends StatelessWidget {
  const _AcademyTab({
    required this.academies,
    required this.expanded,
    required this.onToggle,
  });

  final Future<List<NearbyAcademy>> academies;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<NearbyAcademy>>(
      future: academies,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const DirectoryEmpty(
            title: 'Could not load academies',
            message: 'Try again in a moment.',
            tint: Color(0xFFD3ECF8),
            icon: Icons.account_balance_outlined,
          );
        }
        if (!snapshot.hasData) {
          return const LinearProgressIndicator(minHeight: 2);
        }
        final places = snapshot.data!;
        if (places.isEmpty) {
          return const DirectoryEmpty(
            title: 'No nearby academies with a location yet',
            message: 'Academies with a saved location will show up here.',
            tint: Color(0xFFD3ECF8),
            icon: Icons.account_balance_outlined,
          );
        }
        final visible = expanded ? places : places.take(3).toList();
        return Column(
          children: [
            for (final place in visible)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CardThumb(
                  url: place.imageUrl,
                  categoryId: 'masters',
                  width: 48,
                  height: 48,
                  radius: 10,
                ),
                title: Text(
                  place.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  [
                    if (place.branchName.isNotEmpty) place.branchName,
                    if (place.city.isNotEmpty) place.city,
                    if (place.km != null) formatDistance(place.km!),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => NearbyAcademyPreview(place: place),
                  ),
                ),
              ),
            if (places.length > 3)
              TextButton(
                onPressed: onToggle,
                child: Text(expanded ? 'Fewer' : 'More'),
              ),
          ],
        );
      },
    );
  }
}

class DirectoryEmpty extends StatelessWidget {
  const DirectoryEmpty({
    super.key,
    required this.title,
    required this.message,
    required this.tint,
    required this.icon,
  });

  final String title;
  final String message;
  final Color tint;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppPalette.of(context).wellInk),
          const SizedBox(height: 8),
          Text(title, textAlign: TextAlign.center, style: text.titleSmall),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: AppPalette.of(context).muted),
          ),
        ],
      ),
    );
  }
}

/// Competitions sit outside the Home tabs, with a circular View all.
class HomeCompetitionsBand extends StatelessWidget {
  const HomeCompetitionsBand({
    super.key,
    required this.listings,
    required this.city,
    required this.onOpen,
    required this.onViewAll,
  });

  final List<Map<String, dynamic>> listings;
  final String city;
  final ValueChanged<Map<String, dynamic>> onOpen;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final items = homeCompetitions(listings, city);
    final preview = items.take(3).toList();
    return Column(
      children: [
        Text(
          'Upcoming competitions',
          textAlign: TextAlign.center,
          style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          'Open to learners in this city',
          textAlign: TextAlign.center,
          style: text.bodySmall?.copyWith(color: AppPalette.of(context).muted),
        ),
        const SizedBox(height: 10),
        CircleLabelButton(
          label: 'View all',
          color: const Color(0xFFD38B34),
          onPressed: onViewAll,
        ),
        const SizedBox(height: 12),
        if (preview.isEmpty)
          const DirectoryEmpty(
            title: 'No competitions coming up',
            message: 'New competitions in this city will show up here.',
            tint: Color(0xFFFFF1D5),
            icon: Icons.emoji_events_outlined,
          )
        else
          for (final item in preview)
            _PastelClassCard(
              data: item,
              tint: const Color(0xFFFFF1D5),
              badge: 'Competition',
              onTap: () => onOpen(item),
            ),
      ],
    );
  }
}

class CircleLabelButton extends StatelessWidget {
  const CircleLabelButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.color,
  });

  final String label;
  final VoidCallback onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: Container(
            width: 84,
            height: 84,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: .75)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  offset: Offset(3, 4),
                  blurRadius: 8,
                ),
                BoxShadow(
                  color: Colors.white70,
                  offset: Offset(-2, -2),
                  blurRadius: 6,
                ),
              ],
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Color _tabTint(String tab) => switch (tab) {
  'Demo' => const Color(0xFFE4D6FB),
  'Request' => const Color(0xFFFFF1D5),
  'Physical' => const Color(0xFFE7F6EF),
  'Academy' => const Color(0xFFD3ECF8),
  'Events' => const Color(0xFFFFE8ED),
  _ => const Color(0xFFE9F1FF),
};

Color _tabInk(String tab) => switch (tab) {
  'Demo' => const Color(0xFF4526AA),
  'Request' => const Color(0xFF8A4B2F),
  'Physical' => const Color(0xFF1F6B45),
  'Academy' => const Color(0xFF1D4E89),
  'Events' => const Color(0xFF9A3D5C),
  _ => const Color(0xFF1D4E89),
};
