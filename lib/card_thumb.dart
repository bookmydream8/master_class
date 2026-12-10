import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'category_photos.dart';
import 'image_store.dart';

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

/// A real remote picture, not a bundled asset reference.
String listingImageUrl(Map<String, dynamic> data) {
  for (final key in listingImageKeys) {
    final value = data[key];
    if (value is! String) continue;
    final trimmed = value.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
  }
  return '';
}

/// Uploaded photo id or asset ref first, then a real remote URL.
String listingPhoto(Map<String, dynamic> data) {
  final ref = (data['image_ref'] ?? '').toString().trim();
  if (ref.isNotEmpty) return ref;
  return listingImageUrl(data);
}

/// Card-sized photo: thumbnail, then the full uploaded photo, then a URL.
String listingThumb(Map<String, dynamic> data) {
  final thumb = (data['thumb_ref'] ?? '').toString().trim();
  if (thumb.isNotEmpty) return thumb;
  return listingPhoto(data);
}

/// Rounded cover photo. Uploaded photo, then a remote URL, then a bundled photo.
class CardThumb extends StatelessWidget {
  const CardThumb({
    super.key,
    this.data = const {},
    this.url = '',
    this.imageRef = '',
    this.categoryId = '',
    this.subcategory = '',
    this.width = 76,
    this.height = 57,
    this.radius = 12,
  });

  final Map<String, dynamic> data;
  final String url;
  final String imageRef;
  final String categoryId;
  final String subcategory;
  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final full = imageRef.isNotEmpty
        ? imageRef
        : (data['image_ref'] ?? '').toString().trim();
    final thumb = (data['thumb_ref'] ?? '').toString().trim();
    // An explicit imageRef is the detail photo. Cards prefer the thumbnail.
    final ref = imageRef.isNotEmpty
        ? imageRef
        : (thumb.isNotEmpty ? thumb : full);
    final remote = url.isNotEmpty ? url : listingImageUrl(data);
    final category = categoryId.isNotEmpty
        ? categoryId
        : (data['category'] ?? '').toString();
    final sub = subcategory.isNotEmpty
        ? subcategory
        : (data['subcategory'] ?? '').toString();
    final legacy = (data['image_base64'] ?? '').toString();
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(
          width: width,
          height: height,
          child: _body(
            ref: ref,
            remote: remote,
            legacy: legacy,
            category: category,
            sub: sub,
          ),
        ),
      ),
    );
  }

  Widget _body({
    required String ref,
    required String remote,
    required String legacy,
    required String category,
    required String sub,
  }) {
    if (isAssetImageRef(ref) || isAssetImageRef(remote)) {
      final path = isAssetImageRef(ref)
          ? assetPathFromRef(ref)
          : assetPathFromRef(remote);
      return _asset(path, category, sub);
    }
    if (remote.startsWith('assets/')) {
      return _asset(remote, category, sub);
    }
    if (ref.isNotEmpty) {
      return _UploadedPhoto(
        imageId: ref,
        fallback: _asset(categoryPhotoAsset(category, sub), category, sub),
      );
    }
    if (legacy.isNotEmpty) {
      try {
        return Image.memory(
          base64Decode(legacy),
          fit: BoxFit.cover,
          width: width,
          height: height,
          errorBuilder: (_, _, _) =>
              _asset(categoryPhotoAsset(category, sub), category, sub),
        );
      } catch (_) {}
    }
    if (remote.isNotEmpty) {
      return Image.network(
        remote,
        fit: BoxFit.cover,
        width: width,
        height: height,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return const _Shimmer();
        },
        errorBuilder: (_, _, _) =>
            _asset(categoryPhotoAsset(category, sub), category, sub),
      );
    }
    return _asset(categoryPhotoAsset(category, sub), category, sub);
  }

  Widget _asset(String path, String category, String sub) {
    return Image.asset(
      path,
      fit: BoxFit.cover,
      width: width,
      height: height,
      errorBuilder: (_, _, _) => Image.asset(
        categoryPhotoAsset(category, sub),
        fit: BoxFit.cover,
        width: width,
        height: height,
        errorBuilder: (_, _, _) => const ColoredBox(color: Color(0xFFE7E3F4)),
      ),
    );
  }
}

class _UploadedPhoto extends StatefulWidget {
  const _UploadedPhoto({required this.imageId, required this.fallback});

  final String imageId;
  final Widget fallback;

  @override
  State<_UploadedPhoto> createState() => _UploadedPhotoState();
}

class _UploadedPhotoState extends State<_UploadedPhoto> {
  Uint8List? bytes;
  var failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _UploadedPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageId != widget.imageId) _load();
  }

  Future<void> _load() async {
    final loaded = await imageStore.load(widget.imageId);
    if (!mounted) return;
    setState(() {
      bytes = loaded;
      failed = loaded == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (bytes != null) {
      return Image.memory(bytes!, fit: BoxFit.cover, gaplessPlayback: true);
    }
    if (failed) return widget.fallback;
    return const _Shimmer();
  }
}

class _Shimmer extends StatefulWidget {
  const _Shimmer();

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.35, end: 0.85).animate(controller),
      child: const ColoredBox(color: Color(0xFFE4E0F2)),
    );
  }
}

/// Wide cover used on a class, event, or competition detail page.
class ListingBanner extends StatelessWidget {
  const ListingBanner({super.key, required this.data, this.height = 220});

  final Map<String, dynamic> data;
  final double height;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 360.0;
        final full = (data['image_ref'] ?? '').toString().trim();
        return CardThumb(
          data: data,
          imageRef: full,
          width: width,
          height: height,
          radius: 20,
        );
      },
    );
  }
}
