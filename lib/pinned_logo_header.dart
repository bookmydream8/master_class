import 'package:flutter/material.dart';

import 'app_footer.dart';
import 'app_theme.dart';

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
            backgroundColor: colors.card,
            foregroundColor: colors.ink,
            surfaceTintColor: colors.card,
            automaticallyImplyLeading: false,
            toolbarHeight: 64,
            titleSpacing: 0,
            title: Row(
              children: [
                IconButton(
                  tooltip: 'Back',
                  onPressed: () => Navigator.maybePop(context),
                  icon: const Icon(Icons.arrow_back),
                ),
                Expanded(
                  child: Center(
                    child: Image.asset(
                      'logo_jna.png',
                      height: 40,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                const SizedBox(width: 48),
              ],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            sliver: SliverList(delegate: SliverChildListDelegate(children)),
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
