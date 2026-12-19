import 'app_surfaces.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'catalogue_pages.dart' show CityMenu;
import 'community_posts.dart' show openCommunityPost;
import 'firestore_database.dart';
import 'listing_pages.dart';
import 'listing_visibility.dart';
import 'nearby_home.dart' show sameCity;
import 'request_board.dart';

bool requirementMatches(
  Map<String, dynamic> item, {
  required String mode,
  String city = '',
}) {
  if (!isClassRequest(item) || !isPubliclyListed(item)) return false;
  final stored =
      (item['request_mode'] ??
              (item['type'] == 'offline_class' ? 'physical' : 'online'))
          .toString();
  if (stored != mode) return false;
  return mode == 'online' ||
      city.isEmpty ||
      sameCity((item['city'] ?? '').toString(), city);
}

class RequirementsPage extends StatefulWidget {
  const RequirementsPage({super.key, this.initialCity = ''});
  final String initialCity;
  @override
  State<RequirementsPage> createState() => _RequirementsPageState();
}

class _RequirementsPageState extends State<RequirementsPage> {
  String mode = 'online';
  late String city = widget.initialCity;
  String? error;
  int retry = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppPageBar(title: const Text('Requirements')),
    body: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Post requirement'),
            onPressed: () => openCommunityPost(
              context,
              'class_request',
              initialRequestMode: mode,
              requirement: true,
            ),
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'online', label: Text('Online')),
              ButtonSegment(value: 'physical', label: Text('Offline')),
            ],
            selected: {mode},
            onSelectionChanged: (values) => setState(() {
              mode = values.first;
              error = null;
            }),
          ),
          const SizedBox(height: 12),
          if (mode == 'online')
            const Text('Online requirements from all cities.'),
          if (mode == 'physical')
            CityMenu(
              city: city,
              onChanged: (value) => setState(() {
                city = value;
                error = null;
              }),
            ),
          const SizedBox(height: 12),
          if (error != null) ...[
            Text(error!),
            TextButton(
              onPressed: () => setState(() {
                error = null;
                retry++;
              }),
              child: const Text('Retry'),
            ),
          ],
          PageWindow<Map<String, dynamic>>(
            key: ValueKey('requirements-$mode-$city-$retry'),
            remote: true,
            localItems: const [],
            idOf: (item) => item['id'].toString(),
            empty: error == null
                ? const Text(
                    'No matching requirements yet. Post one to get started.',
                  )
                : const SizedBox.shrink(),
            loadRemote: (cursor) async {
              final selectedMode = mode;
              final selectedCity = city;
              try {
                return await fetchListingPage(
                  firestore
                      .collection('listings')
                      .where('listing_kind', isEqualTo: 'class_request')
                      .orderBy(FieldPath.documentId),
                  cursor,
                  include: (item) => requirementMatches(
                    item,
                    mode: selectedMode,
                    city: selectedCity,
                  ),
                );
              } catch (failure) {
                if (mounted && mode == selectedMode && city == selectedCity) {
                  setState(
                    () => error = 'Could not load requirements. Please retry.',
                  );
                }
                rethrow;
              }
            },
            itemBuilder: (item) => RequestCard(data: item),
          ),
        ],
      ),
    ),
  );
}
