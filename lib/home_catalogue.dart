import 'app_icons.dart';
import 'app_surfaces.dart';
import 'ist_calendar.dart';
import 'opening_popup.dart';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'app_footer.dart';
import 'app_theme.dart';
import 'card_thumb.dart';
import 'category_style.dart';
import 'home_illustrations.dart';
import 'firestore_database.dart';
import 'madhura_board.dart' as board;
import 'seed/bangalore_demo.dart';
import 'wishlist.dart';

/// Image-led class card used on Home rails and the Classes list.
class CourseCard extends StatelessWidget {
  const CourseCard({
    super.key,
    required this.data,
    required this.onTap,
    this.width,
    this.rank,
    this.shadeIndex = 0,
  });

  final Map<String, dynamic> data;
  final VoidCallback onTap;
  final double? width;
  final int? rank;
  final int shadeIndex;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final style = categoryStyleFor(data);
    final ink = style.ink;
    final tint = style.tint;
    final title = (data['title'] ?? 'Class').toString();
    final educator = (data['creatorName'] ?? '').toString();
    final rating = ratingOf(data);
    final enrolled = enrolledCount(data);
    final price = board.listingPrice(data);
    final categoryId = (data['category'] ?? '').toString();
    final categoryName =
        board.categoryIds.entries
            .where((entry) => entry.value == categoryId)
            .map((entry) => entry.key)
            .firstOrNull ??
        categoryId;
    final fresh = postedToday(data) || postedYesterday(data);
    final live = isLiveClass(data);

    final card = Material(
      color: colors.card,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: BorderSide(color: colors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: width == null ? 188 : 142,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fill(
                    child: LayoutBuilder(
                      builder: (context, constraints) => CardThumb(
                        data: data,
                        width: constraints.maxWidth,
                        height: constraints.maxHeight,
                        radius: 0,
                      ),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x00000000), Color(0x99000000)],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    top: 10,
                    child: _Pill(
                      label: categoryName,
                      background: tint,
                      foreground: ink,
                    ),
                  ),
                  if (data['verifiedMaster'] == true)
                    const Positioned(
                      right: 48,
                      top: 10,
                      child: Icon(
                        Icons.verified,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: WishlistButton(listing: data),
                  ),
                  Positioned(
                    left: 10,
                    top: 42,
                    child: _Pill(
                      label: price,
                      background: colors.card,
                      foreground: colors.ink,
                    ),
                  ),
                  if (rank != null)
                    Positioned(
                      left: 10,
                      bottom: 10,
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: colors.card,
                        child: Text(
                          '$rank',
                          style: text.labelLarge?.copyWith(color: ink),
                        ),
                      ),
                    ),
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: Row(
                      children: [
                        if (live)
                          const _Pill(
                            label: 'LIVE',
                            background: Color(0xFFFCE8EC),
                            foreground: Color(0xFF9F1239),
                          ),
                        if (live && fresh) const SizedBox(width: 6),
                        if (fresh)
                          const _Pill(
                            label: 'NEW',
                            background: Color(0xFFFBF1E6),
                            foreground: Color(0xFF92400E),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: AppDesign.cardGradient(shadeIndex),
              ),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall?.copyWith(height: 1.25),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 12,
                        backgroundColor: tint,
                        child: Text(
                          educator.isEmpty
                              ? 'M'
                              : educator.characters.first.toUpperCase(),
                          style: text.labelSmall?.copyWith(
                            color: ink,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          educator.isEmpty ? 'Master Class' : educator,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(color: colors.ink),
                        ),
                      ),
                      if (rating != null) ...[
                        const Icon(
                          Icons.star_rounded,
                          size: 16,
                          color: Color(0xFFD97706),
                        ),
                        Text(
                          rating.toStringAsFixed(1),
                          style: text.labelSmall?.copyWith(color: colors.ink),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    enrolled == 1
                        ? '1 learner joined'
                        : '$enrolled learners joined',
                    style: text.bodySmall?.copyWith(color: colors.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return SizedBox(
      width: width,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: ink.withValues(alpha: 0.1),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: card,
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({
    required this.url,
    required this.tint,
    required this.icon,
    required this.ink,
  });

  final String url;
  final Color tint;
  final IconData icon;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: tint,
      child: Center(child: Icon(icon, color: ink, size: 36)),
    );
    if (url.isEmpty) return fallback;
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      memCacheWidth: 480,
      maxWidthDiskCache: 960,
      placeholder: (_, _) => ColoredBox(color: tint),
      errorWidget: (_, _, _) => fallback,
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: foreground, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class PromoCarousel extends StatefulWidget {
  const PromoCarousel({super.key, required this.onOpen});

  final void Function(String format, {String? focusCategory}) onOpen;

  @override
  State<PromoCarousel> createState() => _PromoCarouselState();
}

class _PromoCarouselState extends State<PromoCarousel> {
  final controller = PageController(viewportFraction: 0.88);
  int page = 0;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final banners = [
      _Banner(
        kicker: 'THIS WEEK',
        title: 'Music, from first note\nto open mic',
        style: categoryStyleForId('music'),
        onTap: () => widget.onOpen('online', focusCategory: 'Music'),
      ),
      _Banner(
        kicker: 'NEAR YOU',
        title: 'Yoga and calm\nin Bangalore',
        style: categoryStyleForId('yoga'),
        onTap: () => widget.onOpen('physical', focusCategory: 'Yoga'),
      ),
      _Banner(
        kicker: 'SHOW UP',
        title: 'Ten competitions\nto enter',
        style: categoryStyleForId('sports'),
        onTap: () => widget.onOpen('competition'),
      ),
    ];
    return Column(
      children: [
        SizedBox(
          height: 168,
          child: PageView.builder(
            controller: controller,
            itemCount: banners.length,
            onPageChanged: (value) => setState(() => page = value),
            itemBuilder: (context, index) {
              final banner = banners[index];
              final ink = banner.style.ink;
              return Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: banner.onTap,
                    borderRadius: BorderRadius.circular(24),
                    child: Ink(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: banner.style.gradient,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              banner.kicker,
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(color: ink, letterSpacing: 1.1),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              banner.title,
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(color: ink, height: 1.15),
                            ),
                            const Spacer(),
                            Row(
                              children: [
                                Text(
                                  'See classes',
                                  style: TextStyle(
                                    color: ink,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(Icons.arrow_forward, color: ink, size: 18),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var index = 0; index < banners.length; index++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                height: 6,
                width: page == index ? 18 : 6,
                decoration: BoxDecoration(
                  color: page == index
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.outline,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Banner {
  const _Banner({
    required this.kicker,
    required this.title,
    required this.style,
    required this.onTap,
  });

  final String kicker;
  final String title;
  final CategoryStyle style;
  final VoidCallback onTap;
}

class ExploreCategory {
  const ExploreCategory({
    required this.label,
    required this.pictogram,
    this.category,
    this.focus,
    this.format,
  });

  final String label;

  /// Twemoji file name under assets/category_emoji, without the extension.
  final String pictogram;
  final String? category;
  final String? focus;
  final String? format;

  bool isSelected({
    required String? selectedCategory,
    required String? selectedFocus,
    required Set<String> selectedFormats,
  }) {
    if (format != null) {
      return selectedFormats.length == 1 &&
          selectedFormats.contains(format) &&
          selectedCategory == null &&
          selectedFocus == null;
    }
    return selectedCategory == category && selectedFocus == focus;
  }
}

/// Home category tiles. The first eight fill two rows; the rest stay behind More filters.
/// Pictograms are Twemoji (CC-BY 4.0) so Android and iOS show the same colour artwork.
const exploreCategories = <ExploreCategory>[
  ExploreCategory(label: 'Art', pictogram: 'art', category: 'Arts'),
  ExploreCategory(label: 'Music', pictogram: 'music', category: 'Music'),
  ExploreCategory(
    label: 'Dance',
    pictogram: 'dance',
    category: 'Music',
    focus: 'Dance',
  ),
  ExploreCategory(
    label: 'Tuition',
    pictogram: 'tuition',
    category: 'Curriculum',
  ),
  ExploreCategory(label: 'Chess', pictogram: 'chess', focus: 'Chess'),
  ExploreCategory(label: 'Yoga', pictogram: 'yoga', category: 'Yoga'),
  ExploreCategory(label: 'Coding', pictogram: 'coding', category: 'AI Tools'),
  ExploreCategory(label: 'Sports', pictogram: 'sports', category: 'Sports'),
  ExploreCategory(label: 'Drama', pictogram: 'drama', focus: 'Drama'),
  ExploreCategory(label: 'Cooking', pictogram: 'cooking', focus: 'Cooking'),
  ExploreCategory(label: 'Events', pictogram: 'events', format: 'event'),
  ExploreCategory(
    label: 'Language',
    pictogram: 'language',
    category: 'Language',
  ),
  ExploreCategory(
    label: 'Foreign Languages',
    pictogram: 'foreign',
    category: 'Foreign Languages',
  ),
  ExploreCategory(
    label: 'Meditation',
    pictogram: 'meditation',
    category: 'Meditation',
  ),
  ExploreCategory(
    label: 'Bhagavat Geeta',
    pictogram: 'geeta',
    category: 'Bhagavat Geeta',
  ),
  ExploreCategory(
    label: 'Workshop',
    pictogram: 'workshop',
    category: 'Workshop',
  ),
  ExploreCategory(label: 'Adult', pictogram: 'adult', category: 'Adult'),
  ExploreCategory(
    label: 'Trading',
    pictogram: 'trading',
    category: 'Trading / Stock',
  ),
  ExploreCategory(label: 'Custom', pictogram: 'custom', category: 'Custom'),
];

/// Four columns × three rows keeps the default Home filter view compact.
const exploreCategoryCollapsedCount = 12;

class ExploreCategories extends StatelessWidget {
  const ExploreCategories({
    super.key,
    required this.selectedCategory,
    required this.selectedFocus,
    required this.selectedFormats,
    required this.expanded,
    required this.onToggleExpanded,
    required this.onSelect,
    this.tiles = exploreCategories,
    this.onAllClasses,
    this.showHeading = true,
  });

  final String? selectedCategory;
  final String? selectedFocus;
  final Set<String> selectedFormats;
  final bool expanded;
  final VoidCallback onToggleExpanded;
  final ValueChanged<ExploreCategory> onSelect;
  final List<ExploreCategory> tiles;
  final VoidCallback? onAllClasses;
  final bool showHeading;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final visible = expanded
        ? tiles
        : tiles.take(exploreCategoryCollapsedCount).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeading)
          AppSectionHeader(
            title: 'Explore Categories',
            action: onAllClasses == null ? null : 'All classes',
            onAction: onAllClasses,
          ),
        if (showHeading) const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: visible.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: 118,
          ),
          itemBuilder: (context, index) {
            final tile = visible[index];
            final selected = tile.isSelected(
              selectedCategory: selectedCategory,
              selectedFocus: selectedFocus,
              selectedFormats: selectedFormats,
            );
            return _ExploreTile(
              tile: tile,
              selected: selected,
              onTap: () => onSelect(tile),
            );
          },
        ),
        Align(
          alignment: Alignment.center,
          child: TextButton.icon(
            onPressed: onToggleExpanded,
            icon: Icon(expanded ? Icons.expand_less : Icons.expand_more),
            label: Text(expanded ? 'Fewer filters' : 'More filters'),
            style: TextButton.styleFrom(foregroundColor: colors.ink),
          ),
        ),
      ],
    );
  }
}

class _ExploreTile extends StatelessWidget {
  const _ExploreTile({
    required this.tile,
    required this.selected,
    required this.onTap,
  });

  final ExploreCategory tile;
  final bool selected;
  final VoidCallback onTap;

  static const _tileGrey = Color(0xFF4B5057);

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? colors.accent : _tileGrey,
                width: selected ? 2 : 1.5,
              ),
            ),
            child: SvgPicture.asset(
              'assets/category_emoji/${tile.pictogram}.svg',
              width: 30,
              height: 30,
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: Center(
              child: Text(
                tile.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.ink,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  height: 1.15,
                  fontSize: 11,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class HomeFormatCityBar extends StatelessWidget {
  const HomeFormatCityBar({
    super.key,
    required this.cityLabel,
    required this.formatLabel,
    required this.onCity,
    required this.onFormat,
    this.dark = false,
  });

  final String cityLabel;
  final String formatLabel;
  final VoidCallback onCity;
  final VoidCallback onFormat;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final style = text.bodyMedium?.copyWith(
      color: dark ? Colors.white : colors.ink,
      fontWeight: FontWeight.w600,
    );
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: onFormat,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Icon(
                    Icons.tune_rounded,
                    size: 18,
                    color: dark ? Colors.white : colors.ink,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      formatLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
                  ),
                  Icon(
                    Icons.expand_more,
                    size: 18,
                    color: dark ? Colors.white70 : colors.muted,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: InkWell(
            onTap: onCity,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Icon(
                    Icons.location_on,
                    size: 18,
                    color: dark ? Colors.white : colors.accent,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      cityLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: style,
                    ),
                  ),
                  Icon(
                    Icons.expand_more,
                    size: 18,
                    color: dark ? Colors.white70 : colors.muted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

String homeCategoryLabel(Map<String, dynamic> data) {
  final id = (data['category'] ?? '').toString();
  return board.categoryIds.entries
          .where((entry) => entry.value == id)
          .map((entry) => entry.key)
          .firstOrNull ??
      (id.isEmpty ? 'Class' : id);
}

String homePlaceLabel(Map<String, dynamic> data) {
  if (board.listingFormat(data) == 'online') return 'Online';
  final area = (data['area'] ?? '').toString().trim();
  final city = (data['city'] ?? '').toString().trim();
  final cityLabel = city.toLowerCase() == 'bangalore' ? 'Bengaluru' : city;
  if (area.isEmpty) return cityLabel.isEmpty ? 'In person' : cityLabel;
  return cityLabel.isEmpty ? area : '$area · $cityLabel';
}

/// This week's nearby physical classes in a single horizontal row.
class HomePhysicalWeekRail extends StatelessWidget {
  const HomePhysicalWeekRail({
    super.key,
    required this.listings,
    required this.city,
    required this.onOpen,
  });

  final List<Map<String, dynamic>> listings;
  final String city;
  final ValueChanged<Map<String, dynamic>> onOpen;

  @override
  Widget build(BuildContext context) {
    final items = listings.where((item) {
      if (board.listingFormat(item) != 'physical') return false;
      final days = daysUntilStart(item);
      return days >= 0 &&
          days <= 7 &&
          (item['city'] ?? '').toString().toLowerCase() == city.toLowerCase();
    }).toList()..sort((a, b) => daysUntilStart(a).compareTo(daysUntilStart(b)));
    return _PhysicalWeekRail(items: items, city: city, onOpen: onOpen);
  }
}

/// One-row Home rail for listings starting in the next seven days.
class HomeWeeklyListingRail extends StatelessWidget {
  const HomeWeeklyListingRail({
    super.key,
    required this.listings,
    required this.format,
    required this.title,
    required this.city,
    required this.onOpen,
    required this.onViewAll,
  });

  final List<Map<String, dynamic>> listings;
  final String format;
  final String title;
  final String city;
  final ValueChanged<Map<String, dynamic>> onOpen;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final isCompetition = format == 'competition';
    final items = listings.where((item) {
      final days = daysUntilStart(item);
      final listingCity = (item['city'] ?? '').toString();
      return board.listingFormat(item) == format &&
          days >= 0 &&
          days <= 7 &&
          (city.isEmpty ||
              listingCity.isEmpty ||
              listingCity.toLowerCase() == city.toLowerCase());
    }).toList()..sort((a, b) => daysUntilStart(a).compareTo(daysUntilStart(b)));
    return Column(
      children: [
        _WeekSectionHeader(
          title: title,
          onViewAll: onViewAll,
          centerViewAll: isCompetition,
          headingSizeIncrease: 1,
          iconOnlyViewAll: true,
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          Text(
            'No ${format == 'event' ? 'events' : 'competitions'} start this week.',
          )
        else
          LayoutBuilder(
            builder: (context, constraints) => SizedBox(
              height: isCompetition ? 148 : 232,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: items.length,
                separatorBuilder: (_, _) =>
                    SizedBox(width: isCompetition ? 4 : 8),
                itemBuilder: (context, index) => _DemoWeekCard(
                  data: items[index],
                  width: isCompetition ? constraints.maxWidth * .8 : 176,
                  compactTitle: isCompetition,
                  onOpen: () => onOpen(items[index]),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Online classes starting this week, in two horizontal rows.
class HomeOnlineWeekSection extends StatelessWidget {
  const HomeOnlineWeekSection({
    super.key,
    required this.listings,
    required this.onOpen,
  });

  final List<Map<String, dynamic>> listings;
  final ValueChanged<Map<String, dynamic>> onOpen;

  @override
  Widget build(BuildContext context) {
    final items = listings.where((item) {
      final days = daysUntilStart(item);
      return board.listingFormat(item) == 'online' &&
          !isDemoListing(item) &&
          days >= 0 &&
          days <= 7;
    }).toList()..sort((a, b) => daysUntilStart(a).compareTo(daysUntilStart(b)));
    return _OnlineWeekGrid(items: items, onOpen: onOpen);
  }
}

/// Demo rail.
class HomeDiscoveries extends StatefulWidget {
  const HomeDiscoveries({
    super.key,
    required this.listings,
    required this.onOpen,
  });

  final List<Map<String, dynamic>> listings;
  final ValueChanged<Map<String, dynamic>> onOpen;

  @override
  State<HomeDiscoveries> createState() => _HomeDiscoveriesState();
}

class _HomeDiscoveriesState extends State<HomeDiscoveries> {
  @override
  Widget build(BuildContext context) {
    final allDemos = demosThisWeek(widget.listings);
    final onlineDemos = allDemos
        .where((item) => board.listingFormat(item) == 'online')
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (onlineDemos.isNotEmpty) ...[
          _DemoWeekRail(
            demos: onlineDemos,
            allDemos: allDemos,
            onOpen: widget.onOpen,
          ),
          const SizedBox(height: 14),
          const _WeekBarLine(),
          const SizedBox(height: 22),
        ],
      ],
    );
  }
}

class _PhysicalWeekRail extends StatelessWidget {
  const _PhysicalWeekRail({
    required this.items,
    required this.city,
    required this.onOpen,
    // ignore: unused_element_parameter
    this.title = 'Physical classes this week',
    // ignore: unused_element_parameter
    this.emptyMessage = 'No physical classes start this week in this city.',
    // ignore: unused_element_parameter
    this.twoRowsHorizontal = false,
  });

  final List<Map<String, dynamic>> items;
  final String city;
  final ValueChanged<Map<String, dynamic>> onOpen;
  final String title;
  final String emptyMessage;
  final bool twoRowsHorizontal;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _WeekSectionHeader(
        title: title,
        subtitle: city.isEmpty
            ? null
            : 'In ${city.toLowerCase() == 'bangalore' ? 'Bengaluru' : city}',
        onViewAll: items.isEmpty
            ? null
            : () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SpotlightListPage(
                    title: title,
                    items: items,
                    itemBuilder: (data) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _DemoWeekCard(
                        data: data,
                        onOpen: () => onOpen(data),
                      ),
                    ),
                  ),
                ),
              ),
      ),
      const SizedBox(height: 12),
      if (items.isEmpty)
        Text(emptyMessage)
      else if (twoRowsHorizontal)
        Stack(
          children: [
            SizedBox(
              height: 476,
              child: GridView.builder(
                scrollDirection: Axis.horizontal,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisExtent: 176,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: items.length,
                itemBuilder: (context, index) => _DemoWeekCard(
                  data: items[index],
                  onOpen: () => onOpen(items[index]),
                ),
              ),
            ),
            const Positioned(
              right: 2,
              top: 220,
              child: IgnorePointer(
                child: CircleAvatar(
                  radius: 17,
                  backgroundColor: Colors.black54,
                  child: Icon(
                    Icons.arrow_forward_ios,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        )
      else
        Stack(
          children: [
            SizedBox(
              height: 232,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) => _DemoWeekCard(
                  data: items[index],
                  width: 176,
                  onOpen: () => onOpen(items[index]),
                ),
              ),
            ),
            if (items.length > 1)
              const Positioned(
                right: 2,
                top: 100,
                child: IgnorePointer(
                  child: CircleAvatar(
                    radius: 17,
                    backgroundColor: Colors.black54,
                    child: Icon(
                      Icons.arrow_forward_ios,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
    ],
  );
}

class _OnlineWeekGrid extends StatefulWidget {
  const _OnlineWeekGrid({required this.items, required this.onOpen});

  final List<Map<String, dynamic>> items;
  final ValueChanged<Map<String, dynamic>> onOpen;

  @override
  State<_OnlineWeekGrid> createState() => _OnlineWeekGridState();
}

class _OnlineWeekGridState extends State<_OnlineWeekGrid> {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _WeekSectionHeader(
          title: 'Online classes this week',
          onViewAll: widget.items.isEmpty
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => SpotlightListPage(
                      title: 'Online classes this week',
                      items: widget.items,
                      itemBuilder: (data) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _DemoWeekCard(
                          data: data,
                          onOpen: () => widget.onOpen(data),
                        ),
                      ),
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 12),
        if (widget.items.isEmpty)
          const Text('No online classes start this week.')
        else
          Stack(
            children: [
              SizedBox(
                height: 476,
                child: GridView.builder(
                  scrollDirection: Axis.horizontal,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisExtent: 176,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: widget.items.length,
                  itemBuilder: (context, index) => _DemoWeekCard(
                    data: widget.items[index],
                    onOpen: () => widget.onOpen(widget.items[index]),
                  ),
                ),
              ),
              const Positioned(
                right: 2,
                top: 220,
                child: IgnorePointer(
                  child: CircleAvatar(
                    radius: 17,
                    backgroundColor: Colors.black54,
                    child: Icon(
                      Icons.arrow_forward_ios,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _DemoWeekRail extends StatelessWidget {
  const _DemoWeekRail({
    required this.demos,
    required this.allDemos,
    required this.onOpen,
  });

  final List<Map<String, dynamic>> demos;
  final List<Map<String, dynamic>> allDemos;
  final ValueChanged<Map<String, dynamic>> onOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _WeekSectionHeader(
          title: 'Online demo classes this week',
          onViewAll: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => _DemoWeekPage(demos: allDemos, onOpen: onOpen),
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        Stack(
          children: [
            SizedBox(
              height: 476,
              child: GridView.builder(
                scrollDirection: Axis.horizontal,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisExtent: 176,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: demos.length,
                itemBuilder: (context, index) {
                  final data = demos[index];
                  return _DemoWeekCard(data: data, onOpen: () => onOpen(data));
                },
              ),
            ),
            const Positioned(
              right: 2,
              top: 220,
              child: IgnorePointer(
                child: CircleAvatar(
                  radius: 17,
                  backgroundColor: Colors.black54,
                  child: Icon(
                    Icons.arrow_forward_ios,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _WeekSectionHeader extends StatelessWidget {
  const _WeekSectionHeader({
    required this.title,
    this.subtitle,
    this.onViewAll,
    this.centerViewAll = false,
    this.headingSizeIncrease = 0,
    this.iconOnlyViewAll = false,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onViewAll;
  final bool centerViewAll;
  final double headingSizeIncrease;
  final bool iconOnlyViewAll;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = AppPalette.of(context).muted;
    return SizedBox(
      width: double.infinity,
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: text.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: (text.titleSmall?.fontSize ?? 14) + headingSizeIncrease,
            ),
          ),
          if (subtitle != null)
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(color: muted),
            ),
          if (onViewAll != null)
            Align(
              alignment: centerViewAll
                  ? Alignment.center
                  : Alignment.centerRight,
              child: TextButton(
                onPressed: onViewAll,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: iconOnlyViewAll
                    ? const Icon(
                        Icons.arrow_forward_rounded,
                        semanticLabel: 'View all',
                      )
                    : const Text('View all'),
              ),
            ),
        ],
      ),
    );
  }
}

class _WeekBarLine extends StatelessWidget {
  const _WeekBarLine();

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: double.infinity,
    height: 2,
    child: ColoredBox(color: Color(0xFFE7BB79)),
  );
}

class _DemoWeekPage extends StatefulWidget {
  const _DemoWeekPage({required this.demos, required this.onOpen});

  final List<Map<String, dynamic>> demos;
  final ValueChanged<Map<String, dynamic>> onOpen;

  @override
  State<_DemoWeekPage> createState() => _DemoWeekPageState();
}

class _DemoWeekPageState extends State<_DemoWeekPage> {
  String format = 'all';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.demos
        .where((item) => format == 'all' || board.listingFormat(item) == format)
        .toList();
    return Scaffold(
      appBar: AppPageBar(title: const Text('Demo classes this week')),
      bottomNavigationBar: const AppFooter(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final option in const [
                ('all', 'All'),
                ('online', 'Online'),
                ('physical', 'Physical'),
              ])
                ChoiceChip(
                  label: Text(option.$2),
                  selected: format == option.$1,
                  onSelected: (_) => setState(() => format = option.$1),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
            const Text('No demos for this class type this week.'),
          for (final data in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _DemoWeekCard(
                data: data,
                onOpen: () => widget.onOpen(data),
              ),
            ),
        ],
      ),
    );
  }
}

class _DemoWeekCard extends StatelessWidget {
  const _DemoWeekCard({
    required this.data,
    required this.onOpen,
    this.width,
    this.compactTitle = false,
  });

  final Map<String, dynamic> data;
  final VoidCallback onOpen;
  final double? width;
  final bool compactTitle;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final style = categoryStyleFor(data);
    final title = (data['title'] ?? 'Demo class').toString();
    final imageUrl = (data['image_url'] ?? '').toString();
    final category = homeCategoryLabel(data);
    final card = Material(
      color: colors.card,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          decoration: appCardDecoration(context, radius: 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(18),
                ),
                child: SizedBox(
                  height: 84,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _Cover(
                        url: imageUrl,
                        tint: style.tint,
                        icon: style.icon,
                        ink: style.ink,
                      ),
                      Positioned(
                        left: 8,
                        top: 8,
                        right: 8,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: style.tint,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              category,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.labelSmall?.copyWith(
                                color: style.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      softWrap: true,
                      style: text.titleSmall?.copyWith(
                        height: 1.15,
                        fontSize: compactTitle ? 12 : null,
                      ),
                    ),
                    if (!compactTitle) ...[
                      const SizedBox(height: 4),
                      Text(
                        listingWhenLabel(data),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(color: colors.muted),
                      ),
                      Text(
                        homePlaceLabel(data),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(color: colors.muted),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        board.listingPrice(data),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelLarge?.copyWith(color: style.ink),
                      ),
                    ] else ...[
                      const SizedBox(height: 4),
                      Text(
                        '${listingWhenLabel(data)} · ${(data['city'] ?? '').toString().trim()} · ${board.listingPrice(data)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(color: colors.muted),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (width == null) return card;
    return SizedBox(
      width: width,
      height: compactTitle ? 148 : 232,
      child: card,
    );
  }
}

// ignore: unused_element
class _CompetitionMonth extends StatelessWidget {
  const _CompetitionMonth({
    required this.items,
    required this.expanded,
    required this.onToggle,
    required this.onOpen,
    required this.onOpenAll,
  });

  final List<Map<String, dynamic>> items;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<Map<String, dynamic>> onOpen;
  final VoidCallback onOpenAll;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final preview = items.take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _WeekSectionHeader(
          title: 'Upcoming competitions',
          subtitle: 'Next 30 days',
          onViewAll: onOpenAll,
        ),
        Align(
          alignment: Alignment.center,
          child: IconButton(
            onPressed: onToggle,
            icon: Icon(
              expanded ? Icons.expand_less : Icons.expand_more,
              color: colors.ink,
            ),
          ),
        ),
        if (expanded) ...[
          const SizedBox(height: 8),
          for (final data in preview)
            _CompetitionRow(data: data, onOpen: () => onOpen(data)),
        ],
      ],
    );
  }
}

class _CompetitionRow extends StatelessWidget {
  const _CompetitionRow({required this.data, required this.onOpen});

  final Map<String, dynamic> data;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final style = categoryStyleFor(data);
    final title = (data['title'] ?? 'Competition').toString();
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
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 96),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: style.tint,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        homeCategoryLabel(data),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelSmall?.copyWith(color: style.ink),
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

// ignore: unused_element
class _EventWeekAgenda extends StatelessWidget {
  const _EventWeekAgenda({
    required this.items,
    required this.onOpen,
    required this.onOpenAll,
  });

  final List<Map<String, dynamic>> items;
  final ValueChanged<Map<String, dynamic>> onOpen;
  final VoidCallback onOpenAll;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _WeekSectionHeader(
          title: 'Upcoming events this week',
          subtitle: 'The next 7 days',
          onViewAll: onOpenAll,
        ),
        const SizedBox(height: 12),
        for (final data in items)
          _EventAgendaRow(data: data, onOpen: () => onOpen(data)),
      ],
    );
  }
}

class _EventAgendaRow extends StatelessWidget {
  const _EventAgendaRow({required this.data, required this.onOpen});

  final Map<String, dynamic> data;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final style = categoryStyleFor(data);
    final start = classStartDate(data);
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
    final day = start == null ? '—' : '${start.day}';
    final month = start == null ? '' : months[start.month - 1];
    final title = (data['title'] ?? 'Event').toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Container(
                  width: 54,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: style.tint,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Text(
                        day,
                        style: text.titleLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface,
                          height: 1,
                        ),
                      ),
                      Text(
                        month,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelSmall?.copyWith(color: style.ink),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${listingClockLabel(data)} · ${homePlaceLabel(data)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      Text(
                        homeCategoryLabel(data),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelSmall?.copyWith(
                          color: style.ink,
                          fontWeight: FontWeight.w700,
                        ),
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

class SpotlightListPage extends StatelessWidget {
  const SpotlightListPage({
    super.key,
    required this.title,
    required this.items,
    required this.itemBuilder,
  });

  final String title;
  final List<Map<String, dynamic>> items;
  final Widget Function(Map<String, dynamic> data) itemBuilder;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppPageBar(title: Text(title)),
      bottomNavigationBar: const AppFooter(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [for (final data in items) itemBuilder(data)],
      ),
    );
  }
}

class HomeCatalogue extends StatelessWidget {
  const HomeCatalogue({
    super.key,
    required this.onOpen,
    required this.onSeeAll,
    this.listings,
    this.showStats = true,
  });

  final ValueChanged<Map<String, dynamic>> onOpen;
  final VoidCallback onSeeAll;
  final List<Map<String, dynamic>>? listings;
  final bool showStats;

  @override
  Widget build(BuildContext context) {
    if (listings != null) return _body(listings!);
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: firestore
          .collection('listings')
          .orderBy('updatedAt', descending: true)
          .limit(20)
          .snapshots(),
      builder: (context, snapshot) {
        final live = (snapshot.data?.docs ?? [])
            .map((doc) => {...doc.data(), 'id': doc.id})
            .toList();
        return _body(catalogueOrDemo(live));
      },
    );
  }

  Widget _body(List<Map<String, dynamic>> source) {
    final fresh = source.where(postedThisMonth).toList()
      ..sort((a, b) {
        final ad = postedAt(a) ?? DateTime(2000);
        final bd = postedAt(b) ?? DateTime(2000);
        return bd.compareTo(ad);
      });
    final top = [...source]
      ..sort((a, b) => enrolledCount(b).compareTo(enrolledCount(a)));
    final leaders = top.take(10).toList();
    final learners = learnerCount(source);
    final masters = masterCount(source);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showStats) ...[
          _StatStrip(learners: learners, masters: masters),
          const SizedBox(height: 22),
        ],
        AppSectionHeader(
          title: 'New This Month',
          compact: true,
          subtitle:
              'Posted in ${DateTime.now().month == 11 ? 'November' : 'the last few weeks'}',
          action: 'See all',
          onAction: onSeeAll,
        ),
        const SizedBox(height: 12),
        _Rail(items: fresh.take(12).toList(), onOpen: onOpen),
        const SizedBox(height: 22),
        AppSectionHeader(
          title: 'Top 10 Most Joined Classes',
          compact: true,
          subtitle: 'Ranked by learners who joined',
          action: 'See all',
          onAction: onSeeAll,
        ),
        const SizedBox(height: 12),
        _Rail(items: leaders, onOpen: onOpen, ranked: true),
      ],
    );
  }
}

/// Live learner and master totals, designed for the Home header.
class HomeHeaderStats extends StatefulWidget {
  const HomeHeaderStats({super.key, required this.logo});

  final Widget logo;

  @override
  State<HomeHeaderStats> createState() => _HomeHeaderStatsState();
}

class _HomeHeaderStatsState extends State<HomeHeaderStats> {
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: firestore.collection('statistics').doc('members').snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data();
        return _stats(
          context,
          (data?['masters'] as num?)?.toInt(),
          (data?['learners'] as num?)?.toInt(),
        );
      },
    );
  }

  Widget _stats(BuildContext context, int? masterTotal, int? learnerTotal) {
    Widget count(IconData icon, int? value, String label) => Tooltip(
      message: label,
      child: Semantics(
        label: '$label: ${value ?? "unavailable"}',
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16),
            const SizedBox(width: 3),
            Text(
              value?.toString() ?? '—',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        count(Icons.person_outline, learnerTotal, 'Learners'),
        const SizedBox(height: 4),
        count(AppIcons.teacher, masterTotal, 'Masters'),
      ],
    );
  }
}

/// Two matching quick links for classes that are about to begin.
class StartingThisWeek extends StatelessWidget {
  const StartingThisWeek({super.key, required this.onOpen});

  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    const style = CategoryStyle(
      tint: Color(0xFFEDE8FF),
      ink: Color(0xFF4526AA),
      icon: AppIcons.classes,
      gradient: [Color(0xFFEDE8FF), Color(0xFFDCD2FF)],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSectionHeader(
          title: 'Classes starting this week',
          subtitle: 'Plan your next session early',
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 168,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _FormatTile(
                title: 'Classes',
                countLabel: 'Browse classes',
                art: 'online',
                style: style,
                onTap: () => onOpen('online'),
              ),
              const SizedBox(width: 12),
              _FormatTile(
                title: 'Competitions',
                countLabel: 'See what is next',
                art: 'competition',
                style: style,
                onTap: () => onOpen('competition'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatStrip extends StatelessWidget {
  const _StatStrip({required this.learners, required this.masters});

  final int learners;
  final int masters;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StatCard(
            label: 'Learners',
            value: '$learners',
            icon: Icons.groups_rounded,
            style: categoryStyleForId('language'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            label: 'Masters',
            value: '$masters',
            icon: Icons.school_rounded,
            style: categoryStyleForId('arts'),
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.style,
  });

  final String label;
  final String value;
  final IconData icon;
  final CategoryStyle style;

  @override
  Widget build(BuildContext context) {
    final ink = style.ink;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: style.tint,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(icon, color: ink),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(color: ink),
                ),
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: ink),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.items, required this.onOpen, this.ranked = false});

  final List<Map<String, dynamic>> items;
  final ValueChanged<Map<String, dynamic>> onOpen;
  final bool ranked;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Text(
        'Nothing new in this list yet.',
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: AppPalette.of(context).muted),
      );
    }
    return SizedBox(
      height: 292,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final data = items[index];
          return CourseCard(
            shadeIndex: index,
            data: data,
            width: 236,
            rank: ranked ? index + 1 : null,
            onTap: () => onOpen(data),
          );
        },
      ),
    );
  }
}

class LearnYourWay extends StatelessWidget {
  const LearnYourWay({super.key, required this.listings, required this.onOpen});

  final List<Map<String, dynamic>> listings;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final tiles = [
      (
        format: 'online',
        title: 'Online',
        art: 'online',
        style: categoryStyleForId('language'),
      ),
      (
        format: 'physical',
        title: 'Physical',
        art: 'physical',
        style: categoryStyleForId('yoga'),
      ),
      (
        format: 'competition',
        title: 'Competition',
        art: 'competition',
        style: categoryStyleForId('sports'),
      ),
      (
        format: 'event',
        title: 'Events',
        art: 'event',
        style: categoryStyleForId('workshop'),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Learn your way', style: text.titleLarge),
        const SizedBox(height: 4),
        Text(
          'Pick a format to browse',
          style: text.bodySmall?.copyWith(color: colors.muted),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 168,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: tiles.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final tile = tiles[index];
              final count = listings
                  .where((item) => board.listingFormat(item) == tile.format)
                  .length;
              final noun = tile.format == 'event'
                  ? (count == 1 ? 'event' : 'events')
                  : (count == 1 ? 'class' : 'classes');
              return _FormatTile(
                title: tile.title,
                countLabel: '$count $noun',
                art: tile.art,
                style: tile.style,
                onTap: () => onOpen(tile.format),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _FormatTile extends StatelessWidget {
  const _FormatTile({
    required this.title,
    required this.countLabel,
    required this.art,
    required this.style,
    required this.onTap,
  });

  final String title;
  final String countLabel;
  final String art;
  final CategoryStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SizedBox(
      width: 156,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: style.gradient,
              ),
              boxShadow: [
                BoxShadow(
                  color: style.ink.withValues(alpha: 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  HomeIllustration(art, size: 52),
                  const Spacer(),
                  Text(
                    title,
                    style: text.titleMedium?.copyWith(color: style.ink),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    countLabel,
                    style: text.bodySmall?.copyWith(color: style.ink),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: style.ink.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        color: style.ink,
                        size: 16,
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

class DemoClassesSoon extends StatelessWidget {
  const DemoClassesSoon({
    super.key,
    required this.listings,
    required this.onOpen,
  });

  final List<Map<String, dynamic>> listings;
  final ValueChanged<Map<String, dynamic>> onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final demos = demosStartingSoon(listings);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Demo classes starting soon', style: text.titleLarge),
        const SizedBox(height: 4),
        Text(
          'Free trials in the next 10 days',
          style: text.bodySmall?.copyWith(color: colors.muted),
        ),
        const SizedBox(height: 12),
        if (demos.isEmpty)
          Text(
            'No demos in the next 10 days.',
            style: text.bodyMedium?.copyWith(color: colors.muted),
          )
        else
          SizedBox(
            height: 280,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: demos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                return _DemoCard(
                  data: demos[index],
                  onOpen: () => onOpen(demos[index]),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _DemoCard extends StatelessWidget {
  const _DemoCard({required this.data, required this.onOpen});

  final Map<String, dynamic> data;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final style = categoryStyleFor(data);
    final title = (data['title'] ?? 'Demo class').toString();
    final educator = (data['creatorName'] ?? '').toString();
    final imageUrl = (data['image_url'] ?? '').toString();
    final categoryId = (data['category'] ?? '').toString();
    final categoryName =
        board.categoryIds.entries
            .where((entry) => entry.value == categoryId)
            .map((entry) => entry.key)
            .firstOrNull ??
        categoryId;
    return SizedBox(
      width: 230,
      child: Material(
        color: AppPalette.of(context).card,
        elevation: 0,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(22),
          child: Ink(
            decoration: appCardDecoration(context, radius: 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(22),
                  ),
                  child: SizedBox(
                    height: 96,
                    width: double.infinity,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _Cover(
                          url: imageUrl,
                          tint: style.tint,
                          icon: style.icon,
                          ink: style.ink,
                        ),
                        Positioned(
                          left: 10,
                          top: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: style.tint,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: style.ink.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Text(
                              startCountdown(data),
                              style: text.labelSmall?.copyWith(
                                color: style.ink,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        categoryName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelSmall?.copyWith(color: style.ink),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleSmall,
                      ),
                      if (educator.isNotEmpty)
                        Text(
                          educator,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(
                            color: AppPalette.of(context).muted,
                          ),
                        ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: onOpen,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(36),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            backgroundColor: style.tint,
                            foregroundColor: style.ink,
                          ),
                          child: const Text('Book free demo'),
                        ),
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

class FreshPostsSheet extends StatefulWidget {
  const FreshPostsSheet({
    super.key,
    required this.controller,
    required this.onOpen,
  });
  final ScrollController controller;
  final ValueChanged<Map<String, dynamic>> onOpen;
  @override
  State<FreshPostsSheet> createState() => _FreshPostsSheetState();
}

class _FreshPostsSheetState extends State<FreshPostsSheet> {
  static Future<List<Map<String, dynamic>>>? _cachedPosts;
  static DateTime? _fetchedAt;
  static String? _cacheDay;
  late final Future<List<Map<String, dynamic>>> posts = _loadPosts();

  static Future<List<Map<String, dynamic>>> _loadPosts() {
    final now = DateTime.now();
    final day = asIst(now).toIso8601String().substring(0, 10);
    if (_cachedPosts != null &&
        _cacheDay == day &&
        _fetchedAt != null &&
        now.difference(_fetchedAt!) < const Duration(minutes: 10)) {
      return _cachedPosts!;
    }
    _cacheDay = day;
    _fetchedAt = now;
    _cachedPosts = firestore
        .collection('listings')
        .where('start_date', isGreaterThanOrEqualTo: day)
        .where(
          'start_date',
          isLessThanOrEqualTo: asIst(now)
              .add(const Duration(days: 7))
              .toIso8601String()
              .substring(0, 10),
        )
        .orderBy('start_date')
        .limit(20)
        .get()
        .then(
          (snapshot) => snapshot.docs
              .map((doc) => {...doc.data(), 'id': doc.id})
              .toList(),
        )
        .catchError((Object error, StackTrace stack) {
          _cachedPosts = null;
          Error.throwWithStackTrace(error, stack);
        });
    return _cachedPosts!;
  }

  late final Future<List<Map<String, dynamic>>> selected = posts.then(
    (records) => pickOpeningPosts(records, now: DateTime.now()),
  );

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<List<Map<String, dynamic>>>(
        future: selected,
        builder: (context, snapshot) {
          final items = snapshot.data ?? const <Map<String, dynamic>>[];
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Coming up this week',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Expanded(
                child: snapshot.connectionState == ConnectionState.waiting
                    ? const Center(child: CircularProgressIndicator())
                    : _FreshList(
                        items: items,
                        controller: widget.controller,
                        onOpen: widget.onOpen,
                        empty: snapshot.hasError
                            ? 'Could not load upcoming posts. Please try again.'
                            : 'No classes, competitions, or events starting within a week.',
                      ),
              ),
            ],
          );
        },
      );
}

class _FreshList extends StatelessWidget {
  const _FreshList({
    required this.items,
    required this.controller,
    required this.onOpen,
    required this.empty,
  });

  final List<Map<String, dynamic>> items;
  final ScrollController? controller;
  final ValueChanged<Map<String, dynamic>> onOpen;
  final String empty;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Center(
        child: Text(
          empty,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: AppPalette.of(context).muted),
        ),
      );
    }
    return ListView.separated(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final data = items[index];
        return CourseCard(
          data: data,
          shadeIndex: index,
          onTap: () => onOpen(data),
        );
      },
    );
  }
}
