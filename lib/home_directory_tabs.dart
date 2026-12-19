import 'app_icons.dart';

import 'dart:math';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app_surfaces.dart';
import 'home_motion.dart';

import 'academy_shortcut.dart';
import 'app_theme.dart';
import 'home_actions.dart';
import 'summer_camps.dart';
import 'card_thumb.dart';
import 'home_catalogue.dart' show CourseCard;
import 'listing_pages.dart';
import 'listing_visibility.dart';
import 'madhura_board.dart' as board;
import 'nearby_home.dart';
import 'request_board.dart';
import 'requirements_page.dart';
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

List<Map<String, dynamic>> onlineTabListings(List<Map<String, dynamic>> items) {
  final rows = items.where((item) {
    if (isDemoListing(item) || isClassRequest(item)) return false;
    if (!isPubliclyListed(item)) return false;
    return board.listingFormat(item) == 'online' && inHomeWindow(item);
  }).toList();
  rows.sort((a, b) => daysUntilStart(a).compareTo(daysUntilStart(b)));
  return rows;
}

List<Map<String, dynamic>> demoTabListings(List<Map<String, dynamic>> items) {
  final rows = items.where((item) {
    if (!isDemoListing(item)) return false;
    if (!isPubliclyListed(item)) return false;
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
    if (!isPubliclyListed(item)) return false;
    final days = daysUntilStart(item);
    if (days < 0 || days > 15) return false;
    final listed = (item['city'] ?? '').toString();
    return city.isEmpty || listed.isEmpty || sameCity(listed, city);
  }).toList();
  rows.sort((a, b) => daysUntilStart(a).compareTo(daysUntilStart(b)));
  return rows;
}

const homeTabNames = [
  'Academy',
  'Online',
  'Physical',
  'Demo',
  'Request',
  'Events',
  'Summer Camp',
  'Requirement',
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

/// Home discovery tabs.
class HomeDirectoryTabs extends StatefulWidget {
  const HomeDirectoryTabs({
    super.key,
    required this.listings,
    required this.physicalCity,
    required this.eventCity,
    required this.onOpenListing,
    this.initialTab,
    this.onTabSelected,
    this.random,
    this.locate = true,
    this.previewAcademies,
    this.onAcademy,
  });

  final List<Map<String, dynamic>> listings;
  final String physicalCity;
  final String eventCity;
  final ValueChanged<Map<String, dynamic>> onOpenListing;

  /// Academy is the default; a saved selection can override it.
  final String? initialTab;
  final ValueChanged<String>? onTabSelected;
  final Random? random;
  final bool locate;
  final List<NearbyAcademy>? previewAcademies;

  /// Tests inject this. The Home button otherwise opens or creates an academy.
  final VoidCallback? onAcademy;

  @override
  State<HomeDirectoryTabs> createState() => _HomeDirectoryTabsState();
}

class _HomeDirectoryTabsState extends State<HomeDirectoryTabs>
    with AutomaticKeepAliveClientMixin {
  late final List<String> _tabs = [
    'Academy',
    ...([...homeTabNames]
      ..remove('Academy')
      ..shuffle(widget.random ?? Random())),
  ];
  late int _selected = _startIndex();
  GeoPointKm? _origin;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    if (widget.locate && directoryFirebaseReady()) {
      deviceOrigin(widget.physicalCity).then((value) {
        if (mounted) setState(() => _origin = value);
      });
    }
  }

  int _startIndex() {
    final requested = widget.initialTab;
    if (requested != null && _tabs.contains(requested)) {
      return _tabs.indexOf(requested);
    }
    return _tabs.indexOf('Academy');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final scheme = Theme.of(context).colorScheme;
    final selected = _tabs[_selected];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: ClockwiseCircleCarousel(
            children: [
              for (var index = 0; index < _tabs.length; index++)
                _DiscoveryCircle(
                  label: _tabs[index],
                  selected: _selected == index,
                  onTap: () {
                    if (_tabs[index] == 'Requirement') {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => RequirementsPage(
                            initialCity: widget.physicalCity,
                          ),
                        ),
                      );
                      return;
                    }
                    setState(() => _selected = index);
                    widget.onTabSelected?.call(_tabs[index]);
                    if (_tabs[index] == 'Academy') {
                      (widget.onAcademy ??
                          () => openAcademyShortcut(context))();
                    }
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Divider(height: 1, color: scheme.outlineVariant),
        const SizedBox(height: 10),
        if (selected == 'Online')
          _OnlineCards(
            items: onlineTabListings(widget.listings),
            onOpen: widget.onOpenListing,
          )
        else if (selected == 'Demo')
          _DemoCards(
            items: demoTabListings(widget.listings),
            onOpen: widget.onOpenListing,
          )
        else if (selected == 'Request')
          _RequestTab(listings: widget.listings, city: widget.physicalCity)
        else if (selected == 'Physical')
          _PhysicalTab(
            listings: widget.listings,
            city: widget.physicalCity,
            origin: _origin,
            onOpen: widget.onOpenListing,
          )
        else if (selected == 'Summer Camp')
          SummerCampsSection(city: widget.physicalCity)
        else if (selected == 'Academy')
          _AcademyTab(
            listings: widget.listings,
            city: widget.physicalCity,
            origin: _origin,
            preview: widget.previewAcademies,
            onAcademy: widget.onAcademy,
          )
        else
          _EventRows(
            items: eventTabListings(widget.listings, widget.eventCity),
            city: widget.eventCity,
            onOpen: widget.onOpenListing,
          ),
      ],
    );
  }
}

class _DiscoveryCircle extends StatelessWidget {
  const _DiscoveryCircle({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          EmbossedCircleButton(
            key: ValueKey('discovery-$label'),
            selected: selected,
            label: label,
            icon: switch (label) {
              'Academy' => AppIcons.academy,
              'Online' => AppIcons.online,
              'Physical' => AppIcons.physical,
              'Demo' => AppIcons.demo,
              'Request' => AppIcons.request,
              'Summer Camp' => AppIcons.summerCamp,
              'Requirement' => AppIcons.requirement,
              _ => AppIcons.events,
            },
            color: Color.lerp(_tabTint(label), _tabInk(label), .10)!,
            onTap: onTap,
          ),
          const SizedBox(height: 5),
          Container(
            width: 28,
            height: 3,
            decoration: BoxDecoration(
              color: selected ? _tabInk(label) : Colors.transparent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    ),
  );
}

class _OnlineCards extends StatelessWidget {
  const _OnlineCards({required this.items, required this.onOpen});

  final List<Map<String, dynamic>> items;
  final ValueChanged<Map<String, dynamic>> onOpen;

  @override
  Widget build(BuildContext context) {
    return PageWindow<Map<String, dynamic>>(
      localItems: items,
      remote: listingFirebaseReady(),
      loadRemote: (cursor) => fetchListingPage(
        listingsByType('online'),
        cursor,
        include: (item) => onlineTabListings([item]).isNotEmpty,
      ),
      idOf: (item) => (item['id'] ?? item['title'] ?? '').toString(),
      empty: const DirectoryEmpty(
        title: 'No online classes yet',
        message: 'Online sessions will show up here.',
        tint: Color(0xFFE9F1FF),
        icon: AppIcons.online,
      ),
      indexedItemBuilder: (item, index) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: CourseCard(
          data: item,
          shadeIndex: index,
          onTap: () => onOpen(item),
        ),
      ),
    );
  }
}

class _DemoCards extends StatelessWidget {
  const _DemoCards({required this.items, required this.onOpen});

  final List<Map<String, dynamic>> items;
  final ValueChanged<Map<String, dynamic>> onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return PageWindow<Map<String, dynamic>>(
      localItems: items,
      remote: listingFirebaseReady(),
      loadRemote: (cursor) => fetchListingPage(
        demoListingsQuery(),
        cursor,
        include: (item) => demoTabListings([item]).isNotEmpty,
      ),
      idOf: (item) => (item['id'] ?? item['title'] ?? '').toString(),
      empty: const DirectoryEmpty(
        title: 'No demo classes yet',
        message: 'Trial and demo sessions will show up here.',
        tint: Color(0xFFFFE1D1),
        icon: AppIcons.demo,
      ),
      indexedItemBuilder: (item, index) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => onOpen(item),
            child: Ink(
              decoration: BoxDecoration(
                gradient: AppDesign.cardGradient(index),
                borderRadius: BorderRadius.circular(18),
              ),
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  CardThumb(data: item, width: 58, height: 58),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (item['title'] ?? 'Demo class').toString(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${board.listingFormat(item) == 'online' ? 'Online' : 'Physical'} demo · ${listingWhenLabel(item)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_ios_rounded, size: 15),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EventRows extends StatelessWidget {
  const _EventRows({
    required this.items,
    required this.city,
    required this.onOpen,
  });

  final List<Map<String, dynamic>> items;
  final String city;
  final ValueChanged<Map<String, dynamic>> onOpen;

  @override
  Widget build(BuildContext context) {
    return PageWindow<Map<String, dynamic>>(
      localItems: items,
      remote: listingFirebaseReady(),
      loadRemote: (cursor) => fetchListingPage(
        listingsByType('event'),
        cursor,
        include: (item) =>
            isPubliclyListed(item) && eventTabListings([item], city).isNotEmpty,
      ),
      idOf: (item) => (item['id'] ?? item['title'] ?? '').toString(),
      empty: const DirectoryEmpty(
        title: 'No events coming up',
        message: 'Events in this city will show up here.',
        tint: Color(0xFFFFE8ED),
        icon: AppIcons.events,
      ),
      itemBuilder: (item) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: CardThumb(data: item, width: 72, height: 54),
        title: Text(
          (item['title'] ?? 'Event').toString(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          listingWhenLabel(item),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => onOpen(item),
      ),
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
        elevation: 2,
        shadowColor: const Color(0x18084E49),
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              children: [
                CardThumb(data: data),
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
  const _RequestTab({required this.listings, required this.city});

  final List<Map<String, dynamic>> listings;
  final String city;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final intro = Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Classes requested by learners',
            style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'Other learners can show interest, and Masters can start a requested class.',
            style: text.bodySmall?.copyWith(
              color: AppPalette.of(context).muted,
            ),
          ),
        ],
      ),
    );
    return PageWindow<Map<String, dynamic>>(
      localItems: requestListings(
        listings,
        city: city,
      ).where(isPubliclyListed).toList(),
      remote: listingFirebaseReady(),
      loadRemote: (cursor) => fetchListingPage(
        requestListingsQuery(),
        cursor,
        include: (item) =>
            isPubliclyListed(item) &&
            requestListings([item], city: city).isNotEmpty,
      ),
      idOf: (item) => (item['id'] ?? item['title'] ?? '').toString(),
      header: intro,
      empty: const DirectoryEmpty(
        title: 'No class requests yet',
        message: 'Learner requests will show up here.',
        tint: Color(0xFFFFF1D5),
        icon: AppIcons.broadcast,
      ),
      itemBuilder: (item) => RequestCard(data: item),
    );
  }
}

class _PhysicalTab extends StatelessWidget {
  const _PhysicalTab({
    required this.listings,
    required this.city,
    required this.origin,
    required this.onOpen,
  });

  final List<Map<String, dynamic>> listings;
  final String city;
  final GeoPointKm? origin;
  final ValueChanged<Map<String, dynamic>> onOpen;

  List<Map<String, dynamic>> _local() => [
    for (final session in rankPhysicalSessions(
      listings
          .where((item) => !isDemoListing(item) && isPubliclyListed(item))
          .toList(),
      today: DateTime.now(),
      origin: origin,
      city: city,
    ))
      session.data,
  ];

  @override
  Widget build(BuildContext context) {
    return PageWindow<Map<String, dynamic>>(
      localItems: _local(),
      remote: listingFirebaseReady(),
      loadRemote: (cursor) => fetchListingPage(
        listingsByType('physical'),
        cursor,
        include: (item) =>
            isPubliclyListed(item) &&
            !isDemoListing(item) &&
            rankPhysicalSessions(
              [item],
              today: DateTime.now(),
              origin: origin,
              city: city,
            ).isNotEmpty,
      ),
      idOf: (item) => (item['id'] ?? item['title'] ?? '').toString(),
      empty: const DirectoryEmpty(
        title: 'No physical classes nearby',
        message: 'In-person sessions near you will show up here.',
        tint: Color(0xFFE7F6EF),
        icon: AppIcons.physical,
      ),
      itemBuilder: (item) {
        final ranked = rankPhysicalSessions(
          [item],
          today: DateTime.now(),
          origin: origin,
          city: city,
        );
        if (ranked.isEmpty) return const SizedBox.shrink();
        return PhysicalTicketList(sessions: ranked, onOpen: onOpen);
      },
    );
  }
}

class _AcademyTab extends StatelessWidget {
  const _AcademyTab({
    required this.listings,
    required this.city,
    required this.origin,
    this.preview,
    this.onAcademy,
  });

  final List<Map<String, dynamic>> listings;
  final String city;
  final GeoPointKm? origin;
  final List<NearbyAcademy>? preview;
  final VoidCallback? onAcademy;

  @override
  Widget build(BuildContext context) {
    final rankedPreview = rankAcademies(
      preview ?? sampleNearbyAcademies(),
      origin: origin ?? cityCenter(city),
      city: city,
    );
    final remote = preview == null && listingFirebaseReady();
    return PageWindow<NearbyAcademy>(
      localItems: remote ? const [] : rankedPreview,
      remote: remote,
      loadRemote: (cursor) async {
        final page = await loadNearbyAcademyPage(startAfter: cursor);
        final ranked = rankAcademies(
          page.places,
          origin: origin ?? cityCenter(city),
          city: city,
        );
        return RemotePage(
          items: ranked,
          cursor: page.cursor,
          hasMore: page.hasMore,
        );
      },
      idOf: (place) => '${place.id}|${place.branchId}',
      empty: const DirectoryEmpty(
        title: 'No nearby academies with a location yet',
        message: 'Academies with a saved location will show up here.',
        tint: Color(0xFFFFF1CF),
        icon: AppIcons.academy,
      ),
      indexedItemBuilder: (place, index) {
        final photo = place.thumbUrl.isNotEmpty
            ? place.thumbUrl
            : place.imageUrl;
        final remotePhoto = photo.startsWith('http');
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFD4CAA8)),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: index.isEven
                  ? const [Color(0xFFFFF7DE), Color(0xFFF3DDAE)]
                  : const [Color(0xFFF0F6DF), Color(0xFFD1E5BD)],
            ),
          ),
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CardThumb(
                  imageRef: remotePhoto ? '' : photo,
                  url: remotePhoto ? photo : '',
                  categoryId: 'academy',
                  width: 72,
                  height: 54,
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
                    '${place.classCount} ${place.classCount == 1 ? 'class' : 'classes'}',
                    if (place.km != null)
                      '${formatDistance(place.km!)} ${origin == null ? 'from city centre' : 'away'}',
                  ].join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        NearbyAcademyPreview(place: place, listings: listings),
                  ),
                ),
              ),
              for (final post in academyBranchPosts(listings, place).take(2))
                Padding(
                  padding: const EdgeInsets.only(left: 82, bottom: 5),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Class: ${post['title'] ?? 'Untitled'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
            ],
          ),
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
            style: text.bodySmall?.copyWith(
              color: AppPalette.of(context).muted,
            ),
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
          style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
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
          color: AppDesign.gold,
          onPressed: onViewAll,
        ),
        const SizedBox(height: 12),
        if (preview.isEmpty)
          const DirectoryEmpty(
            title: 'No competitions coming up',
            message: 'New competitions in this city will show up here.',
            tint: Color(0xFFFFF1D5),
            icon: AppIcons.competitions,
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
            width: 59,
            height: 59,
            alignment: Alignment.center,
            decoration: AppDesign.coloredCircle(color),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppDesign.tealDark,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Color _tabTint(String tab) => switch (tab) {
  'Demo' => const Color(0xFFFFE1D1),
  'Request' => const Color(0xFFFFF1D5),
  'Physical' => AppDesign.mint,
  'Academy' => const Color(0xFFD3ECF8),
  'Events' => const Color(0xFFFFE8ED),
  _ => const Color(0xFFE9F1FF),
};

Color _tabInk(String tab) => switch (tab) {
  'Demo' => const Color(0xFF8B421A),
  'Request' => const Color(0xFF8A4B2F),
  'Physical' => const Color(0xFF1F6B45),
  'Academy' => const Color(0xFF1D4E89),
  'Events' => const Color(0xFF9A3D5C),
  _ => const Color(0xFF1D4E89),
};
