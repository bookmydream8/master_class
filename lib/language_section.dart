import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'category_style.dart';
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

/// Compact language rail. Light cards with a thin border, not gradient tiles.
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
            Text('Learn to speak languages', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 4),
        Center(
          child: Text(
            'The class people ask for most',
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
            mainAxisExtent: 78,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
          ),
          itemBuilder: (context, index) => _LanguageFilterCard(
            card: visible[index],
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
    required this.listings,
    required this.onOpen,
  });

  final _LanguageCard card;
  final List<Map<String, dynamic>> listings;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    final style = categoryStyleForId(card.styleId);
    final count = listings
        .where((item) => listingMatchesLanguage(item, card.english))
        .length;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: style.ink.withValues(alpha: 0.38)),
      ),
      child: InkWell(
        onTap: () => onOpen(card.english),
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          decoration: BoxDecoration(
            color: style.tint,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Row(
              children: [
                HomeIllustration(languageIllustration(card.english), size: 32),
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
                        style: text.titleSmall?.copyWith(color: style.ink),
                      ),
                      Text(
                        card.english == card.native
                            ? '$count ${count == 1 ? 'class' : 'classes'}'
                            : card.english,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(color: colors.muted),
                      ),
                      Text(
                        'Beginner',
                        style: text.labelSmall?.copyWith(color: style.ink),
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
