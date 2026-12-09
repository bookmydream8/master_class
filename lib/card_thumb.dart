import 'package:flutter/material.dart';

import 'category_style.dart';
import 'home_illustrations.dart';

const listingImageKeys = [
  'image_url',
  'imageUrl',
  'cover',
  'coverUrl',
  'cover_url',
  'poster',
  'posterUrl',
  'poster_url',
  'photo',
  'photoUrl',
  'photo_url',
  'logo',
  'logoUrl',
  'logo_url',
  'pictureUrl',
  'picture_url',
];

/// First stored picture on a listing, academy, or request.
String listingImageUrl(Map<String, dynamic> data) {
  for (final key in listingImageKeys) {
    final value = data[key];
    if (value is String && value.trim().isNotEmpty) return value.trim();
  }
  return '';
}

const _illustrationNames = {
  'music',
  'yoga',
  'arts',
  'sports',
  'curriculum',
  'event',
  'competition',
  'foreign_languages',
  'ai_tools',
  'trading',
  'meditation',
  'workshop',
  'bhagavat_geeta',
  'online',
  'physical',
  'masters',
};

/// Rounded photo, or a pastel category illustration when the photo is missing.
class CardThumb extends StatelessWidget {
  const CardThumb({
    super.key,
    required this.url,
    required this.categoryId,
    this.width = 64,
    this.height = 64,
    this.radius = 12,
  });

  final String url;
  final String categoryId;
  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: url.isEmpty
            ? _fallback()
            : Image.network(
                url,
                fit: BoxFit.cover,
                width: width,
                height: height,
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return _fallback(busy: true);
                },
                errorBuilder: (_, _, _) => _fallback(),
              ),
      ),
    );
  }

  Widget _fallback({bool busy = false}) {
    final style = categoryStyleForId(categoryId);
    final art = _illustrationNames.contains(categoryId) ? categoryId : null;
    return ColoredBox(
      color: style.tint,
      child: Center(
        child: busy
            ? SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: style.ink,
                ),
              )
            : art == null
            ? Icon(style.icon, color: style.ink, size: height * 0.42)
            : HomeIllustration(art, size: height * 0.62),
      ),
    );
  }
}
