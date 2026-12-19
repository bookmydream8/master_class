import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';
import 'app_icons.dart';

/// Shared visual tokens inspired by the warm, embossed reference screens.
abstract final class AppDesign {
  static const teal = Color(0xFF0B7168);
  static const tealDark = Color(0xFF084E49);
  static const gold = Color(0xFFFFD568);
  static const mint = Color(0xFFDDF3E7);
  static const peach = Color(0xFFFFE1D1);
  static const lemon = Color(0xFFFFEFBD);
  static const cream = Color(0xFFFFF8EF);
  static const headerBlue = Color(0xFF174A83);
  static const headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF286AB0), Color(0xFF65A9DC), Color(0xFFB7DDF6)],
    stops: [0, .52, 1],
  );

  static LinearGradient cardGradient(int index) => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: index.isEven
        ? const [Color(0xFFAACCE8), Color(0xFF7DA8D1)]
        : const [Color(0xFFEBE8E1), Color(0xFFC7DCEF)],
  );

  static BoxDecoration coloredCircle(Color color, {bool selected = false}) =>
      embossed(color: color, circle: true).copyWith(
        border: Border.all(color: Colors.black, width: selected ? 2.5 : 1.5),
      );

  static BoxDecoration embossed({
    Color color = cream,
    double radius = 24,
    bool circle = false,
  }) => BoxDecoration(
    shape: circle ? BoxShape.circle : BoxShape.rectangle,
    borderRadius: circle ? null : BorderRadius.circular(radius),
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color.lerp(color, Colors.white, .38)!,
        color,
        Color.lerp(color, tealDark, .06)!,
      ],
    ),
    border: Border.all(color: Color.lerp(color, tealDark, .18)!),
    boxShadow: [
      BoxShadow(
        color: tealDark.withValues(alpha: .12),
        offset: const Offset(0, 4),
        blurRadius: 10,
      ),
      const BoxShadow(
        color: Color(0x99FFFFFF),
        offset: Offset(-1, -1),
        blurRadius: 2,
      ),
    ],
  );

  static ThemeData headerTheme(BuildContext context) {
    final base = Theme.of(context);
    final palette = base.extension<AppPalette>() ?? AppPalette.light;
    return base.copyWith(
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: tealDark,
          backgroundColor: const Color(0xFFFDF3DF),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: tealDark,
          backgroundColor: const Color(0xFFFDF3DF),
          shape: const StadiumBorder(),
          textStyle: base.textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: tealDark,
          backgroundColor: const Color(0xFFFDF3DF),
          side: const BorderSide(color: gold),
          shape: const StadiumBorder(),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: gold,
          foregroundColor: tealDark,
          shape: const StadiumBorder(),
        ),
      ),
      popupMenuTheme: base.popupMenuTheme.copyWith(
        textStyle: base.textTheme.bodyMedium?.copyWith(color: palette.ink),
      ),
    );
  }
}

/// Keeps every existing AppBar action and navigation callback, with shared chrome.
class AppPageBar extends StatelessWidget implements PreferredSizeWidget {
  const AppPageBar({
    super.key,
    this.title,
    this.actions,
    this.leading,
    this.bottom,
    this.automaticallyImplyLeading = true,
    this.centerTitle,
    this.toolbarHeight = 60,
    this.titleSpacing,
    this.backgroundColor,
    this.foregroundColor,
    this.elevation,
    this.scrolledUnderElevation,
    this.surfaceTintColor,
    this.flexibleSpace,
    this.systemOverlayStyle,
  });
  final Widget? title, leading, flexibleSpace;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;
  final bool automaticallyImplyLeading;
  final bool? centerTitle;
  final double toolbarHeight;
  final double? titleSpacing, elevation, scrolledUnderElevation;
  final Color? backgroundColor, foregroundColor, surfaceTintColor;
  final SystemUiOverlayStyle? systemOverlayStyle;
  @override
  Size get preferredSize =>
      Size.fromHeight(toolbarHeight + (bottom?.preferredSize.height ?? 0));

  Widget? get _decoratedTitle {
    final original = title;
    if (original is! Text || original.data == null) return original;
    final icon = AppIcons.forPageTitle(original.data!);
    if (icon == null) return original;
    return Row(
      children: [
        AppIconBadge(
          icon: icon,
          tone: AppIcons.toneFor(icon),
          size: 30,
          iconSize: 18,
        ),
        const SizedBox(width: 9),
        Flexible(child: original),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: AppDesign.headerTheme(context),
    child: AppBar(
      title: _decoratedTitle,
      actions: actions == null
          ? null
          : [
              for (final action in actions!)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 3,
                    vertical: 6,
                  ),
                  child: action,
                ),
            ],
      leading: leading,
      bottom: bottom == null
          ? null
          : PreferredSize(
              preferredSize: bottom!.preferredSize,
              child: ColoredBox(color: AppDesign.cream, child: bottom!),
            ),
      automaticallyImplyLeading: automaticallyImplyLeading,
      centerTitle: centerTitle,
      toolbarHeight: toolbarHeight,
      titleSpacing: titleSpacing,
      backgroundColor: backgroundColor ?? AppDesign.headerBlue,
      foregroundColor: foregroundColor ?? Colors.white,
      iconTheme: const IconThemeData(color: AppDesign.tealDark),
      actionsIconTheme: const IconThemeData(color: AppDesign.tealDark),
      elevation: elevation ?? 2,
      scrolledUnderElevation: scrolledUnderElevation ?? 3,
      shadowColor: const Color(0x22084E49),
      surfaceTintColor: surfaceTintColor ?? Colors.transparent,
      flexibleSpace: flexibleSpace ?? const AppHeaderBackground(),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
      ),
      systemOverlayStyle:
          systemOverlayStyle ??
          const SystemUiOverlayStyle(
            statusBarColor: Color(0xFF286AB0),
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
          ),
    ),
  );
}

class AppHeaderBackground extends StatelessWidget {
  const AppHeaderBackground({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox.expand(
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: AppDesign.headerGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
        border: Border(
          bottom: BorderSide(color: Color(0x99D7EAF8), width: 1.2),
        ),
      ),
    ),
  );
}

/// Finite-height decorative section: its child determines layout and hit testing.
class AppSectionSurface extends StatelessWidget {
  const AppSectionSurface({
    super.key,
    required this.child,
    this.tint = AppDesign.mint,
    this.padding = const EdgeInsets.all(16),
    this.pattern = true,
    this.emphasized = false,
    this.shade,
    this.gradientColors,
    this.rich = false,
  });
  final Widget child;
  final Color tint;
  final EdgeInsetsGeometry padding;
  final bool pattern;
  final bool emphasized;
  final Color? shade;
  final List<Color>? gradientColors;
  final bool rich;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(28),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors:
            gradientColors ??
            (emphasized
                ? [
                    Color.lerp(
                      tint,
                      shade ?? AppDesign.headerBlue,
                      rich ? .40 : .26,
                    )!,
                    Color.lerp(
                      tint,
                      shade ?? AppDesign.headerBlue,
                      rich ? .24 : .10,
                    )!,
                  ]
                : [
                    rich
                        ? Color.lerp(tint, shade ?? AppDesign.headerBlue, .09)!
                        : tint,
                    Color.lerp(tint, AppDesign.cream, rich ? .36 : .82)!,
                  ]),
      ),
      border: Border.all(
        color: Color.lerp(tint, shade ?? AppDesign.teal, .24)!,
        width: 1.2,
      ),
    ),
    child: Stack(
      children: [
        if (pattern)
          const Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(painter: _SectionDots()),
              ),
            ),
          ),
        Padding(padding: padding, child: child),
      ],
    ),
  );
}

class _SectionDots extends CustomPainter {
  const _SectionDots();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (double y = 18; y < 96 && y < size.height; y += 22) {
      paint.color = AppDesign.teal.withValues(alpha: .19 * (1 - y / 110));
      for (double x = 18; x < size.width - 12; x += 24) {
        canvas.drawCircle(Offset(x, y), 1.1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SectionDots oldDelegate) => false;
}

class AppBottomSurface extends StatelessWidget {
  const AppBottomSurface({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Color(0xFFFFFDFA),
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      border: Border(top: BorderSide(color: Color(0xFFE7D5BD))),
      boxShadow: [
        BoxShadow(
          color: Color(0x14084E49),
          blurRadius: 16,
          offset: Offset(0, -4),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: child,
    ),
  );
}
