import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'app_theme.dart';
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
  });

  final Map<String, dynamic> data;
  final VoidCallback onTap;
  final double? width;
  final int? rank;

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
    final imageUrl = (data['image_url'] ?? '').toString();

    final card = Material(
      color: colors.card,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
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
                  _Cover(url: imageUrl, tint: tint, icon: style.icon, ink: ink),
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
            Padding(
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
          borderRadius: BorderRadius.circular(22),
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
    required this.styleId,
    this.category,
    this.focus,
    this.format,
    this.art,
    this.icon,
  });

  final String label;
  final String styleId;
  final String? category;
  final String? focus;
  final String? format;
  final String? art;
  final IconData? icon;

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

/// Home category tiles. The first 16 fill four rows; the rest stay behind More filters.
const exploreCategories = <ExploreCategory>[
  ExploreCategory(label: 'Art', styleId: 'arts', category: 'Arts', art: 'arts'),
  ExploreCategory(
    label: 'Music',
    styleId: 'music',
    category: 'Music',
    art: 'music',
  ),
  ExploreCategory(
    label: 'Dance',
    styleId: 'arts',
    category: 'Music',
    focus: 'Dance',
    icon: Icons.directions_run,
  ),
  ExploreCategory(
    label: 'Tuition',
    styleId: 'curriculum',
    category: 'Curriculum',
    art: 'curriculum',
  ),
  ExploreCategory(
    label: 'Chess',
    styleId: 'trading',
    focus: 'Chess',
    icon: Icons.grid_on,
  ),
  ExploreCategory(
    label: 'Yoga',
    styleId: 'yoga',
    category: 'Yoga',
    art: 'yoga',
  ),
  ExploreCategory(
    label: 'Coding',
    styleId: 'ai_tools',
    category: 'AI Tools',
    art: 'ai_tools',
  ),
  ExploreCategory(
    label: 'Sports',
    styleId: 'sports',
    category: 'Sports',
    art: 'sports',
  ),
  ExploreCategory(
    label: 'Drama',
    styleId: 'workshop',
    focus: 'Drama',
    icon: Icons.theater_comedy_outlined,
  ),
  ExploreCategory(
    label: 'Cooking',
    styleId: 'bhagavat_geeta',
    focus: 'Cooking',
    icon: Icons.restaurant_outlined,
  ),
  ExploreCategory(
    label: 'Events',
    styleId: 'workshop',
    format: 'event',
    art: 'event',
  ),
  ExploreCategory(
    label: 'Language',
    styleId: 'language',
    category: 'Language',
    art: 'language',
  ),
  ExploreCategory(
    label: 'Foreign Languages',
    styleId: 'foreign_languages',
    category: 'Foreign Languages',
    art: 'foreign_languages',
  ),
  ExploreCategory(
    label: 'Meditation',
    styleId: 'meditation',
    category: 'Meditation',
    art: 'meditation',
  ),
  ExploreCategory(
    label: 'Bhagavat Geeta',
    styleId: 'bhagavat_geeta',
    category: 'Bhagavat Geeta',
    art: 'bhagavat_geeta',
  ),
  ExploreCategory(
    label: 'Workshop',
    styleId: 'workshop',
    category: 'Workshop',
    art: 'workshop',
  ),
  ExploreCategory(
    label: 'Adult',
    styleId: 'adult',
    category: 'Adult',
    art: 'adult',
  ),
  ExploreCategory(
    label: 'Trading',
    styleId: 'trading',
    category: 'Trading / Stock',
    art: 'trading',
  ),
  ExploreCategory(
    label: 'Custom',
    styleId: 'custom',
    category: 'Custom',
    art: 'custom',
  ),
];

const exploreCategoryCollapsedCount = 16;

class ExploreCategories extends StatelessWidget {
  const ExploreCategories({
    super.key,
    required this.selectedCategory,
    required this.selectedFocus,
    required this.selectedFormats,
    required this.expanded,
    required this.onToggleExpanded,
    required this.onSelect,
  });

  final String? selectedCategory;
  final String? selectedFocus;
  final Set<String> selectedFormats;
  final bool expanded;
  final VoidCallback onToggleExpanded;
  final ValueChanged<ExploreCategory> onSelect;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final visible = expanded
        ? exploreCategories
        : exploreCategories.take(exploreCategoryCollapsedCount).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Explore Categories', style: text.titleLarge),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: visible.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            crossAxisSpacing: 8,
            mainAxisSpacing: 10,
            childAspectRatio: 0.64,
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

  @override
  Widget build(BuildContext context) {
    final style = categoryStyleForId(tile.styleId);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        children: [
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: style.tint,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: selected ? style.ink : Colors.transparent,
                  width: 2,
                ),
              ),
              child: Center(
                child: tile.art != null
                    ? HomeIllustration(tile.art!, size: 32)
                    : Icon(tile.icon, color: style.ink, size: 28),
              ),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 28,
            child: Text(
              tile.label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: style.ink,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                height: 1.1,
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
  });

  final String cityLabel;
  final String formatLabel;
  final VoidCallback onCity;
  final VoidCallback onFormat;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final style = text.bodyMedium?.copyWith(
      color: colors.ink,
      fontWeight: FontWeight.w600,
    );
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: onCity,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Icon(Icons.location_on, size: 18, color: colors.accent),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      cityLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
                  ),
                  Icon(Icons.expand_more, size: 18, color: colors.muted),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: InkWell(
            onTap: onFormat,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Flexible(
                    child: Text(
                      formatLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: style,
                    ),
                  ),
                  Icon(Icons.expand_more, size: 18, color: colors.muted),
                ],
              ),
            ),
          ),
        ),
      ],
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
          .limit(40)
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
class HomeHeaderStats extends StatelessWidget {
  const HomeHeaderStats({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: firestore.collection('listings').limit(40).snapshots(),
      builder: (context, snapshot) {
        final live = (snapshot.data?.docs ?? [])
            .map((doc) => {...doc.data(), 'id': doc.id})
            .toList();
        final source = catalogueOrDemo(live);
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _HeaderStat(value: learnerCount(source), label: 'Learners'),
            Container(width: 1, height: 24, color: AppPalette.of(context).line),
            _HeaderStat(value: masterCount(source), label: 'Masters'),
          ],
        );
      },
    );
  }
}

class _HeaderStat extends StatelessWidget {
  const _HeaderStat({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$value', style: text.titleMedium?.copyWith(color: colors.ink)),
          const SizedBox(height: 1),
          Text(label, style: text.labelSmall?.copyWith(color: colors.muted)),
        ],
      ),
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
      icon: Icons.auto_stories_outlined,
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

class FreshPostsSheet extends StatelessWidget {
  const FreshPostsSheet({
    super.key,
    required this.controller,
    required this.onOpen,
  });

  final ScrollController controller;
  final ValueChanged<Map<String, dynamic>> onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: firestore.collection('listings').limit(40).snapshots(),
      builder: (context, snapshot) {
        final live = (snapshot.data?.docs ?? [])
            .map((doc) => {...doc.data(), 'id': doc.id})
            .toList();
        final source = catalogueOrDemo(live);
        final today = source.where(postedToday).toList();
        final yesterday = source.where(postedYesterday).toList();
        return DefaultTabController(
          length: 2,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Just posted', style: text.titleLarge),
                ),
              ),
              const TabBar(
                tabs: [
                  Tab(text: 'Today'),
                  Tab(text: 'Yesterday'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _FreshList(
                      items: today,
                      controller: controller,
                      onOpen: onOpen,
                      empty: 'Nothing new today yet.',
                    ),
                    _FreshList(
                      items: yesterday,
                      controller: null,
                      onOpen: onOpen,
                      empty: 'Nothing was posted yesterday.',
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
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
        return CourseCard(data: data, onTap: () => onOpen(data));
      },
    );
  }
}
