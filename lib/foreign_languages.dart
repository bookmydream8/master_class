import 'app_icons.dart';

import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'language_icons.dart';
import 'home_motion.dart';
import 'listing_pages.dart';
import 'listing_visibility.dart';
import 'pinned_logo_header.dart';

/// Chips on the Home foreign-language section, in display order.
const foreignLanguageNames = <String>[
  'English',
  'Spanish',
  'French',
  'German',
  'Japanese',
  'Mandarin',
  'Arabic',
  'Korean',
  'Russian',
  'Italian',
  'Portuguese',
];

const foreignLanguageKeywords = <String, List<String>>{
  'English': ['english'],
  'Hindi': ['hindi'],
  'Spanish': ['spanish'],
  'French': ['french'],
  'German': ['german'],
  'Japanese': ['japanese'],
  'Mandarin': ['mandarin', 'chinese'],
  'Arabic': ['arabic'],
  'Korean': ['korean'],
  'Russian': ['russian'],
  'Italian': ['italian'],
  'Portuguese': ['portuguese'],
  'Sanskrit': ['sanskrit'],
};

bool _containsKeyword(String haystack, String keyword) {
  final needle = keyword.trim().toLowerCase();
  if (needle.isEmpty) return false;
  return haystack.contains(needle);
}

String foreignLanguageHaystack(Map<String, dynamic> data) {
  return [
    data['title'],
    data['topic'],
    data['category'],
    data['subcategory'],
    data['expertise'],
    data['about_master'],
  ].map((value) => (value ?? '').toString()).join(' ').toLowerCase();
}

/// Online, physical, academy, and demo classes that are still public.
bool isForeignLanguageCandidate(Map<String, dynamic> data) {
  if (!isPubliclyListed(data)) return false;
  if (data['is_demo'] == true || data['is_academy'] == true) return true;
  if ((data['academyId'] ?? '').toString().isNotEmpty) return true;
  final format = (data['listing_type'] ?? data['type'] ?? '').toString();
  return format == 'online' || format == 'physical';
}

bool listingMatchesForeignLanguage(Map<String, dynamic> data, String language) {
  if (!isForeignLanguageCandidate(data)) return false;
  final haystack = foreignLanguageHaystack(data);
  final keys = foreignLanguageKeywords[language] ?? [language.toLowerCase()];
  return keys.any((keyword) => _containsKeyword(haystack, keyword));
}

bool listingMatchesOtherForeignLanguage(Map<String, dynamic> data) {
  if (!isForeignLanguageCandidate(data)) return false;
  if (foreignLanguageKeywords.keys.any(
    (language) => listingMatchesForeignLanguage(data, language),
  )) {
    return false;
  }
  final haystack = foreignLanguageHaystack(data);
  return haystack.contains('language') || haystack.contains('foreign');
}

List<Map<String, dynamic>> foreignLanguageListings(
  Iterable<Map<String, dynamic>> listings,
  String language,
) {
  final matches = language == 'Others'
      ? listings.where(listingMatchesOtherForeignLanguage)
      : listings.where((item) => listingMatchesForeignLanguage(item, language));
  final seen = <String>{};
  return [
    for (final item in matches)
      if (seen.add((item['id'] ?? item['title'] ?? '').toString())) item,
  ];
}

class ForeignLanguageHomeSection extends StatelessWidget {
  const ForeignLanguageHomeSection({
    super.key,
    required this.listings,
    required this.selected,
    required this.onSelected,
    required this.onOpen,
    required this.onViewAll,
    this.onPost,
  });

  final List<Map<String, dynamic>> listings;
  final String selected;
  final ValueChanged<String> onSelected;
  final ValueChanged<Map<String, dynamic>> onOpen;
  final VoidCallback onViewAll;
  final VoidCallback? onPost;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final matches = foreignLanguageListings(listings, selected);
    final preview = matches.take(3).toList();
    const chips = [...foreignLanguageNames, 'Others'];
    const tints = [
      Color(0xFFE9F1FF),
      Color(0xFFFFF1D5),
      Color(0xFFE7F6EF),
      Color(0xFFFFE8ED),
      Color(0xFFEEE9FF),
    ];
    return Column(
      children: [
        Text(
          'Learn to speak foreign languages',
          textAlign: TextAlign.center,
          style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          'Classes tagged with a language',
          textAlign: TextAlign.center,
          style: text.bodySmall?.copyWith(color: colors.muted),
        ),
        const SizedBox(height: 12),
        for (var row = 0; row < 2; row++) ...[
          AutoLanguageRow(
            key: ValueKey('foreign-language-row-$row'),
            reverseStart: row == 1,
            children: [
              for (var index = row; index < chips.length; index += 2)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    avatar: LanguageBadge(chips[index], size: 24),
                    label: Text(chips[index]),
                    selected: chips[index] == selected,
                    showCheckmark: false,
                    selectedColor: Color.lerp(
                      tints[index % tints.length],
                      colors.accent,
                      .16,
                    ),
                    backgroundColor: tints[index % tints.length],
                    side: BorderSide(
                      color: chips[index] == selected
                          ? colors.accent
                          : colors.line,
                    ),
                    onSelected: (_) => onSelected(chips[index]),
                  ),
                ),
            ],
          ),
          if (row == 0) const SizedBox(height: 6),
        ],
        const SizedBox(height: 12),
        if (preview.isEmpty)
          Column(
            children: [
              Text(
                'No language classes yet',
                textAlign: TextAlign.center,
                style: text.bodyMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Masters can post one and tag the language.',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: colors.muted),
              ),
              if (onPost != null)
                TextButton(
                  onPressed: onPost,
                  child: const AppActionLabel(
                    icon: AppIcons.classes,
                    label: 'Post a class',
                  ),
                ),
            ],
          )
        else
          for (final item in preview)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text((item['title'] ?? 'Class').toString()),
              subtitle: Text(
                (item['subcategory'] ?? item['city'] ?? '').toString(),
              ),
              onTap: () => onOpen(item),
            ),
        const SizedBox(height: 8),
        Center(
          child: IconButton.filled(
            tooltip: 'View all',
            style: IconButton.styleFrom(
              backgroundColor: colors.accentSoft,
              foregroundColor: colors.onAccentSoft,
              shape: const CircleBorder(side: BorderSide(color: Colors.black)),
            ),
            onPressed: onViewAll,
            icon: const Icon(Icons.arrow_forward_rounded),
          ),
        ),
      ],
    );
  }
}

class ForeignLanguagePage extends StatelessWidget {
  const ForeignLanguagePage({
    super.key,
    required this.language,
    required this.listings,
    required this.onOpen,
  });

  final String language;
  final List<Map<String, dynamic>> listings;
  final ValueChanged<Map<String, dynamic>> onOpen;

  @override
  Widget build(BuildContext context) {
    final matches = foreignLanguageListings(listings, language);
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    return PinnedLogoPage(
      children: [
        PageWindow<Map<String, dynamic>>(
          localItems: matches,
          pageSize: homePageSize,
          idOf: (item) => (item['id'] ?? item['title'] ?? '').toString(),
          header: Column(
            children: [
              Text(
                language,
                style: text.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                'Language classes',
                style: text.bodySmall?.copyWith(color: colors.muted),
              ),
              const SizedBox(height: 12),
            ],
          ),
          empty: Text(
            'No language classes yet',
            style: text.bodyMedium,
            textAlign: TextAlign.center,
          ),
          itemBuilder: (item) => ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text((item['title'] ?? 'Class').toString()),
            subtitle: Text(
              (item['subcategory'] ?? item['city'] ?? '').toString(),
            ),
            onTap: () => onOpen(item),
          ),
        ),
      ],
    );
  }
}
