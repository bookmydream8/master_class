import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'home_motion.dart';
import 'app_icons.dart';
import 'language_icons.dart';
import 'seed/bangalore_demo.dart';

class _LanguageCard {
  const _LanguageCard(this.english, this.native, this.styleId);
  final String english;
  final String native;
  final String styleId;
}

const _languageCards = <_LanguageCard>[
  _LanguageCard('Kannada', 'ಕನ್ನಡ', 'language'),
  _LanguageCard('Hindi', 'हिन्दी', 'language'),
  _LanguageCard('English', 'English', 'language'),
  _LanguageCard('Tamil', 'தமிழ்', 'language'),
  _LanguageCard('Telugu', 'తెలుగు', 'language'),
  _LanguageCard('Malayalam', 'മലയാളം', 'language'),
  _LanguageCard('Marathi', 'मराठी', 'language'),
  _LanguageCard('Bengali', 'বাংলা', 'language'),
  _LanguageCard('Gujarati', 'ગુજરાતી', 'language'),
  _LanguageCard('Punjabi', 'ਪੰਜਾਬੀ', 'language'),
  _LanguageCard('Odia', 'ଓଡ଼ିଆ', 'language'),
  _LanguageCard('Assamese', 'অসমীয়া', 'language'),
  _LanguageCard('Urdu', 'اردو', 'language'),
  _LanguageCard('Sanskrit', 'संस्कृतम्', 'language'),
  _LanguageCard('Konkani', 'कोंकणी', 'language'),
  _LanguageCard('Kashmiri', 'कॉशुर', 'language'),
  _LanguageCard('Sindhi', 'सिन्धी', 'language'),
  _LanguageCard('Nepali', 'नेपाली', 'language'),
  _LanguageCard('Manipuri', 'মৈতৈলোন্', 'language'),
  _LanguageCard('Bodo', 'बड़ो', 'language'),
  _LanguageCard('Dogri', 'डोगरी', 'language'),
  _LanguageCard('Maithili', 'मैथिली', 'language'),
  _LanguageCard('Santali', 'ᱥᱟᱱᱛᱟᱲᱤ', 'language'),
];

/// Two gently moving rows expose every language without hiding filters.
class LanguageSection extends StatefulWidget {
  const LanguageSection({
    super.key,
    required this.onOpen,
    required this.listings,
  });

  final ValueChanged<String> onOpen;
  final List<Map<String, dynamic>> listings;

  @override
  State<LanguageSection> createState() => _LanguageSectionState();
}

class _LanguageSectionState extends State<LanguageSection> {
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const AppIconBadge(
              icon: Icons.translate_rounded,
              tone: AppIconTone.blue,
              size: 36,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Learn to speak languages',
                textAlign: TextAlign.center,
                style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Center(
          child: Text(
            'Pick a language to explore classes',
            style: text.bodySmall?.copyWith(color: colors.muted),
          ),
        ),
        const SizedBox(height: 12),
        for (var row = 0; row < 2; row++) ...[
          AutoLanguageRow(
            key: ValueKey('language-row-$row'),
            reverseStart: row == 1,
            children: [
              for (var index = row; index < _languageCards.length; index += 2)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: SizedBox(
                    width: 206,
                    height: 94,
                    child: _LanguageFilterCard(
                      card: _languageCards[index],
                      accentIndex: index,
                      listings: widget.listings,
                      onOpen: widget.onOpen,
                    ),
                  ),
                ),
            ],
          ),
          if (row == 0) const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _LanguageFilterCard extends StatelessWidget {
  const _LanguageFilterCard({
    required this.card,
    required this.accentIndex,
    required this.listings,
    required this.onOpen,
  });

  final _LanguageCard card;
  final int accentIndex;
  final List<Map<String, dynamic>> listings;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    const accents = [
      (Color(0xFFE9F1FF), Color(0xFF315D9A)),
      (Color(0xFFFFF0D8), Color(0xFF8A5A18)),
      (Color(0xFFE5F5EE), Color(0xFF236A4D)),
    ];
    final accent = accents[accentIndex % accents.length];
    final count = listings
        .where((item) => listingMatchesLanguage(item, card.english))
        .length;
    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.line),
      ),
      child: InkWell(
        onTap: () => onOpen(card.english),
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: accentIndex.isEven
                  ? [const Color(0xFFBCD5ED), const Color(0xFF97BBDD)]
                  : [const Color(0xFFF7F0E2), const Color(0xFFD8EAF7)],
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                LanguageBadge(card.english),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        card.native,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleSmall?.copyWith(color: colors.ink),
                      ),
                      Text(
                        card.english == card.native
                            ? '$count ${count == 1 ? 'class' : 'classes'}'
                            : card.english,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(color: colors.muted),
                      ),
                      if (card.english != card.native)
                        Text(
                          '$count ${count == 1 ? 'class' : 'classes'}',
                          style: text.labelSmall?.copyWith(color: accent.$2),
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
