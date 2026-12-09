import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'card_thumb.dart';
import 'home_catalogue.dart';
import 'madhura_board.dart' as board;
import 'madhura_detail.dart';
import 'pinned_logo_header.dart';
import 'seed/bangalore_demo.dart';

const cataloguePageSize = 20;

String displayCity(String city) {
  if (city.isEmpty) return 'All cities';
  if (city.toLowerCase() == 'bangalore') return 'Bengaluru';
  return city;
}

/// Subcategory chips appear only when a main category has more than five.
List<String> subfiltersFor(String? category) {
  if (category == null || category.isEmpty || category == 'All') {
    return const [];
  }
  final subs = board.categories[category] ?? const <String>[];
  if (subs.length <= 5) return const [];
  return subs;
}

bool listingInCategory(Map<String, dynamic> data, String? category) {
  if (category == null || category.isEmpty || category == 'All') return true;
  final id = (board.categoryIds[category] ?? category).toLowerCase();
  final listed = (data['category'] ?? '').toString().toLowerCase();
  return listed == id ||
      listed == category.toLowerCase() ||
      (id == 'arts' && listed == 'art');
}

List<ExploreCategory> onlineExploreTiles(List<Map<String, dynamic>> listings) {
  String canonical(String value) {
    final normalized = value.trim().toLowerCase();
    if (normalized == 'art') return 'arts';
    for (final entry in board.categoryIds.entries) {
      if (entry.key.toLowerCase() == normalized) return entry.value;
    }
    return normalized;
  }

  final builtIn = exploreCategories
      .where((tile) => tile.format == null)
      .toList();
  final known = <String>{
    for (final tile in builtIn) canonical(tile.category ?? tile.label),
  };
  const pictograms = [
    'art',
    'music',
    'dance',
    'tuition',
    'chess',
    'yoga',
    'coding',
    'sports',
    'drama',
    'cooking',
    'language',
    'meditation',
    'workshop',
    'adult',
  ];
  final custom = <ExploreCategory>[];
  for (final item in listings) {
    if (board.listingFormat(item) != 'online') continue;
    final value = (item['category'] ?? '').toString().trim();
    if (value.isEmpty || !known.add(canonical(value))) continue;
    custom.add(
      ExploreCategory(
        label: value,
        pictogram: pictograms[custom.length % pictograms.length],
        category: value,
      ),
    );
  }
  return [...builtIn, ...custom];
}

bool listingInFocus(Map<String, dynamic> data, String? focus) {
  if (focus == null || focus.isEmpty || focus == 'All') return true;
  final needle = focus.toLowerCase();
  final sub = (data['subcategory'] ?? '').toString().toLowerCase();
  if (sub == needle) return true;
  final words = '${data['title'] ?? ''} ${data['description'] ?? ''}'
      .toLowerCase();
  return words.contains(needle);
}

bool listingInCity(Map<String, dynamic> data, String city) {
  if (city.isEmpty) return true;
  final place = (data['city'] ?? '').toString().trim();
  if (place.isEmpty) return board.listingFormat(data) == 'online';
  return place.toLowerCase() == city.toLowerCase();
}

bool isClassListing(Map<String, dynamic> data) {
  final format = board.listingFormat(data);
  return format == 'online' || format == 'physical';
}

/// Upcoming dates first, soonest first. Past dates follow, most recent first.
int compareUpcoming(Map<String, dynamic> a, Map<String, dynamic> b) {
  final da = daysUntilStart(a);
  final db = daysUntilStart(b);
  final aUp = da >= 0 && da < 9999;
  final bUp = db >= 0 && db < 9999;
  if (aUp != bUp) return aUp ? -1 : 1;
  if (aUp) return da.compareTo(db);
  return db.compareTo(da);
}

class CategoryClassPage extends StatelessWidget {
  const CategoryClassPage({
    super.key,
    required this.title,
    required this.listings,
    this.category,
    this.focus,
  });

  final String title;
  final List<Map<String, dynamic>> listings;
  final String? category;
  final String? focus;

  @override
  Widget build(BuildContext context) {
    final classes = listings.where((item) {
      if (!isClassListing(item)) return false;
      return listingInCategory(item, category) && listingInFocus(item, focus);
    }).toList()..sort(compareUpcoming);
    return PinnedLogoPage(
      children: [
        Text(title, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          classes.isEmpty
              ? 'No classes in this category yet.'
              : '${classes.length} ${classes.length == 1 ? 'class' : 'classes'}',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppPalette.of(context).muted),
        ),
        const SizedBox(height: 16),
        if (classes.isEmpty)
          Text(
            'Try another category from Home.',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: AppPalette.of(context).muted),
          )
        else
          for (final data in classes) ...[
            CourseCard(
              data: data,
              onTap: () => showMasterClassDetails(context, data),
            ),
            const SizedBox(height: 14),
          ],
      ],
    );
  }
}

class AllClassesPage extends StatefulWidget {
  const AllClassesPage({
    super.key,
    required this.listings,
    this.initialCity = '',
    this.initialCategory,
    this.initialClassType = 'All',
  });

  final List<Map<String, dynamic>> listings;
  final String initialCity;
  final String? initialCategory;
  final String initialClassType;

  @override
  State<AllClassesPage> createState() => _AllClassesPageState();
}

class _AllClassesPageState extends State<AllClassesPage> {
  late String city = widget.initialCity;
  late String category = widget.initialCategory ?? 'All';
  late String classType = widget.initialClassType;
  String focus = 'All';
  int shown = cataloguePageSize;
  bool exploreExpanded = false;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final subs = subfiltersFor(category == 'All' ? null : category);
    final filtered = widget.listings.where((item) {
      if (!isClassListing(item)) return false;
      if (classType != 'All' && board.listingFormat(item) != classType) {
        return false;
      }
      if (!listingInCity(item, classType == 'online' ? '' : city)) return false;
      if (!listingInCategory(item, category)) return false;
      return listingInFocus(item, focus);
    }).toList()..sort(compareUpcoming);
    final visible = filtered.take(shown).toList();
    final names = ['All', ...board.categories.keys, 'Custom'];
    return PinnedLogoPage(
      children: [
        Text(
          classType == 'online' ? 'Online classes' : 'All classes',
          style: text.headlineSmall,
        ),
        const SizedBox(height: 12),
        Text('Class type', style: text.labelLarge),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: [
            for (final option in const [
              ('All', 'All'),
              ('online', 'Online'),
              ('physical', 'Physical'),
            ])
              ChoiceChip(
                label: Text(option.$2),
                selected: classType == option.$1,
                onSelected: (_) => setState(() {
                  classType = option.$1;
                  shown = cataloguePageSize;
                }),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (classType != 'online') ...[
          CityMenu(
            city: city,
            onChanged: (value) => setState(() {
              city = value;
              shown = cataloguePageSize;
            }),
          ),
          const SizedBox(height: 12),
        ],
        if (classType == 'online') ...[
          ExploreCategories(
            selectedCategory: category == 'All' ? null : category,
            selectedFocus: focus == 'All' ? null : focus,
            selectedFormats: const {'online'},
            expanded: exploreExpanded,
            onToggleExpanded: () =>
                setState(() => exploreExpanded = !exploreExpanded),
            onSelect: (tile) => setState(() {
              category = tile.category ?? 'All';
              focus = tile.focus ?? 'All';
              shown = cataloguePageSize;
            }),
            tiles: onlineExploreTiles(widget.listings),
          ),
          const SizedBox(height: 12),
        ] else
          DropdownButtonFormField<String>(
            initialValue: names.contains(category) ? category : 'All',
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Category'),
            items: [
              for (final name in names)
                DropdownMenuItem(
                  value: name,
                  child: Text(name, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) => setState(() {
              category = value ?? 'All';
              focus = 'All';
              shown = cataloguePageSize;
            }),
          ),
        if (subs.isNotEmpty) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final name in ['All', ...subs])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(name),
                      selected: focus == name,
                      onSelected: (_) => setState(() {
                        focus = name;
                        shown = cataloguePageSize;
                      }),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          '${filtered.length} ${filtered.length == 1 ? 'class' : 'classes'}',
          style: text.bodySmall?.copyWith(color: colors.muted),
        ),
        const SizedBox(height: 12),
        if (visible.isEmpty)
          Text(
            'No classes for this filter.',
            style: text.bodyMedium?.copyWith(color: colors.muted),
          )
        else
          for (final data in visible) ...[
            CourseCard(
              data: data,
              onTap: () => showMasterClassDetails(context, data),
            ),
            const SizedBox(height: 14),
          ],
        if (visible.length < filtered.length)
          ShowMoreButton(
            onPressed: () => setState(() => shown += cataloguePageSize),
          ),
      ],
    );
  }
}

class CompetitionsPage extends StatefulWidget {
  const CompetitionsPage({
    super.key,
    required this.listings,
    this.initialCity = '',
  });

  final List<Map<String, dynamic>> listings;
  final String initialCity;

  @override
  State<CompetitionsPage> createState() => _CompetitionsPageState();
}

class _CompetitionsPageState extends State<CompetitionsPage> {
  late String city = widget.initialCity;
  int shown = cataloguePageSize;

  @override
  Widget build(BuildContext context) {
    final items = widget.listings.where((item) {
      if (board.listingFormat(item) != 'competition') return false;
      return listingInCity(item, city);
    }).toList()..sort(compareUpcoming);
    return _DatedCatalogue(
      title: 'Competitions',
      empty: 'No competitions for this city.',
      city: city,
      items: items,
      shown: shown,
      onCity: (value) => setState(() {
        city = value;
        shown = cataloguePageSize;
      }),
      onMore: () => setState(() => shown += cataloguePageSize),
    );
  }
}

class _DatedCatalogue extends StatelessWidget {
  const _DatedCatalogue({
    required this.title,
    required this.empty,
    required this.city,
    required this.items,
    required this.shown,
    required this.onCity,
    required this.onMore,
  });

  final String title;
  final String empty;
  final String city;
  final List<Map<String, dynamic>> items;
  final int shown;
  final ValueChanged<String> onCity;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final visible = items.take(shown).toList();
    return PinnedLogoPage(
      children: [
        Text(title, style: text.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Upcoming first, soonest first',
          style: text.bodySmall?.copyWith(color: colors.muted),
        ),
        const SizedBox(height: 12),
        CityMenu(city: city, onChanged: onCity),
        const SizedBox(height: 12),
        if (visible.isEmpty)
          Text(empty, style: text.bodyMedium?.copyWith(color: colors.muted))
        else
          for (final data in visible)
            _DatedRow(
              data: data,
              onOpen: () => showMasterClassDetails(context, data),
            ),
        if (visible.length < items.length) ShowMoreButton(onPressed: onMore),
      ],
    );
  }
}

class _DatedRow extends StatelessWidget {
  const _DatedRow({required this.data, required this.onOpen});

  final Map<String, dynamic> data;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final title = (data['title'] ?? 'Listing').toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(16),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.line),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  CardThumb(
                    url: listingImageUrl(data),
                    categoryId: (data['category'] ?? '').toString(),
                    width: 56,
                    height: 56,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${listingWhenLabel(data)} · ${homePlaceLabel(data)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(color: colors.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      homeCategoryLabel(data),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: text.labelSmall?.copyWith(color: colors.ink),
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

class CityMenu extends StatelessWidget {
  const CityMenu({super.key, required this.city, required this.onChanged});

  final String city;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        onTap: () => showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          builder: (sheetContext) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final name in ['All cities', ...board.cities])
                    ChoiceChip(
                      label: Text(name == 'Bangalore' ? 'Bengaluru' : name),
                      selected: name == 'All cities'
                          ? city.isEmpty
                          : city == name,
                      onSelected: (_) {
                        onChanged(name == 'All cities' ? '' : name);
                        Navigator.pop(sheetContext);
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.location_on, size: 18, color: colors.accent),
              const SizedBox(width: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 180),
                child: Text(
                  displayCity(city),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(Icons.expand_more, size: 18, color: colors.muted),
            ],
          ),
        ),
      ),
    );
  }
}
