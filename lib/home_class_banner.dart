import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'card_thumb.dart';
import 'listing_visibility.dart';
import 'app_surfaces.dart';

class HomeClassBanner extends StatefulWidget {
  const HomeClassBanner({
    super.key,
    required this.listings,
    required this.header,
    required this.search,
  });
  final List<Map<String, dynamic>> listings;
  final Widget Function(bool active) header;
  final Widget Function(bool active) search;

  @override
  State<HomeClassBanner> createState() => _HomeClassBannerState();
}

class _HomeClassBannerState extends State<HomeClassBanner> {
  Map<String, dynamic>? selected;
  Timer? timer;
  bool finished = false;

  void select() {
    if (selected != null || finished) return;
    final candidates = widget.listings
        .where(
          (item) =>
              const [
                'online',
                'physical',
              ].contains(normalizedListingFormat(item)) &&
              isPubliclyListed(item) &&
              (listingThumb(item).isNotEmpty ||
                  (item['image_base64'] ?? '').toString().isNotEmpty),
        )
        .toList();
    if (candidates.isEmpty) return;
    selected = candidates[Random().nextInt(candidates.length)];
    timer = Timer(const Duration(seconds: 10), () {
      if (mounted) {
        setState(() {
          selected = null;
          finished = true;
        });
      }
    });
  }

  @override
  void initState() {
    super.initState();
    select();
  }

  @override
  void didUpdateWidget(covariant HomeClassBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    select();
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = selected != null;
    return Stack(
      children: [
        if (active)
          Positioned.fill(
            child: IgnorePointer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(26),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CardThumb(
                      data: selected!,
                      width: double.infinity,
                      height: double.infinity,
                      radius: 0,
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            const Color(0xFF102F5A).withValues(alpha: .88),
                            AppDesign.headerBlue.withValues(alpha: .55),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Column(
          children: [
            widget.header(active),
            if (active)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: Text(
                  (selected!['title'] ?? 'Featured class').toString(),
                  key: const Key('home-banner-title'),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            const SizedBox(height: 2),
            widget.search(active),
          ],
        ),
      ],
    );
  }
}
