import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'catalogue_pages.dart';
import 'firestore_database.dart';
import 'madhura_board.dart' as board;
import 'masters_page.dart';
import 'nearby_home.dart';
import 'request_board.dart';
import 'seed/bangalore_demo.dart';

/// Compact Home directory. Each tab opens four previews before expanding.
class HomeDirectoryTabs extends StatefulWidget {
  const HomeDirectoryTabs({
    super.key,
    required this.listings,
    required this.physicalCity,
    required this.eventCity,
    required this.onOpenListing,
  });

  final List<Map<String, dynamic>> listings;
  final String physicalCity;
  final String eventCity;
  final ValueChanged<Map<String, dynamic>> onOpenListing;

  @override
  State<HomeDirectoryTabs> createState() => _HomeDirectoryTabsState();
}

class _HomeDirectoryTabsState extends State<HomeDirectoryTabs> {
  static const _tabs = [
    'Academy',
    'Competitions',
    'Classes',
    'Masters',
    'Events',
  ];
  late Future<List<NearbyAcademy>> _academies;
  Future<Map<String, PublicMaster>>? _masters;
  Future<List<Map<String, dynamic>>>? _windowListings;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _requests;
  int _selected = 0;
  int _classChoice = 0;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _academies = _loadNearbyAcademies();
  }

  Future<List<NearbyAcademy>> _loadNearbyAcademies() async {
    final originFuture = deviceOrigin(widget.physicalCity);
    final placesFuture = loadNearbyAcademies();
    final origin = await originFuture;
    final places = await placesFuture;
    final ranked = rankAcademies(
      places,
      origin: origin,
      city: widget.physicalCity,
    );
    final seen = <String>{};
    return ranked.where((place) => seen.add(place.id)).toList();
  }

  @override
  void didUpdateWidget(covariant HomeDirectoryTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.physicalCity != widget.physicalCity) {
      _academies = _loadNearbyAcademies();
    }
  }

  Future<Map<String, PublicMaster>> _loadMasters() => firestore
      .collection('master_profiles')
      .limit(80)
      .get()
      .then(
        (snap) => {
          for (final doc in snap.docs)
            doc.id: publicMasterFromMap(doc.id, doc.data()),
        },
      );

  Future<List<Map<String, dynamic>>> _loadWindowListings() {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    final end = start.add(const Duration(days: 15));
    String dateKey(DateTime date) =>
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    return firestore
        .collection('listings')
        .where('start_date', isGreaterThanOrEqualTo: dateKey(start))
        .where('start_date', isLessThanOrEqualTo: dateKey(end))
        .limit(200)
        .get()
        .then(
          (snap) => [
            for (final doc in snap.docs) {...doc.data(), 'id': doc.id},
          ],
        );
  }

  bool _cityMatches(Map<String, dynamic> item, String city) {
    final listedCity = (item['city'] ?? '').toString().trim();
    return city.isEmpty || listedCity.isEmpty || sameCity(listedCity, city);
  }

  List<Map<String, dynamic>> _upcoming(
    String tab,
    List<Map<String, dynamic>> listings,
  ) {
    final items = listings.where((item) {
      final format = board.listingFormat(item);
      final days = daysUntilStart(item);
      if (days < 0 || days > 15) return false;
      if (tab == 'Competitions') {
        return format == 'competition' &&
            _cityMatches(item, widget.physicalCity);
      }
      if (tab == 'Events') {
        return format == 'event' && _cityMatches(item, widget.eventCity);
      }
      if (tab == 'Classes' || tab == 'Masters') {
        return format == 'online' ||
            (format == 'physical' && _cityMatches(item, widget.physicalCity));
      }
      return false;
    }).toList();
    items.sort((a, b) => daysUntilStart(a).compareTo(daysUntilStart(b)));
    return items;
  }

  Widget _rows<T>(List<T> items, Widget Function(T) row) {
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          _selected == 0
              ? 'No nearby academies with a location yet.'
              : _selected == 2 && _classChoice == 1
              ? 'No recent class requests.'
              : _selected == 2
              ? 'No demo classes start in the next 15 days.'
              : 'Nothing starts in the next 15 days.',
          textAlign: TextAlign.center,
        ),
      );
    }
    final visible = _expanded ? items : items.take(4);
    return Column(
      children: [
        for (final item in visible) row(item),
        if (items.length > 4)
          TextButton.icon(
            onPressed: () => setState(() => _expanded = !_expanded),
            icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
            label: Text(_expanded ? 'Fewer' : 'More'),
          ),
      ],
    );
  }

  Widget _academyRows() => FutureBuilder(
    future: _academies,
    builder: (context, snapshot) {
      if (snapshot.hasError) return const Text('Could not load academies.');
      if (!snapshot.hasData) return const LinearProgressIndicator();
      return _rows(snapshot.data!, (place) {
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.account_balance_outlined),
          title: Text(place.name, maxLines: 1, overflow: TextOverflow.ellipsis),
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
        );
      });
    },
  );

  Widget _listingRows(String tab, List<Map<String, dynamic>> listings) =>
      _rows(_upcoming(tab, listings), (item) {
        final title = (item['title'] ?? tab).toString();
        final city = (item['city'] ?? '').toString();
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(switch (tab) {
            'Competitions' => Icons.emoji_events_outlined,
            'Events' => Icons.event_outlined,
            _ => Icons.school_outlined,
          }),
          title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            '${listingWhenLabel(item)}${city.isEmpty ? '' : ' · $city'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => widget.onOpenListing(item),
        );
      });

  Widget _classRows(List<Map<String, dynamic>> listings) {
    final classes = _upcoming('Classes', listings);
    final demos = classes.where(isDemoListing).toList();
    final online = classes
        .where((item) => board.listingFormat(item) == 'online')
        .toList();
    final physical = classes
        .where((item) => board.listingFormat(item) == 'physical')
        .toList();
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final option in const [(0, 'Demo'), (1, 'Requests')])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(option.$2),
                    selected: _classChoice == option.$1,
                    onSelected: (_) => setState(() {
                      _classChoice = option.$1;
                      _expanded = false;
                      if (_classChoice == 1) {
                        _requests ??= firestore
                            .collection('listings')
                            .where('listing_kind', isEqualTo: 'class_request')
                            .limit(100)
                            .snapshots();
                      }
                    }),
                  ),
                ),
              if (online.isNotEmpty)
                TextButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AllClassesPage(
                        listings: online,
                        initialClassType: 'online',
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.language_outlined, size: 17),
                  label: const Text('Online'),
                ),
              if (physical.isNotEmpty)
                TextButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => UpcomingPhysicalPage(
                        listings: physical,
                        city: widget.physicalCity,
                        onOpen: widget.onOpenListing,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.location_on_outlined, size: 17),
                  label: const Text('Nearby Physical'),
                ),
            ],
          ),
        ),
        if (_classChoice == 0)
          _listingRows('Classes', demos)
        else
          _requestRows(),
      ],
    );
  }

  Widget _requestRows() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: _requests,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Text('Could not load class requests.');
      }
      if (!snapshot.hasData) return const LinearProgressIndicator();
      final cutoff = DateTime.now().toUtc().subtract(const Duration(days: 15));
      final requests = <Map<String, dynamic>>[];
      for (final doc in snapshot.data!.docs) {
        final data = doc.data();
        final created = DateTime.tryParse((data['createdAt'] ?? '').toString());
        if (created == null || created.toUtc().isBefore(cutoff)) continue;
        if (data['request_mode'] == 'physical' &&
            !_cityMatches(data, widget.physicalCity)) {
          continue;
        }
        requests.add({...data, 'id': doc.id});
      }
      return _rows(
        requestListings(requests),
        (item) => RequestCard(data: item),
      );
    },
  );

  Widget _masterRows(List<Map<String, dynamic>> listings) {
    final upcoming = _upcoming('Masters', listings);
    final byMaster = <String, List<Map<String, dynamic>>>{};
    for (final item in upcoming) {
      final id = (item['creatorId'] ?? '').toString();
      if (id.isNotEmpty) byMaster.putIfAbsent(id, () => []).add(item);
    }
    return FutureBuilder(
      future: _masters,
      builder: (context, snapshot) {
        final profiles = snapshot.data ?? const <String, PublicMaster>{};
        final ids = byMaster.keys.toList()
          ..sort(
            (a, b) =>
                daysUntilStart(byMaster[a]!.first)
                    .compareTo(daysUntilStart(byMaster[b]!.first)),
          );
        return _rows(ids, (id) {
          final master = profiles[id];
          final first = byMaster[id]!.first;
          final name =
              master?.name ?? (first['creatorName'] ?? 'Master').toString();
          return ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.workspace_premium_outlined),
            title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              '${byMaster[id]!.length} upcoming ${byMaster[id]!.length == 1 ? 'class' : 'classes'} · ${listingWhenLabel(first)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => master == null
                ? widget.onOpenListing(first)
                : Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => MasterPublicPage(master: master),
                    ),
                  ),
          );
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected = _tabs[_selected];
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var index = 0; index < _tabs.length; index++)
                InkWell(
                  onTap: () => setState(() {
                    _selected = index;
                    _expanded = false;
                    if (index == 2) _classChoice = 0;
                    if (index != 0) {
                      _windowListings ??= _loadWindowListings();
                    }
                    if (index == 3) _masters ??= _loadMasters();
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: _selected == index
                              ? scheme.primary
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                    ),
                    child: Text(
                      _tabs[index],
                      style: TextStyle(
                        fontWeight: _selected == index
                            ? FontWeight.bold
                            : FontWeight.w500,
                        color: _selected == index
                            ? scheme.primary
                            : scheme.onSurface,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (_selected != 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _selected == 2 && _classChoice == 1
                  ? 'Requests from the last 15 days'
                  : 'Next 15 days',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
        if (selected == 'Academy')
          _academyRows()
        else
          FutureBuilder(
            future: _windowListings,
            builder: (context, snapshot) {
              final merged = <String, Map<String, dynamic>>{};
              for (var index = 0; index < widget.listings.length; index++) {
                final item = widget.listings[index];
                final id = (item['id'] ?? '').toString();
                merged[id.isEmpty ? 'seed_$index' : id] = item;
              }
              for (final item
                  in snapshot.data ?? const <Map<String, dynamic>>[]) {
                merged[item['id'].toString()] = item;
              }
              final listings = merged.values.toList();
              return selected == 'Masters'
                  ? _masterRows(listings)
                  : selected == 'Classes'
                  ? _classRows(listings)
                  : _listingRows(selected, listings);
            },
          ),
      ],
    );
  }
}
