/// Bundled realistic photos used for sample data and as the last-resort fallback.
const categoryPhotoAssets = <String, String>{
  'vocals': 'assets/images/vocals.jpg',
  'guitar': 'assets/images/guitar.jpg',
  'tabla': 'assets/images/tabla.jpg',
  'dance': 'assets/images/dance.jpg',
  'yoga': 'assets/images/yoga.jpg',
  'meditation': 'assets/images/meditation.jpg',
  'ai': 'assets/images/ai.jpg',
  'languages': 'assets/images/languages.jpg',
  'maths': 'assets/images/maths.jpg',
  'watercolour': 'assets/images/watercolour.jpg',
  'sports': 'assets/images/sports.jpg',
  'academy': 'assets/images/academy.jpg',
  'classroom': 'assets/images/classroom.jpg',
};

/// Picks a bundled photo from the category and, when it helps, the subcategory.
String categoryPhotoAsset(String categoryId, [String subcategory = '']) {
  final sub = subcategory.toLowerCase();
  if (sub.contains('tabla')) return categoryPhotoAssets['tabla']!;
  if (sub.contains('guitar')) return categoryPhotoAssets['guitar']!;
  if (sub.contains('vocal') ||
      sub.contains('hindustani') ||
      sub.contains('carnatic') ||
      sub.contains('sing')) {
    return categoryPhotoAssets['vocals']!;
  }
  if (sub.contains('dance') || sub.contains('bharat')) {
    return categoryPhotoAssets['dance']!;
  }
  if (sub.contains('water') || sub.contains('paint') || sub.contains('draw')) {
    return categoryPhotoAssets['watercolour']!;
  }
  if (sub.contains('math') || sub.contains('cbse') || sub.contains('curric')) {
    return categoryPhotoAssets['maths']!;
  }
  return switch (categoryId) {
    'yoga' => categoryPhotoAssets['yoga']!,
    'meditation' => categoryPhotoAssets['meditation']!,
    'ai_tools' => categoryPhotoAssets['ai']!,
    'language' || 'foreign_languages' => categoryPhotoAssets['languages']!,
    'curriculum' => categoryPhotoAssets['maths']!,
    'arts' => categoryPhotoAssets['watercolour']!,
    'sports' => categoryPhotoAssets['sports']!,
    'workshop' => categoryPhotoAssets['classroom']!,
    'music' => categoryPhotoAssets['vocals']!,
    'bhagavat_geeta' => categoryPhotoAssets['meditation']!,
    'trading' => categoryPhotoAssets['ai']!,
    'event' => categoryPhotoAssets['dance']!,
    'competition' => categoryPhotoAssets['sports']!,
    _ => categoryPhotoAssets['academy']!,
  };
}

/// Sample and seed items point at a bundled photo with this prefix.
const assetImagePrefix = 'asset:';

String assetImageRef(String assetPath) => '$assetImagePrefix$assetPath';

bool isAssetImageRef(String value) => value.startsWith(assetImagePrefix);

String assetPathFromRef(String value) => value.substring(assetImagePrefix.length);
