import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'home_illustrations.dart';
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

/// Two-column language picker for Home.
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
  bool expanded = false;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final visible = expanded ? _languageCards : _languageCards.take(6).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const HomeIllustration('languages', size: 36),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Learn to speak languages',
                textAlign: TextAlign.center,
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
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
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: visible.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisExtent: 88,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
          ),
          itemBuilder: (context, index) => _LanguageFilterCard(
            card: visible[index],
            accentIndex: index,
            listings: widget.listings,
            onOpen: widget.onOpen,
          ),
        ),
        if (_languageCards.length > 6)
          Align(
            alignment: Alignment.center,
            child: TextButton.icon(
              onPressed: () => setState(() => expanded = !expanded),
              icon: Icon(expanded ? Icons.expand_less : Icons.expand_more),
              label: Text(expanded ? 'Fewer filters' : 'More filters'),
            ),
          ),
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
            color: colors.card,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accent.$1,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: HomeIllustration(
                    languageIllustration(card.english),
                    size: 30,
                  ),
                ),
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
