import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import 'academy.dart';
import 'app_theme.dart';
import 'firestore_database.dart';
import 'madhura_board.dart' show listingFormat, listingPrice;
import 'pinned_logo_header.dart';

class GeoPointKm {
  const GeoPointKm(this.lat, this.lng);
  final double lat;
  final double lng;
}

class NearbyAcademy {
  const NearbyAcademy({
    required this.id,
    required this.name,
    required this.branchName,
    required this.city,
    required this.classCount,
    required this.lat,
    required this.lng,
    this.km,
  });

  final String id;
  final String name;
  final String branchName;
  final String city;
  final int classCount;
  final double lat;
  final double lng;
  final double? km;

  NearbyAcademy copyWith({double? km}) => NearbyAcademy(
    id: id,
    name: name,
    branchName: branchName,
    city: city,
    classCount: classCount,
    lat: lat,
    lng: lng,
    km: km ?? this.km,
  );
}

class NearbySession {
  const NearbySession({required this.data, required this.when, this.km});

  final Map<String, dynamic> data;
  final DateTime when;
  final double? km;
}

const nearbyPageSize = 20;

double haversineKm(double lat1, double lng1, double lat2, double lng2) {
  const earth = 6371.0;
  double rad(double degrees) => degrees * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  return earth * 2 * math.asin(math.sqrt(a.clamp(0, 1)));
}

String formatDistance(double km) {
  if (km < 1) return '${(km * 1000).round()} m';
  return '${km.toStringAsFixed(1)} km';
}

String cityKey(String value) => switch (value.trim().toLowerCase()) {
  'bengaluru' => 'bangalore',
  final other => other,
};

GeoPointKm? cityCenter(String city) => switch (cityKey(city)) {
  'bangalore' => const GeoPointKm(12.9716, 77.5946),
  'mumbai' => const GeoPointKm(19.0760, 72.8777),
  'delhi' => const GeoPointKm(28.6139, 77.2090),
  'hyderabad' => const GeoPointKm(17.3850, 78.4867),
  'chennai' => const GeoPointKm(13.0827, 80.2707),
  'pune' => const GeoPointKm(18.5204, 73.8567),
  'kolkata' => const GeoPointKm(22.5726, 88.3639),
  _ => null,
};

bool sameCity(String left, String right) =>
    cityKey(left).isNotEmpty && cityKey(left) == cityKey(right);

List<NearbyAcademy> rankAcademies(
  List<NearbyAcademy> places, {
  GeoPointKm? origin,
  String city = '',
  double? radiusKm,
}) {
  final ranked = [
    for (final place in places)
      place.copyWith(
        km: origin == null
            ? place.km
            : haversineKm(origin.lat, origin.lng, place.lat, place.lng),
      ),
  ];
  final filtered = ranked.where((place) {
    if (radiusKm != null && place.km != null && place.km! > radiusKm) {
      return false;
    }
    if (origin == null && city.isNotEmpty && !sameCity(place.city, city)) {
      return false;
    }
    return true;
  }).toList();
  filtered.sort((a, b) {
    final left = a.km ?? double.infinity;
    final right = b.km ?? double.infinity;
    final byDistance = left.compareTo(right);
    if (byDistance != 0) return byDistance;
    return a.name.compareTo(b.name);
  });
  return filtered;
}

DateTime? listingStart(Map<String, dynamic> data) =>
    DateTime.tryParse((data['start_date'] ?? '').toString());

bool isUpcomingPhysical(Map<String, dynamic> data, DateTime today) {
  if (listingFormat(data) != 'physical') return false;
  final kind = (data['listing_kind'] ?? data['type'] ?? '').toString();
  if (kind == 'event' || kind == 'competition' || kind == 'class_request') {
    return false;
  }
  final start = listingStart(data);
  if (start == null) return false;
  final day = DateTime(start.year, start.month, start.day);
  final begin = DateTime(today.year, today.month, today.day);
  final end = begin.add(const Duration(days: 15));
  return !day.isBefore(begin) && !day.isAfter(end);
}

List<NearbySession> rankPhysicalSessions(
  List<Map<String, dynamic>> listings, {
  required DateTime today,
  GeoPointKm? origin,
  String city = '',
  double? radiusKm,
}) {
  final sessions = <NearbySession>[];
  for (final data in listings) {
    if (!isUpcomingPhysical(data, today)) continue;
    final lat = (data['lat'] as num?)?.toDouble();
    final lng = (data['lng'] as num?)?.toDouble();
    final km = origin != null && lat != null && lng != null
        ? haversineKm(origin.lat, origin.lng, lat, lng)
        : null;
    final inCity = sameCity((data['city'] ?? '').toString(), city);
    if (radiusKm != null && km != null && km > radiusKm && !inCity) continue;
    if (origin == null && city.isNotEmpty && !inCity) continue;
    sessions.add(NearbySession(data: data, when: listingStart(data)!, km: km));
  }
  sessions.sort((a, b) {
    final byDate = a.when.compareTo(b.when);
    if (byDate != 0) return byDate;
    return (a.km ?? double.infinity).compareTo(b.km ?? double.infinity);
  });
  return sessions;
}

List<NearbyAcademy> sampleNearbyAcademies() => const [
  NearbyAcademy(
    id: 'demo_raga',
    name: 'Raga House',
    branchName: 'Jayanagar',
    city: 'Bangalore',
    classCount: 6,
    lat: 12.9308,
    lng: 77.5838,
  ),
  NearbyAcademy(
    id: 'demo_koramangala',
    name: 'Studio 80',
    branchName: 'Koramangala',
    city: 'Bangalore',
    classCount: 4,
    lat: 12.9352,
    lng: 77.6245,
  ),
  NearbyAcademy(
    id: 'demo_indiranagar',
    name: 'Footlights Academy',
    branchName: 'Indiranagar',
    city: 'Bangalore',
    classCount: 8,
    lat: 12.9784,
    lng: 77.6408,
  ),
  NearbyAcademy(
    id: 'demo_malleswaram',
    name: 'North Star Music',
    branchName: 'Malleshwaram',
    city: 'Bangalore',
    classCount: 3,
    lat: 13.0035,
    lng: 77.5690,
  ),
  NearbyAcademy(
    id: 'demo_whitefield',
    name: 'Eastside Workshop',
    branchName: 'Whitefield',
    city: 'Bangalore',
    classCount: 2,
    lat: 12.9698,
    lng: 77.7499,
  ),
];

Future<GeoPointKm?> deviceOrigin(String city) async {
  try {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    final denied =
        permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever ||
        permission == LocationPermission.unableToDetermine;
    if (!denied) {
      final position = await Geolocator.getCurrentPosition().timeout(
        const Duration(seconds: 4),
      );
      return GeoPointKm(position.latitude, position.longitude);
    }
  } catch (_) {}
  return cityCenter(city);
}

Future<List<NearbyAcademy>> loadNearbyAcademies() async {
  try {
    final academies = await firestore.collection('academies').limit(40).get();
    final places = <NearbyAcademy>[];
    for (final academy in academies.docs) {
      final data = academy.data();
      final branches = await academy.reference
          .collection('branches')
          .limit(12)
          .get();
      if (branches.docs.isEmpty) {
        final lat = (data['lat'] as num?)?.toDouble();
        final lng = (data['lng'] as num?)?.toDouble();
        if (lat == null || lng == null) continue;
        places.add(
          NearbyAcademy(
            id: academy.id,
            name: (data['name'] ?? 'Academy').toString(),
            branchName: (data['city'] ?? '').toString(),
            city: (data['city'] ?? '').toString(),
            classCount: (data['classCount'] as num?)?.toInt() ?? 0,
            lat: lat,
            lng: lng,
          ),
        );
        continue;
      }
      for (final branch in branches.docs) {
        final branchData = branch.data();
        final lat = (branchData['lat'] as num?)?.toDouble();
        final lng = (branchData['lng'] as num?)?.toDouble();
        if (lat == null || lng == null) continue;
        places.add(
          NearbyAcademy(
            id: academy.id,
            name: (data['name'] ?? 'Academy').toString(),
            branchName: (branchData['name'] ?? 'Branch').toString(),
            city: (branchData['city'] ?? data['city'] ?? '').toString(),
            classCount: (branchData['classCount'] as num?)?.toInt() ?? 0,
            lat: lat,
            lng: lng,
          ),
        );
      }
    }
    return places;
  } catch (_) {
    return sampleNearbyAcademies();
  }
}

class HomeNearbySections extends StatefulWidget {
  const HomeNearbySections({
    super.key,
    required this.listings,
    required this.city,
    required this.onOpenClass,
    this.previewPlaces,
    this.previewOrigin,
  });

  final List<Map<String, dynamic>> listings;
  final String city;
  final ValueChanged<Map<String, dynamic>> onOpenClass;
  final List<NearbyAcademy>? previewPlaces;
  final GeoPointKm? previewOrigin;

  @override
  State<HomeNearbySections> createState() => _HomeNearbySectionsState();
}

class _HomeNearbySectionsState extends State<HomeNearbySections> {
  GeoPointKm? origin;
  List<NearbyAcademy> places = const [];
  var ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.previewPlaces != null) {
      origin = widget.previewOrigin ?? cityCenter(widget.city);
      places = widget.previewPlaces!;
      ready = true;
      if (mounted) setState(() {});
      return;
    }
    final located = await deviceOrigin(widget.city);
    final loaded = await loadNearbyAcademies();
    if (!mounted) return;
    setState(() {
      origin = located;
      places = loaded;
      ready = true;
    });
  }

  void _openAcademy(NearbyAcademy place) {
    if (place.id.startsWith('demo_')) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => NearbyAcademyPreview(place: place)),
      );
      return;
    }
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => AcademyPage(academyId: place.id)));
  }

  @override
  Widget build(BuildContext context) {
    final academies = rankAcademies(places, origin: origin, city: widget.city);
    final sessions = rankPhysicalSessions(
      widget.listings,
      today: DateTime.now(),
      origin: origin,
      city: widget.city,
    );
    final cityLabel = widget.city.toLowerCase() == 'bangalore'
        ? 'Bengaluru'
        : widget.city;
    return Column(
      children: [
        _NearbyHeading(
          title: 'Nearby academies',
          subtitle: ready
              ? 'Closest branches${cityLabel.isEmpty ? '' : ' · $cityLabel'}'
              : 'Finding branches near you',
          onViewAll: academies.isEmpty
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => NearbyAcademiesPage(
                      places: places,
                      origin: origin,
                      city: widget.city,
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 8),
        if (!ready)
          const LinearProgressIndicator(minHeight: 2)
        else if (academies.isEmpty)
          const _EmptyLine('No academies with a location yet.')
        else
          SizedBox(
            height: 164,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: math.min(academies.length, 8),
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) => _AcademyCard(
                place: academies[index],
                onTap: () => _openAcademy(academies[index]),
              ),
            ),
          ),
        const SizedBox(height: 16),
        const _SectionLine(),
        const SizedBox(height: 16),
        _NearbyHeading(
          title: 'Upcoming sessions near you',
          subtitle: 'Physical classes in the next 15 days',
          onViewAll: sessions.isEmpty
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => UpcomingPhysicalPage(
                      listings: widget.listings,
                      origin: origin,
                      city: widget.city,
                      onOpen: widget.onOpenClass,
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 8),
        if (sessions.isEmpty)
          const _EmptyLine('No physical classes start in the next 15 days.')
        else
          SizedBox(
            height: 168,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: math.min(sessions.length, 8),
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) => _SessionCard(
                session: sessions[index],
                onTap: () => widget.onOpenClass(sessions[index].data),
              ),
            ),
          ),
      ],
    );
  }
}

class NearbyAcademiesPage extends StatefulWidget {
  const NearbyAcademiesPage({
    super.key,
    required this.places,
    required this.city,
    this.origin,
  });

  final List<NearbyAcademy> places;
  final String city;
  final GeoPointKm? origin;

  @override
  State<NearbyAcademiesPage> createState() => _NearbyAcademiesPageState();
}

class _NearbyAcademiesPageState extends State<NearbyAcademiesPage> {
  double radius = 10;
  var shown = nearbyPageSize;

  @override
  Widget build(BuildContext context) {
    final places = rankAcademies(
      widget.places,
      origin: widget.origin,
      city: widget.city,
      radiusKm: widget.origin == null ? null : radius,
    );
    final visible = places.take(shown).toList();
    return PinnedLogoPage(
      children: [
        Text(
          'Nearby academies',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        if (widget.origin != null)
          SegmentedButton<double>(
            segments: const [
              ButtonSegment(value: 5, label: Text('5 km')),
              ButtonSegment(value: 10, label: Text('10 km')),
              ButtonSegment(value: 25, label: Text('25 km')),
            ],
            selected: {radius},
            onSelectionChanged: (value) => setState(() {
              radius = value.first;
              shown = nearbyPageSize;
            }),
          ),
        const SizedBox(height: 12),
        if (visible.isEmpty)
          const _EmptyLine('Nothing in this radius.')
        else
          for (final place in visible)
            _AcademyCard(
              place: place,
              wide: true,
              onTap: () {
                if (place.id.startsWith('demo_')) {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => NearbyAcademyPreview(place: place),
                    ),
                  );
                  return;
                }
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AcademyPage(academyId: place.id),
                  ),
                );
              },
            ),
        if (visible.length < places.length)
          Center(
            child: TextButton(
              onPressed: () => setState(() => shown += nearbyPageSize),
              child: const Text('Show more'),
            ),
          ),
      ],
    );
  }
}

class UpcomingPhysicalPage extends StatefulWidget {
  const UpcomingPhysicalPage({
    super.key,
    required this.listings,
    required this.city,
    required this.onOpen,
    this.origin,
  });

  final List<Map<String, dynamic>> listings;
  final String city;
  final GeoPointKm? origin;
  final ValueChanged<Map<String, dynamic>> onOpen;

  @override
  State<UpcomingPhysicalPage> createState() => _UpcomingPhysicalPageState();
}

class _UpcomingPhysicalPageState extends State<UpcomingPhysicalPage> {
  var shown = nearbyPageSize;

  @override
  Widget build(BuildContext context) {
    final sessions = rankPhysicalSessions(
      widget.listings,
      today: DateTime.now(),
      origin: widget.origin,
      city: widget.city,
    );
    final visible = sessions.take(shown).toList();
    return PinnedLogoPage(
      children: [
        Text(
          'Upcoming sessions near you',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 4),
        Text(
          'Physical classes in the next 15 days',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppPalette.of(context).muted),
        ),
        const SizedBox(height: 12),
        if (visible.isEmpty)
          const _EmptyLine('No physical classes in this window.')
        else
          for (final session in visible)
            _SessionCard(
              session: session,
              wide: true,
              onTap: () => widget.onOpen(session.data),
            ),
        if (visible.length < sessions.length)
          Center(
            child: TextButton(
              onPressed: () => setState(() => shown += nearbyPageSize),
              child: const Text('Show more'),
            ),
          ),
      ],
    );
  }
}

class NearbyAcademyPreview extends StatelessWidget {
  const NearbyAcademyPreview({super.key, required this.place});

  final NearbyAcademy place;

  @override
  Widget build(BuildContext context) {
    return PinnedLogoPage(
      children: [
        Text(place.name, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 6),
        Text('${place.branchName} · ${place.city}'),
        if (place.km != null) Text(formatDistance(place.km!)),
        Text(
          '${place.classCount} ${place.classCount == 1 ? 'class' : 'classes'}',
        ),
      ],
    );
  }
}

class _NearbyHeading extends StatelessWidget {
  const _NearbyHeading({
    required this.title,
    required this.subtitle,
    this.onViewAll,
  });

  final String title;
  final String subtitle;
  final VoidCallback? onViewAll;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    return Column(
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: text.bodySmall?.copyWith(color: colors.muted),
        ),
        if (onViewAll != null)
          TextButton(onPressed: onViewAll, child: const Text('View all')),
      ],
    );
  }
}

class _AcademyCard extends StatelessWidget {
  const _AcademyCard({
    required this.place,
    required this.onTap,
    this.wide = false,
  });

  final NearbyAcademy place;
  final VoidCallback onTap;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final initial = place.name.isEmpty ? 'A' : place.name.substring(0, 1);
    return SizedBox(
      width: wide ? double.infinity : 220,
      child: Card(
        margin: EdgeInsets.only(bottom: wide ? 8 : 0),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: colors.accentSoft,
                  child: Text(initial),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        place.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleSmall,
                      ),
                      Text(
                        place.branchName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall,
                      ),
                      Text(
                        [
                          if (place.km != null) formatDistance(place.km!),
                          place.city,
                        ].where((part) => part.isNotEmpty).join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(color: colors.muted),
                      ),
                      Text(
                        '${place.classCount} classes',
                        maxLines: 1,
                        style: text.bodySmall?.copyWith(color: colors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({
    required this.session,
    required this.onTap,
    this.wide = false,
  });

  final NearbySession session;
  final VoidCallback onTap;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final data = session.data;
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final venue = [data['area'], data['city']]
        .whereType<Object>()
        .map((part) => part.toString())
        .where((part) => part.isNotEmpty)
        .join(' · ');
    return SizedBox(
      width: wide ? double.infinity : 240,
      child: Card(
        margin: EdgeInsets.only(bottom: wide ? 8 : 0),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                _DateBadge(when: session.when),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        (data['title'] ?? 'Class').toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleSmall,
                      ),
                      Text(
                        (data['creatorName'] ?? 'Master').toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall,
                      ),
                      Text(
                        [
                          (data['start_time'] ?? '').toString(),
                          venue,
                          if (session.km != null) formatDistance(session.km!),
                          listingPrice(data),
                        ].where((part) => part.isNotEmpty).join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(color: colors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DateBadge extends StatelessWidget {
  const _DateBadge({required this.when});

  final DateTime when;

  @override
  Widget build(BuildContext context) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final colors = AppPalette.of(context);
    return Container(
      width: 48,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: colors.accentSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text('${when.day}', style: Theme.of(context).textTheme.titleMedium),
          Text(
            months[when.month - 1],
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}

class _SectionLine extends StatelessWidget {
  const _SectionLine();

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: double.infinity,
    height: 2,
    child: ColoredBox(color: Color(0xFFE66A95)),
  );
}

class _EmptyLine extends StatelessWidget {
  const _EmptyLine(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => Text(
    message,
    textAlign: TextAlign.center,
    style: Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: AppPalette.of(context).muted),
  );
}
