import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;

import 'city_area_seeds.dart';
import 'city_topics.dart';
import 'firestore_database.dart';

const cityAreaUserAgent = 'MasterClassApp/1.0 (educational class directory)';
const cityAreaTimeout = Duration(seconds: 6);

/// Trimmed area name, or empty when it is too short or too long to store.
String normalizeAreaName(String value) {
  final text = value.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (text.length < 2 || text.length > 60) return '';
  return text;
}

/// Case-insensitive unique names, sorted A to Z.
List<String> sortAreas(Iterable<String> values) {
  final byKey = <String, String>{};
  for (final value in values) {
    final name = normalizeAreaName(value);
    if (name.isEmpty) continue;
    byKey.putIfAbsent(name.toLowerCase(), () => name);
  }
  final names = byKey.values.toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return names;
}

List<String> _stringList(Object? value) {
  if (value is! List) return const [];
  return value.map((item) => item.toString()).toList();
}

/// Profile or master-card areas. `areas` wins, then `nearbyAreas`, then `area`.
List<String> readStoredAreas(Map<String, dynamic> data) {
  final primary = sortAreas(_stringList(data['areas']));
  if (primary.isNotEmpty) return primary;
  final nearby = sortAreas(_stringList(data['nearbyAreas']));
  if (nearby.isNotEmpty) return nearby;
  final single = (data['area'] ?? data['preferredPhysicalArea'] ?? '')
      .toString();
  return sortAreas([single]);
}

String firstArea(Iterable<String> areas) {
  final names = sortAreas(areas);
  return names.isEmpty ? '' : names.first;
}

/// True when the master lists this locality, or the legacy single area matches.
bool masterServesArea({
  required String chosen,
  required List<String> areas,
  required String legacyArea,
}) {
  final needle = chosen.trim().toLowerCase();
  if (needle.isEmpty) return true;
  if (areas.any((area) => area.toLowerCase() == needle)) return true;
  return legacyArea.trim().toLowerCase() == needle;
}

List<String> parseOverpassAreas(String body) {
  final data = jsonDecode(body);
  if (data is! Map) return const [];
  final elements = data['elements'];
  if (elements is! List) return const [];
  final names = <String>[];
  for (final element in elements) {
    if (element is! Map) continue;
    final tags = element['tags'];
    if (tags is! Map) continue;
    final place = (tags['place'] ?? '').toString();
    if (place != 'suburb' && place != 'neighbourhood' && place != 'quarter') {
      continue;
    }
    names.add((tags['name'] ?? '').toString());
  }
  return sortAreas(names);
}

class RemoteCityAreas {
  const RemoteCityAreas({required this.names, required this.source});

  final List<String> names;
  final String source;
}

typedef StoredAreaRead = Future<List<String>> Function(String slug);
typedef StoredAreaWrite = Future<void> Function(
  String slug,
  List<String> names,
  String source,
);
typedef StoredAreaAppend = Future<void> Function(
  String slug,
  String added,
  List<String> names,
);
typedef RemoteAreaFetch = Future<RemoteCityAreas?> Function(String city);

/// Shared area list for a city. Firestore first, then a free map search,
/// then the bundled seed. A filled list is written back for the next person.
class CityAreaDirectory {
  CityAreaDirectory({
    this.readStored,
    this.writeStored,
    this.appendStored,
    this.fetchRemote,
    this.seeds = bundledCityAreas,
  });

  final StoredAreaRead? readStored;
  final StoredAreaWrite? writeStored;
  final StoredAreaAppend? appendStored;
  final RemoteAreaFetch? fetchRemote;
  final Map<String, List<String>> seeds;

  Future<List<String>> namesFor(String city) async {
    final slug = cityAreaSlug(city);
    if (slug.isEmpty) return const [];
    final stored = sortAreas(await _read(slug));
    if (stored.isNotEmpty) return stored;
    RemoteCityAreas? remote;
    try {
      remote = await (fetchRemote ?? fetchRemoteCityAreas)(city)
          .timeout(cityAreaTimeout);
    } catch (_) {}
    final seed = sortAreas(seeds[city.trim()] ?? const []);
    final names = remote != null && remote.names.isNotEmpty
        ? sortAreas(remote.names)
        : seed;
    final source = remote != null && remote.names.isNotEmpty
        ? remote.source
        : 'seed';
    if (names.isEmpty) return const [];
    try {
      await (writeStored ?? _createStored)(slug, names, source);
    } catch (_) {}
    return names;
  }

  Future<List<String>> add(String city, String name) async {
    final clean = normalizeAreaName(name);
    final current = await namesFor(city);
    if (clean.isEmpty) return current;
    if (current.any((area) => area.toLowerCase() == clean.toLowerCase())) {
      return current;
    }
    final slug = cityAreaSlug(city);
    if (slug.isEmpty) return current;
    final next = sortAreas([...current, clean]);
    try {
      await (appendStored ?? _appendStored)(slug, clean, next);
    } catch (_) {}
    return next;
  }

  Future<List<String>> _read(String slug) async {
    if (readStored != null) return readStored!(slug);
    try {
      final data = (await firestore.collection('city_areas').doc(slug).get())
          .data();
      return _stringList(data?['names']);
    } catch (_) {
      return const [];
    }
  }
}

Future<void> _createStored(String slug, List<String> names, String source) {
  return firestore.collection('city_areas').doc(slug).set({
    'names': names,
    'source': source,
    'updatedAt': FieldValue.serverTimestamp(),
  });
}

Future<void> _appendStored(String slug, String added, List<String> names) {
  return firestore.collection('city_areas').doc(slug).update({
    'names': names,
    'added': added,
    'updatedAt': FieldValue.serverTimestamp(),
  });
}

Future<RemoteCityAreas?> fetchRemoteCityAreas(
  String city, {
  http.Client? client,
}) async {
  final httpClient = client ?? http.Client();
  final close = client == null;
  try {
    final byName = await _overpass(httpClient, _overpassByName(city));
    if (byName.isNotEmpty) {
      return RemoteCityAreas(names: byName, source: 'overpass');
    }
    final box = await _nominatimBox(httpClient, city);
    if (box == null) return null;
    final byBox = await _overpass(httpClient, _overpassByBox(box));
    if (byBox.isEmpty) return null;
    return RemoteCityAreas(names: byBox, source: 'nominatim');
  } finally {
    if (close) httpClient.close();
  }
}

String _overpassByName(String city) {
  final safe = city.replaceAll(RegExp(r'["\\]'), '');
  return '[out:json][timeout:8];'
      'area["name"="$safe"]["boundary"="administrative"]->.searchArea;'
      '('
      'node["place"~"suburb|neighbourhood|quarter"](area.searchArea);'
      'way["place"~"suburb|neighbourhood|quarter"](area.searchArea);'
      'relation["place"~"suburb|neighbourhood|quarter"](area.searchArea);'
      ');out tags;';
}

String _overpassByBox(List<String> box) {
  final south = box[0];
  final north = box[1];
  final west = box[2];
  final east = box[3];
  return '[out:json][timeout:8];'
      '('
      'node["place"~"suburb|neighbourhood|quarter"]($south,$west,$north,$east);'
      'way["place"~"suburb|neighbourhood|quarter"]($south,$west,$north,$east);'
      ');out tags;';
}

Future<List<String>> _overpass(http.Client client, String query) async {
  final response = await client
      .post(
        Uri.parse('https://overpass-api.de/api/interpreter'),
        headers: {
          'User-Agent': cityAreaUserAgent,
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {'data': query},
      )
      .timeout(const Duration(seconds: 5));
  if (response.statusCode != 200) return const [];
  return parseOverpassAreas(response.body);
}

Future<List<String>?> _nominatimBox(http.Client client, String city) async {
  final response = await client
      .get(
        Uri.https('nominatim.openstreetmap.org', '/search', {
          'city': city,
          'country': 'India',
          'format': 'jsonv2',
          'limit': '1',
        }),
        headers: {'User-Agent': cityAreaUserAgent},
      )
      .timeout(const Duration(seconds: 4));
  if (response.statusCode != 200) return null;
  final data = jsonDecode(response.body);
  if (data is! List || data.isEmpty || data.first is! Map) return null;
  final box = (data.first as Map)['boundingbox'];
  if (box is! List || box.length < 4) return null;
  return box.map((item) => item.toString()).toList();
}
