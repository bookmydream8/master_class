import 'app_surfaces.dart';

import 'package:flutter/material.dart';

import 'app_footer.dart';
import 'home_catalogue.dart';
import 'listing_visibility.dart';
import 'madhura_board.dart' as board;

class HomeSearchPage extends StatefulWidget {
  const HomeSearchPage({
    super.key,
    required this.listings,
    required this.onOpen,
  });

  final List<Map<String, dynamic>> listings;
  final ValueChanged<Map<String, dynamic>> onOpen;

  @override
  State<HomeSearchPage> createState() => _HomeSearchPageState();
}

class _HomeSearchPageState extends State<HomeSearchPage> {
  final query = TextEditingController();

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = query.text.trim().toLowerCase();
    final matches = value.isEmpty
        ? <Map<String, dynamic>>[]
        : widget.listings.where((data) {
            if (!isPubliclyListed(data)) return false;
            final format = board.listingFormat(data);
            if (!{
              'online',
              'physical',
              'competition',
              'event',
            }.contains(format)) {
              return false;
            }
            final searchable = [
              data['title'],
              data['description'],
              data['topic'],
              data['category'],
              data['subcategory'],
              data['spoken_languages'],
              board.formats[format],
            ].join(' ').toLowerCase();
            return searchable.contains(value);
          }).toList();
    return Scaffold(
      appBar: AppPageBar(title: const Text('Search')),
      bottomNavigationBar: const AppFooter(),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              controller: query,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search classes, competitions, events…',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: value.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: () => setState(query.clear),
                        icon: const Icon(Icons.close),
                      ),
              ),
            ),
          ),
          Expanded(
            child: value.isEmpty
                ? const Center(
                    child: Text('Enter a name, category, or topic to search.'),
                  )
                : matches.isEmpty
                ? const Center(
                    child: Text(
                      'No matching classes, competitions, or events.',
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    itemCount: matches.length,
                    itemBuilder: (context, index) {
                      final data = matches[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: CourseCard(
                          shadeIndex: index,
                          data: data,
                          onTap: () => widget.onOpen(data),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
