import 'app_icons.dart';

import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import 'academy.dart';
import 'app_theme.dart';
import 'card_thumb.dart';
import 'category_style.dart';
import 'category_photos.dart';
import 'listing_pages.dart';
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
    this.branchId = '',
    required this.name,
    required this.branchName,
    required this.city,
    required this.classCount,
    required this.lat,
    required this.lng,
    this.km,
    this.rating,
    this.imageUrl = '',
    this.thumbUrl = '',
  });

  final String id;
  final String branchId;
  final String name;
  final String branchName;
  final String city;
  final int classCount;
  final double lat;
  final double lng;
  final double? km;
  final double? rating;
  final String imageUrl;
  final String thumbUrl;

  NearbyAcademy copyWith({double? km}) => NearbyAcademy(
    id: id,
    branchId: branchId,
    name: name,
    branchName: branchName,
    city: city,
    classCount: classCount,
    lat: lat,
    lng: lng,
    km: km ?? this.km,
    rating: rating,
    imageUrl: imageUrl,
    thumbUrl: thumbUrl,
  );
}

List<Map<String, dynamic>> academyBranchPosts(
  Iterable<Map<String, dynamic>> listings,
  NearbyAcademy place,
) => listings.where((item) {
  if ((item['academyId'] ?? '').toString() != place.id) return false;
  final branchId = (item['branchId'] ?? '').toString();
  if (place.branchId.isNotEmpty) return branchId == place.branchId;
  return branchId.isEmpty;
}).toList();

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
        km: origin == null || (place.lat == 0 && place.lng == 0)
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

List<NearbyAcademy> sampleNearbyAcademies() => [
  NearbyAcademy(
    id: 'demo_raga',
    name: 'Raga House',
    branchName: 'Jayanagar',
    city: 'Bangalore',
    classCount: 6,
    lat: 12.9308,
    lng: 77.5838,
    rating: 4.8,
    imageUrl: assetImageRef(categoryPhotoAssets['academy']!),
  ),
  NearbyAcademy(
    id: 'demo_koramangala',
    name: 'Studio 80',
    branchName: 'Koramangala',
    city: 'Bangalore',
    classCount: 4,
    lat: 12.9352,
    lng: 77.6245,
    rating: 4.6,
    imageUrl: assetImageRef(categoryPhotoAssets['classroom']!),
  ),
  NearbyAcademy(
    id: 'demo_indiranagar',
    name: 'Footlights Academy',
    branchName: 'Indiranagar',
    city: 'Bangalore',
    classCount: 8,
    lat: 12.9784,
    lng: 77.6408,
    rating: 4.9,
    imageUrl: assetImageRef(categoryPhotoAssets['dance']!),
  ),
  NearbyAcademy(
    id: 'demo_malleswaram',
    name: 'North Star Music',
    branchName: 'Malleshwaram',
    city: 'Bangalore',
    classCount: 3,
    lat: 13.0035,
    lng: 77.5690,
    rating: 4.7,
    imageUrl: assetImageRef(categoryPhotoAssets['vocals']!),
  ),
  NearbyAcademy(
    id: 'demo_whitefield',
    name: 'Eastside Workshop',
    branchName: 'Whitefield',
    city: 'Bangalore',
    classCount: 2,
    lat: 12.9698,
    lng: 77.7499,
    rating: 4.5,
    imageUrl: assetImageRef(categoryPhotoAssets['classroom']!),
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

Future<List<NearbyAcademy>> loadNearbyAcademies() async =>
    (await loadNearbyAcademyPage()).places;

Future<
  ({
    List<NearbyAcademy> places,
    DocumentSnapshot<Map<String, dynamic>>? cursor,
    bool hasMore,
  })
>
loadNearbyAcademyPage({
  DocumentSnapshot<Map<String, dynamic>>? startAfter,
  int limit = homePageSize,
}) async {
  try {
    var query = academiesPageQuery().limit(limit);
    if (startAfter != null) query = query.startAfterDocument(startAfter);
    final academies = await query.get();
    final branchSnapshots = await Future.wait(
      academies.docs.map(
        (academy) => academy.reference.collection('branches').limit(12).get(),
      ),
    );
    final places = <NearbyAcademy>[];
    for (var index = 0; index < academies.docs.length; index++) {
      final academy = academies.docs[index];
      final data = academy.data();
      final branches = branchSnapshots[index];
      if (branches.docs.isEmpty) {
        final center = cityCenter((data['city'] ?? '').toString());
        final lat = (data['lat'] as num?)?.toDouble() ?? center?.lat;
        final lng = (data['lng'] as num?)?.toDouble() ?? center?.lng;
        places.add(
          NearbyAcademy(
            id: academy.id,
            name: (data['name'] ?? 'Academy').toString(),
            branchName: (data['city'] ?? '').toString(),
            city: (data['city'] ?? '').toString(),
            classCount: (data['classCount'] as num?)?.toInt() ?? 0,
            lat: lat ?? 0,
            lng: lng ?? 0,
            imageUrl: listingPhoto(data),
            thumbUrl: listingThumb(data),
          ),
        );
        continue;
      }
      for (final branch in branches.docs) {
        final branchData = branch.data();
        final center = cityCenter(
          (branchData['city'] ?? data['city'] ?? '').toString(),
        );
        final lat =
            (branchData['lat'] as num?)?.toDouble() ??
            (data['lat'] as num?)?.toDouble() ??
            center?.lat;
        final lng =
            (branchData['lng'] as num?)?.toDouble() ??
            (data['lng'] as num?)?.toDouble() ??
            center?.lng;
        places.add(
          NearbyAcademy(
            id: academy.id,
            branchId: branch.id,
            name: (data['name'] ?? 'Academy').toString(),
            branchName: (branchData['name'] ?? 'Branch').toString(),
            city: (branchData['city'] ?? data['city'] ?? '').toString(),
            classCount: (branchData['classCount'] as num?)?.toInt() ?? 0,
            lat: lat ?? 0,
            lng: lng ?? 0,
            imageUrl: listingPhoto(branchData).isNotEmpty
                ? listingPhoto(branchData)
                : listingPhoto(data),
            thumbUrl: listingThumb(branchData).isNotEmpty
                ? listingThumb(branchData)
                : listingThumb(data),
          ),
        );
      }
    }
    return (
      places: places,
      cursor: academies.docs.isEmpty ? startAfter : academies.docs.last,
      hasMore: academies.docs.length == limit,
    );
  } catch (_) {
    return (
      places: const <NearbyAcademy>[],
      cursor: startAfter,
      hasMore: false,
    );
  }
}

class HomeNearbySections extends StatefulWidget {
  const HomeNearbySections({
    super.key,
    required this.listings,
    required this.city,
    required this.onOpenClass,
    this.onChangeCity,
    this.previewPlaces,
    this.previewOrigin,
  });

  final List<Map<String, dynamic>> listings;
  final String city;
  final ValueChanged<Map<String, dynamic>> onOpenClass;
  final VoidCallback? onChangeCity;
  final List<NearbyAcademy>? previewPlaces;
  final GeoPointKm? previewOrigin;

  @override
  State<HomeNearbySections> createState() => _HomeNearbySectionsState();
}

class _HomeNearbySectionsState extends State<HomeNearbySections> {
  GeoPointKm? origin;
  var ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.previewPlaces != null) {
      origin = widget.previewOrigin ?? cityCenter(widget.city);
      ready = true;
      if (mounted) setState(() {});
      return;
    }
    final located = await deviceOrigin(widget.city);
    if (!mounted) return;
    setState(() {
      origin = located;
      ready = true;
    });
  }

  @override
  Widget build(BuildContext context) {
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
        _AreaStrip(city: cityLabel, onChange: widget.onChangeCity),
        const SizedBox(height: 10),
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
        const SizedBox(height: 4),
        if (!ready)
          const LinearProgressIndicator(minHeight: 2)
        else if (sessions.isEmpty)
          const _EmptyLine('No physical classes start in the next 15 days.')
        else
          for (var index = 0; index < math.min(sessions.length, 4); index++)
            _RiseIn(
              delay: 80 + index * 50,
              child: _SessionTicket(
                session: sessions[index],
                onTap: () => widget.onOpenClass(sessions[index].data),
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
            _AcademyPoster(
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
            _SessionTicket(
              session: session,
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

/// Ticket cards for physical sessions. Home's Physical tab uses the same shape.
class PhysicalTicketList extends StatelessWidget {
  const PhysicalTicketList({
    super.key,
    required this.sessions,
    required this.onOpen,
    this.limit,
  });

  final List<NearbySession> sessions;
  final ValueChanged<Map<String, dynamic>> onOpen;
  final int? limit;

  @override
  Widget build(BuildContext context) {
    final visible = limit == null ? sessions : sessions.take(limit!).toList();
    return Column(
      children: [
        for (final session in visible)
          _SessionTicket(session: session, onTap: () => onOpen(session.data)),
      ],
    );
  }
}

Widget academyPosterPhoto(NearbyAcademy place, {required double height}) {
  final url = place.imageUrl;
  final remote = url.startsWith('http://') || url.startsWith('https://');
  return ListingBanner(
    data: {
      if (url.isNotEmpty && !remote) 'image_ref': url,
      if (remote) 'image_url': url,
      'category': 'academy',
    },
    height: height,
  );
}

class NearbyAcademyPreview extends StatelessWidget {
  const NearbyAcademyPreview({
    super.key,
    required this.place,
    this.listings = const [],
  });

  final NearbyAcademy place;
  final List<Map<String, dynamic>> listings;

  @override
  Widget build(BuildContext context) {
    return PinnedLogoPage(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: academyPosterPhoto(place, height: 160),
        ),
        const SizedBox(height: 12),
        Text(place.name, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 6),
        Text('${place.branchName} · ${place.city}'),
        if (place.km != null) Text(formatDistance(place.km!)),
        Text(
          '${place.classCount} ${place.classCount == 1 ? 'class' : 'classes'}',
        ),
        const SizedBox(height: 14),
        Text(
          'Classes posted for this branch',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        for (final post in academyBranchPosts(listings, place))
          ListTile(
            title: Text((post['title'] ?? 'Class').toString()),
            subtitle: Text((post['start_date'] ?? '').toString()),
          ),
        if (academyBranchPosts(listings, place).isEmpty)
          const Text('No public class posts linked to this branch yet.'),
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
          style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: text.bodySmall?.copyWith(color: colors.muted),
        ),
        if (onViewAll != null)
          TextButton(
            onPressed: onViewAll,
            child: const AppActionLabel(
              icon: AppIcons.forward,
              label: 'View all',
            ),
          ),
      ],
    );
  }
}

class _AreaStrip extends StatelessWidget {
  const _AreaStrip({required this.city, this.onChange});

  final String city;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF0D8),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.location_on, size: 16, color: Color(0xFF9B501D)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              city.isEmpty ? 'Near you' : city,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodySmall?.copyWith(color: colors.ink),
            ),
          ),
          if (onChange != null)
            TextButton(
              onPressed: onChange,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: const Text('Change'),
            ),
        ],
      ),
    );
  }
}

class _RiseIn extends StatelessWidget {
  const _RiseIn({required this.child, this.delay = 0});

  final Widget child;
  final int delay;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 320 + delay),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 10),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

class _AcademyPoster extends StatelessWidget {
  const _AcademyPoster({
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
    final initial = place.name.isEmpty
        ? 'A'
        : place.name.substring(0, 1).toUpperCase();
    final openNow =
        place.km != null &&
        place.km! <= 5 &&
        DateTime.now().hour >= 8 &&
        DateTime.now().hour < 20;
    return Material(
      color: colors.card,
      elevation: 0,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1B1430).withValues(alpha: 0.06),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: wide
              ? _wide(context, text, colors, initial, openNow)
              : _tall(context, text, colors, initial, openNow),
        ),
      ),
    );
  }

  Widget _tall(
    BuildContext context,
    TextTheme text,
    AppPalette colors,
    String initial,
    bool openNow,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 78,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
                child: academyPosterPhoto(place, height: 78),
              ),
              if (place.km != null)
                Positioned(top: 8, right: 8, child: _DistancePill(place.km!)),
              Positioned(
                left: 12,
                bottom: -16,
                child: _InitialBadge(initial: initial),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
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
                place.city,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(color: colors.muted),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _SoftChip('${place.classCount} classes'),
                  if (place.rating != null)
                    _SoftChip(
                      place.rating!.toStringAsFixed(1),
                      icon: Icons.star,
                    ),
                  if (openNow && wide) const _SoftChip('Open now'),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _wide(
    BuildContext context,
    TextTheme text,
    AppPalette colors,
    String initial,
    bool openNow,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 72,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                  child: academyPosterPhoto(place, height: 72),
                ),
                if (place.km != null)
                  Positioned(top: 8, right: 8, child: _DistancePill(place.km!)),
                Positioned(
                  left: 14,
                  bottom: -16,
                  child: _InitialBadge(initial: initial),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 22, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(place.name, style: text.titleSmall),
                Text(
                  '${place.branchName} · ${place.city}',
                  style: text.bodySmall?.copyWith(color: colors.muted),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [
                    _SoftChip('${place.classCount} classes'),
                    if (place.rating != null)
                      _SoftChip(
                        place.rating!.toStringAsFixed(1),
                        icon: Icons.star,
                      ),
                    if (openNow) const _SoftChip('Open now'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InitialBadge extends StatelessWidget {
  const _InitialBadge({required this.initial});

  final String initial;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFE7E2F5)),
      ),
      child: Text(initial, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}

class _DistancePill extends StatelessWidget {
  const _DistancePill(this.km);

  final double km;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.location_on, size: 12, color: Color(0xFF9B501D)),
          const SizedBox(width: 2),
          Text(
            formatDistance(km),
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}

class _SoftChip extends StatelessWidget {
  const _SoftChip(this.label, {this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF0D8),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: const Color(0xFF8A6A12)),
            const SizedBox(width: 2),
          ],
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    );
  }
}

class _SessionTicket extends StatelessWidget {
  const _SessionTicket({required this.session, required this.onTap});

  final NearbySession session;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final data = session.data;
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final style = categoryStyleFor(data);
    final master = (data['creatorName'] ?? 'Master').toString();
    final initial = master.isEmpty ? 'M' : master.substring(0, 1).toUpperCase();
    final venue = [data['area'], data['city']]
        .whereType<Object>()
        .map((part) => part.toString())
        .where((part) => part.isNotEmpty)
        .join(' · ');
    final price = listingPrice(data);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: colors.card,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Ink(
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF1B1430).withValues(alpha: 0.05),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _TicketDate(
                    when: session.when,
                    tint: style.tint,
                    ink: style.ink,
                  ),
                  const _Perforation(),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CardThumb(data: data, width: 72, height: 54),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (data['title'] ?? 'Class').toString(),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.titleSmall,
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 11,
                                      backgroundColor: style.tint,
                                      child: Text(
                                        initial,
                                        style: text.labelSmall?.copyWith(
                                          color: style.ink,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        master,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: text.bodySmall,
                                      ),
                                    ),
                                    _PriceTag(
                                      price: price,
                                      free: price == 'Free',
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  [
                                        (data['start_time'] ?? '').toString(),
                                        venue,
                                        if (session.km != null)
                                          formatDistance(session.km!),
                                      ]
                                      .where((part) => part.isNotEmpty)
                                      .join(' · '),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.bodySmall?.copyWith(
                                    color: colors.muted,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                _SoftChip(_startsIn(session.when)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _startsIn(DateTime when) {
  final today = DateTime.now();
  final days = DateTime(
    when.year,
    when.month,
    when.day,
  ).difference(DateTime(today.year, today.month, today.day)).inDays;
  if (days <= 0) return 'Starts today';
  if (days == 1) return 'Starts in 1 day';
  return 'Starts in $days days';
}

class _TicketDate extends StatelessWidget {
  const _TicketDate({
    required this.when,
    required this.tint,
    required this.ink,
  });

  final DateTime when;
  final Color tint;
  final Color ink;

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
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final text = Theme.of(context).textTheme;
    return Container(
      width: 68,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tint,
        borderRadius: const BorderRadius.horizontal(left: Radius.circular(20)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('${when.day}', style: text.headlineSmall?.copyWith(color: ink)),
          Text(
            months[when.month - 1],
            style: text.labelMedium?.copyWith(color: ink),
          ),
          Text(
            days[when.weekday - 1],
            style: text.labelSmall?.copyWith(color: ink),
          ),
        ],
      ),
    );
  }
}

class _Perforation extends StatelessWidget {
  const _Perforation();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(12, double.infinity),
      painter: _DashPainter(
        color: AppPalette.of(context).muted.withValues(alpha: 0.45),
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  _DashPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2;
    const gap = 5.0;
    var y = 8.0;
    final x = size.width / 2;
    while (y < size.height - 6) {
      canvas.drawLine(Offset(x, y), Offset(x, y + 3), paint);
      y += gap + 3;
    }
  }

  @override
  bool shouldRepaint(covariant _DashPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _PriceTag extends StatelessWidget {
  const _PriceTag({required this.price, required this.free});

  final String price;
  final bool free;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: free ? const Color(0xFFD3F0E4) : const Color(0xFFFFF1D6),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(price, style: Theme.of(context).textTheme.labelSmall),
    );
  }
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
