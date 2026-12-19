import 'app_surfaces.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'auth_profile.dart' show requireLogin;
import 'firestore_database.dart';
import 'home_catalogue.dart';
import 'listing_pages.dart';
import 'listing_visibility.dart';
import 'madhura_board.dart' as board;
import 'madhura_detail.dart';
import 'master_class_app.dart' show showPostSheet;

String canonicalCampCity(String value) {
  final trimmed = value.trim();
  final key = trimmed.toLowerCase() == 'bengaluru'
      ? 'bangalore'
      : trimmed.toLowerCase();
  for (final city in board.cities) {
    if (city.toLowerCase() == key) return city;
  }
  return trimmed;
}

bool isSummerCamp(Map<String, dynamic> data) =>
    data['is_summer_camp'] == true &&
    const ['online', 'physical', 'event'].contains(board.listingFormat(data)) &&
    isPubliclyListed(data);

Query<Map<String, dynamic>> summerCampQuery(String city) {
  Query<Map<String, dynamic>> query = firestore
      .collection('listings')
      .where('is_summer_camp', isEqualTo: true);
  final selected = canonicalCampCity(city);
  if (selected.isNotEmpty) query = query.where('city', isEqualTo: selected);
  return query;
}

Future<void> postSummerCamp(BuildContext context) async {
  if (!await requireLogin(context) || !context.mounted) return;
  await showPostSheet(context, initialSummerCamp: true);
}

class SummerCampsSection extends StatelessWidget {
  const SummerCampsSection({super.key, required this.city});
  final String city;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        'Summer Camps',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 4),
      Text(
        city.isEmpty ? 'Discover camps by city' : 'Discover camps in $city',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 8),
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: summerCampQuery(city).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Text('Could not load summer camps. Please try again.');
          }
          final camps = (snapshot.data?.docs ?? [])
              .map((doc) => {...doc.data(), 'id': doc.id})
              .where(isSummerCamp)
              .toList();
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LinearProgressIndicator();
          }
          if (camps.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(12),
              child: Text('No summer camps posted in this city yet.'),
            );
          }
          return Column(
            children: [
              for (final (index, camp) in camps.take(3).indexed)
                CourseCard(
                  shadeIndex: index,
                  data: camp,
                  onTap: () => showMasterClassDetails(context, camp),
                ),
            ],
          );
        },
      ),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        children: [
          TextButton.icon(
            icon: const Icon(Icons.explore_outlined),
            label: const Text('Browse camps by city'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => SummerCampsPage(initialCity: city),
              ),
            ),
          ),
          TextButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Post summer camp'),
            onPressed: () => postSummerCamp(context),
          ),
        ],
      ),
    ],
  );
}

class SummerCampsPage extends StatefulWidget {
  const SummerCampsPage({super.key, this.initialCity = ''});
  final String initialCity;
  @override
  State<SummerCampsPage> createState() => _SummerCampsPageState();
}

class _SummerCampsPageState extends State<SummerCampsPage> {
  late String city = canonicalCampCity(widget.initialCity);
  final customCity = TextEditingController();
  String? loadError;
  int reload = 0;

  void selectCity(String value) {
    setState(() {
      city = canonicalCampCity(value);
      loadError = null;
    });
  }

  @override
  void dispose() {
    customCity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppPageBar(title: const Text('Summer Camps')),
    floatingActionButton: FloatingActionButton(
      tooltip: 'Post summer camp',
      onPressed: () => postSummerCamp(context),
      child: const Icon(Icons.add),
    ),
    body: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      child: Column(
        children: [
          DropdownButtonFormField<String>(
            key: ValueKey(city),
            initialValue: city,
            decoration: const InputDecoration(labelText: 'City'),
            items: [
              const DropdownMenuItem(value: '', child: Text('All cities')),
              for (final place in ({
                ...board.cities,
                if (city.isNotEmpty) city,
              }.toList()..sort()))
                DropdownMenuItem(value: place, child: Text(place)),
            ],
            onChanged: (value) => selectCity(value ?? ''),
          ),
          TextField(
            controller: customCity,
            decoration: InputDecoration(
              labelText: 'Find another city',
              suffixIcon: IconButton(
                icon: const Icon(Icons.search),
                onPressed: () => selectCity(customCity.text),
              ),
            ),
            onSubmitted: selectCity,
          ),
          const SizedBox(height: 16),
          if (loadError != null) ...[
            Text(loadError!),
            TextButton(
              onPressed: () => setState(() {
                loadError = null;
                reload++;
              }),
              child: const Text('Retry'),
            ),
          ],
          PageWindow<Map<String, dynamic>>(
            key: ValueKey('summer-$city-$reload'),
            localItems: const [],
            remote: true,
            idOf: (data) => data['id'].toString(),
            empty: loadError == null
                ? const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('No summer camps posted for this city yet.'),
                  )
                : const SizedBox.shrink(),
            loadRemote: (cursor) async {
              Query<Map<String, dynamic>> query = summerCampQuery(city);
              query = query.orderBy(FieldPath.documentId).limit(homePageSize);
              if (cursor != null) query = query.startAfterDocument(cursor);
              QuerySnapshot<Map<String, dynamic>> page;
              try {
                page = await query.get();
              } catch (error) {
                if (mounted) {
                  setState(
                    () => loadError = 'Could not load summer camps. Check your connection and retry.',
                  );
                }
                rethrow;
              }
              return RemotePage(
                items: page.docs
                    .map((doc) => {...doc.data(), 'id': doc.id})
                    .where(isSummerCamp)
                    .toList(),
                cursor: page.docs.isEmpty ? cursor : page.docs.last,
                hasMore: page.docs.length == homePageSize,
              );
            },
            indexedItemBuilder: (data, index) => CourseCard(
              shadeIndex: index,
              data: data,
              onTap: () => showMasterClassDetails(context, data),
            ),
          ),
        ],
      ),
    ),
  );
}
