import 'package:flutter/material.dart';

import 'app_footer.dart';
import 'app_theme.dart';
import 'app_surfaces.dart';
import 'app_icons.dart';

/// Logo and back arrow that stay pinned while the page scrolls.
class PinnedLogoPage extends StatelessWidget {
  const PinnedLogoPage({
    super.key,
    required this.children,
    this.showFooter = true,
    this.footerIndex = 0,
  });

  final List<Widget> children;
  final bool showFooter;
  final int footerIndex;

  List<Widget> get _decoratedChildren {
    if (children.isEmpty) return children;
    final heading = children.first;
    if (heading is! Text || heading.data == null) return children;
    final icon = AppIcons.forPageTitle(heading.data!);
    if (icon == null) return children;
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          children: [
            AppIconBadge(icon: icon, tone: AppIcons.toneFor(icon), size: 36),
            const SizedBox(width: 10),
            Expanded(child: heading),
          ],
        ),
      ),
      ...children.skip(1),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    return Scaffold(
      backgroundColor: colors.canvas,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            elevation: 0,
            scrolledUnderElevation: 0.5,
            backgroundColor: AppDesign.headerBlue,
            foregroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            flexibleSpace: const AppHeaderBackground(),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
            ),
            actionsIconTheme: const IconThemeData(color: Colors.white),
            automaticallyImplyLeading: false,
            toolbarHeight: 64,
            titleSpacing: 0,
            title: Row(
              children: [
                IconButton(
                  tooltip: 'Back',
                  onPressed: () => Navigator.maybePop(context),
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                ),
                Expanded(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: AppDesign.embossed(
                        color: Colors.white,
                        radius: 16,
                      ),
                      child: Image.asset(
                        'logo_jna.png',
                        height: 40,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 48),
              ],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            sliver: SliverList(
              delegate: SliverChildListDelegate(_decoratedChildren),
            ),
          ),
        ],
      ),
      bottomNavigationBar: showFooter ? AppFooter(selected: footerIndex) : null,
    );
  }
}

class ShowMoreButton extends StatelessWidget {
  const ShowMoreButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: onPressed,
          icon: const Icon(Icons.expand_more),
          label: const Text('Show more'),
        ),
      ),
    );
  }
}
