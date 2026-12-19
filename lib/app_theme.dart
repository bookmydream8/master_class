import 'app_icons.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Warm cream surfaces, teal chrome and saffron actions across the app.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.canvas,
    required this.card,
    required this.ink,
    required this.muted,
    required this.line,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.onAccentSoft,
    required this.onlineWell,
    required this.physicalWell,
    required this.competitionWell,
    required this.eventWell,
    required this.wellInk,
    required this.imageFallback,
    required this.shadow,
  });

  final Color canvas;
  final Color card;
  final Color ink;
  final Color muted;
  final Color line;
  final Color accent;
  final Color onAccent;
  final Color accentSoft;
  final Color onAccentSoft;
  final Color onlineWell;
  final Color physicalWell;
  final Color competitionWell;
  final Color eventWell;
  final Color wellInk;
  final Color imageFallback;
  final Color shadow;

  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>()!;

  static const light = AppPalette(
    canvas: Color(0xFFFFF8EF),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF203B38),
    muted: Color(0xFF63736E),
    line: Color(0xFFE7D5BD),
    accent: Color(0xFFC45117),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFFFE5C3),
    onAccentSoft: Color(0xFF85370F),
    onlineWell: Color(0xFFE7F3FC),
    physicalWell: Color(0xFFDDF3E7),
    competitionWell: Color(0xFFFFEFBD),
    eventWell: Color(0xFFFFE1D1),
    wellInk: Color(0xFF204A43),
    imageFallback: Color(0xFFF2EADD),
    shadow: Color(0x182D443A),
  );

  @override
  AppPalette copyWith({
    Color? canvas,
    Color? card,
    Color? ink,
    Color? muted,
    Color? line,
    Color? accent,
    Color? onAccent,
    Color? accentSoft,
    Color? onAccentSoft,
    Color? onlineWell,
    Color? physicalWell,
    Color? competitionWell,
    Color? eventWell,
    Color? wellInk,
    Color? imageFallback,
    Color? shadow,
  }) {
    return AppPalette(
      canvas: canvas ?? this.canvas,
      card: card ?? this.card,
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      line: line ?? this.line,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      accentSoft: accentSoft ?? this.accentSoft,
      onAccentSoft: onAccentSoft ?? this.onAccentSoft,
      onlineWell: onlineWell ?? this.onlineWell,
      physicalWell: physicalWell ?? this.physicalWell,
      competitionWell: competitionWell ?? this.competitionWell,
      eventWell: eventWell ?? this.eventWell,
      wellInk: wellInk ?? this.wellInk,
      imageFallback: imageFallback ?? this.imageFallback,
      shadow: shadow ?? this.shadow,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      card: Color.lerp(card, other.card, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      line: Color.lerp(line, other.line, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      onAccentSoft: Color.lerp(onAccentSoft, other.onAccentSoft, t)!,
      onlineWell: Color.lerp(onlineWell, other.onlineWell, t)!,
      physicalWell: Color.lerp(physicalWell, other.physicalWell, t)!,
      competitionWell: Color.lerp(competitionWell, other.competitionWell, t)!,
      eventWell: Color.lerp(eventWell, other.eventWell, t)!,
      wellInk: Color.lerp(wellInk, other.wellInk, t)!,
      imageFallback: Color.lerp(imageFallback, other.imageFallback, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
    );
  }
}

class AppTheme {
  static ThemeData light({TextTheme? typography}) =>
      _build(typography: typography);

  static ThemeData _build({TextTheme? typography}) {
    const palette = AppPalette.light;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: const Color(0xFFC45117),
          brightness: Brightness.light,
          dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
          primary: palette.accent,
          onPrimary: palette.onAccent,
          primaryContainer: palette.accentSoft,
          onPrimaryContainer: palette.onAccentSoft,
          secondary: const Color(0xFF0B7168),
          onSecondary: palette.onAccent,
          secondaryContainer: palette.physicalWell,
          onSecondaryContainer: const Color(0xFF164D40),
          surface: palette.canvas,
          onSurface: palette.ink,
          onSurfaceVariant: palette.muted,
          outline: palette.line,
          outlineVariant: palette.line,
          surfaceTint: Colors.transparent,
          error: const Color(0xFFB42318),
          onError: Colors.white,
          errorContainer: const Color(0xFFFEE4E2),
          onErrorContainer: const Color(0xFF7A271A),
        ).copyWith(
          surfaceContainerLowest: palette.card,
          surfaceContainerLow: palette.canvas,
          surfaceContainer: const Color(0xFFFFF0DD),
          surfaceContainerHigh: const Color(0xFFF6E7D4),
          surfaceContainerHighest: const Color(0xFFEEDDC5),
        );
    final seedText = ThemeData(
      brightness: Brightness.light,
      useMaterial3: true,
    ).textTheme;
    final face = typography ?? GoogleFonts.plusJakartaSansTextTheme(seedText);
    final text = _textTheme(face, face, palette.ink, palette.muted);
    final radius = BorderRadius.circular(20);
    final outline = OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: palette.line),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: palette.canvas,
      canvasColor: palette.canvas,
      dividerColor: palette.line,
      splashFactory: InkRipple.splashFactory,
      visualDensity: VisualDensity.compact,
      extensions: [palette],
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: const Color(0xFF0B7168),
        foregroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: 60,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: text.titleMedium?.copyWith(color: Colors.white),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
      ),
      cardTheme: CardThemeData(
        color: palette.card,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        shadowColor: palette.shadow,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: palette.line),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        titleTextStyle: text.titleLarge?.copyWith(color: palette.ink),
        contentTextStyle: text.bodyMedium?.copyWith(color: palette.ink),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.card,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        dragHandleColor: palette.line,
        dragHandleSize: const Size(36, 4),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: text.bodyMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme: DividerThemeData(
        color: palette.line,
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 6,
        shape: const CircleBorder(side: BorderSide(color: Colors.black)),
        extendedTextStyle: text.labelLarge?.copyWith(color: scheme.onPrimary),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          elevation: 3,
          shadowColor: palette.shadow,
          textStyle: text.labelLarge,
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          backgroundBuilder: _buttonSheen,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 44),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          backgroundColor: const Color(0xFFFFF0D5),
          side: const BorderSide(color: Color(0xFFEBC78D)),
          foregroundColor: palette.ink,
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 44),
          foregroundColor: scheme.primary,
          textStyle: text.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: palette.ink,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        prefixIconColor: const Color(0xFF0B7168),
        suffixIconColor: palette.muted,
        filled: true,
        fillColor: const Color(0xFFFFFCF7),
        hintStyle: text.bodyMedium?.copyWith(color: palette.muted),
        labelStyle: text.bodyMedium?.copyWith(color: palette.muted),
        helperStyle: text.bodySmall?.copyWith(color: palette.muted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 11,
        ),
        border: outline,
        enabledBorder: outline,
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: scheme.error, width: 1.6),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.card,
        selectedColor: palette.accentSoft,
        disabledColor: palette.line,
        checkmarkColor: palette.onAccentSoft,
        labelStyle: text.labelMedium?.copyWith(color: palette.ink),
        secondaryLabelStyle: text.labelMedium?.copyWith(
          color: palette.onAccentSoft,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        shape: StadiumBorder(side: BorderSide(color: palette.line)),
        side: BorderSide(color: palette.line),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        backgroundColor: palette.card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: palette.physicalWell,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return text.labelSmall?.copyWith(
            color: selected ? const Color(0xFF0B7168) : palette.muted,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? const Color(0xFF0B7168) : palette.muted,
            size: 24,
          );
        }),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: scheme.secondary,
        unselectedLabelColor: palette.muted,
        indicatorColor: scheme.secondary,
        dividerColor: palette.line,
        labelStyle: text.labelLarge,
        unselectedLabelStyle: text.labelLarge?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.primary,
        textColor: palette.ink,
        titleTextStyle: text.titleSmall?.copyWith(color: palette.ink),
        subtitleTextStyle: text.bodySmall?.copyWith(color: palette.muted),
        tileColor: Colors.transparent,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
        minVerticalPadding: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide.none,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: palette.card,
        elevation: 5,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: palette.line),
        ),
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStatePropertyAll(palette.physicalWell),
        dataTextStyle: text.bodyMedium,
        headingTextStyle: text.labelLarge,
        dividerThickness: .6,
      ),
      expansionTileTheme: ExpansionTileThemeData(
        backgroundColor: palette.card,
        collapsedBackgroundColor: palette.card,
        iconColor: scheme.secondary,
        collapsedIconColor: scheme.secondary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: palette.line),
        ),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: palette.line),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          visualDensity: VisualDensity.compact,
          textStyle: WidgetStatePropertyAll(text.labelLarge),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? const Color(0xFFFFD77B)
                : palette.card,
          ),
          foregroundColor: WidgetStatePropertyAll(palette.ink),
          side: WidgetStatePropertyAll(BorderSide(color: palette.line)),
        ),
      ),
    );
  }

  static Widget _buttonSheen(
    BuildContext context,
    Set<WidgetState> states,
    Widget? child,
  ) {
    if (states.contains(WidgetState.disabled)) {
      return child ?? const SizedBox.shrink();
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x22FFFFFF), Color(0x00FFFFFF), Color(0x10000000)],
        ),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      child: child,
    );
  }

  static TextTheme _textTheme(
    TextTheme headings,
    TextTheme body,
    Color ink,
    Color muted,
  ) {
    TextStyle? paint(TextStyle? style, Color color) =>
        style?.copyWith(color: color);
    return headings.copyWith(
      displaySmall: paint(headings.displaySmall, ink)?.copyWith(
        fontSize: 25,
        height: 1.14,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
      ),
      headlineMedium: paint(headings.headlineMedium, ink)?.copyWith(
        fontSize: 20,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
      headlineSmall: paint(headings.headlineSmall, ink)?.copyWith(
        fontSize: 18,
        height: 1.22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      titleLarge: paint(
        headings.titleLarge,
        ink,
      )?.copyWith(fontSize: 16, height: 1.28, fontWeight: FontWeight.w700),
      titleMedium: paint(
        headings.titleMedium,
        ink,
      )?.copyWith(fontSize: 14, height: 1.35, fontWeight: FontWeight.w700),
      titleSmall: paint(
        headings.titleSmall,
        ink,
      )?.copyWith(fontSize: 13, height: 1.3, fontWeight: FontWeight.w700),
      bodyLarge: paint(
        body.bodyLarge,
        ink,
      )?.copyWith(fontSize: 14, height: 1.45, fontWeight: FontWeight.w400),
      bodyMedium: paint(
        body.bodyMedium,
        ink,
      )?.copyWith(fontSize: 13, height: 1.42, fontWeight: FontWeight.w400),
      bodySmall: paint(
        body.bodySmall,
        muted,
      )?.copyWith(fontSize: 11, height: 1.4, fontWeight: FontWeight.w400),
      labelLarge: paint(headings.labelLarge, ink)?.copyWith(
        fontSize: 13,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.1,
      ),
      labelMedium: paint(
        headings.labelMedium,
        ink,
      )?.copyWith(fontSize: 12, height: 1.2, fontWeight: FontWeight.w600),
      labelSmall: paint(headings.labelSmall, muted)?.copyWith(
        fontSize: 10,
        height: 1.25,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.35,
      ),
    );
  }
}

class AppSectionHeader extends StatelessWidget {
  const AppSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
    this.onAction,
    this.compact = false,
  });

  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: (compact ? text.titleSmall : text.titleLarge)?.copyWith(
            color: colors.ink,
            fontWeight: FontWeight.w800,
            letterSpacing: .2,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 5),
          Text(
            subtitle!,
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: colors.muted),
          ),
        ],
        if (action != null && onAction != null)
          Center(
            child: TextButton(
              onPressed: onAction,
              child: AppActionLabel(icon: AppIcons.forward, label: action!),
            ),
          ),
      ],
    );
  }
}

/// Consistent editorial heading used at the top of full-screen flows.
class AppPageIntro extends StatelessWidget {
  const AppPageIntro({
    super.key,
    required this.eyebrow,
    required this.title,
    this.description,
  });

  final String eyebrow;
  final String title;
  final String? description;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow.toUpperCase(),
          style: text.labelSmall?.copyWith(
            color: colors.accent,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 5),
        Text(title, style: text.headlineSmall?.copyWith(color: colors.ink)),
        if (description != null) ...[
          const SizedBox(height: 5),
          Text(
            description!,
            style: text.bodySmall?.copyWith(color: colors.muted),
          ),
        ],
      ],
    );
  }
}

/// A compact, pressable row surface for settings and utility destinations.
class AppActionTile extends StatelessWidget {
  const AppActionTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Material(
      color: colors.card,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: const EdgeInsets.all(12),
          decoration: appCardDecoration(context, radius: 16),
          child: Row(
            children: [
              AppIconBadge(icon: icon, tone: AppIcons.toneFor(icon), size: 40),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleSmall),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: text.bodySmall),
                    ],
                  ],
                ),
              ),
              trailing ?? Icon(Icons.chevron_right, color: colors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class AppEmpty extends StatelessWidget {
  const AppEmpty({
    super.key,
    required this.title,
    required this.message,
    this.icon = AppIcons.classes,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIconBadge(
                icon: icon,
                tone: AppIcons.toneFor(icon),
                size: 72,
                iconSize: 34,
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: text.titleLarge?.copyWith(color: colors.ink),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: colors.muted),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 18),
                FilledButton(onPressed: onAction, child: Text(actionLabel!)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class AppLoading extends StatelessWidget {
  const AppLoading({super.key, this.message = 'Loading…'});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 2.6),
            ),
            const SizedBox(height: 14),
            Text(
              message,
              style: text.bodyMedium?.copyWith(color: colors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

BoxDecoration appCardDecoration(BuildContext context, {double radius = 24}) {
  final colors = AppPalette.of(context);
  return BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [colors.card, const Color(0xFFFFF9EF)],
    ),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: colors.line),
    boxShadow: [
      BoxShadow(
        color: colors.shadow,
        blurRadius: 14,
        offset: const Offset(0, 5),
      ),
    ],
  );
}
