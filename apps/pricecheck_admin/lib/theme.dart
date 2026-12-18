import 'package:flutter/material.dart';

/// PriceCheck look: soft neutral background, white rounded cards, deep emerald
/// brand, near-black "ink" panels with a lime accent, Rubik type.
/// (The same file is in both apps; keep them in step.)
class Brand {
  static const emerald = Color(0xFF0E7C66);
  static const emeraldDeep = Color(0xFF064E43);
  static const ink = Color(0xFF0F1C1A);
  static const lime = Color(0xFFCDF464);
  static const bg = Color(0xFFF3F5F2);
  static const bgDark = Color(0xFF0B1211);
  static const line = Color(0xFFE3E8E4);
  static const muted = Color(0xFF6B7A76);

  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0E7C66), Color(0xFF064E43)],
  );

  static const inkGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF17302C), Color(0xFF0B1513)],
  );

  static const radius = 20.0;
}

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final base = ColorScheme.fromSeed(seedColor: Brand.emerald, brightness: b);
  final cs = base.copyWith(
    primary: dark ? const Color(0xFF4FD1B0) : Brand.emerald,
    onPrimary: dark ? Brand.ink : Colors.white,
    primaryContainer: dark ? const Color(0xFF123A33) : const Color(0xFFDDF3EC),
    onPrimaryContainer: dark ? const Color(0xFFBDF0E1) : Brand.emeraldDeep,
    secondary: Brand.lime,
    onSecondary: Brand.ink,
    surface: dark ? Brand.bgDark : Brand.bg,
    surfaceContainerLowest: dark ? const Color(0xFF111A19) : Colors.white,
    surfaceContainerLow: dark ? const Color(0xFF15201E) : Colors.white,
    surfaceContainer: dark ? const Color(0xFF1A2624) : const Color(0xFFEDF1EE),
    surfaceContainerHigh: dark ? const Color(0xFF202D2B) : const Color(0xFFE7ECE9),
    outlineVariant: dark ? const Color(0xFF263533) : Brand.line,
    onSurfaceVariant: dark ? const Color(0xFF9AACA8) : Brand.muted,
  );
  final card = cs.surfaceContainerLow;
  final radius = BorderRadius.circular(Brand.radius);
  final pill = const StadiumBorder();

  final t = ThemeData(useMaterial3: true, colorScheme: cs, fontFamily: 'Rubik', brightness: b);
  final text = t.textTheme.copyWith(
    displaySmall: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: -1),
    headlineMedium: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: -.8),
    headlineSmall: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: -.5),
    titleLarge: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: -.3),
    titleMedium: const TextStyle(fontWeight: FontWeight.w500, letterSpacing: -.1),
  ).apply(bodyColor: cs.onSurface, displayColor: cs.onSurface);

  return t.copyWith(
    textTheme: text,
    scaffoldBackgroundColor: cs.surface,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: cs.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      elevation: 0,
      titleTextStyle: TextStyle(fontFamily: 'Rubik', fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -.4, color: cs.onSurface),
    ),
    cardTheme: CardThemeData(
      color: card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: cs.outlineVariant)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: pill,
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        textStyle: const TextStyle(fontFamily: 'Rubik', fontSize: 16, fontWeight: FontWeight.w500),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: pill,
        minimumSize: const Size(64, 48),
        side: BorderSide(color: cs.outlineVariant, width: 1.4),
        backgroundColor: card,
        textStyle: const TextStyle(fontFamily: 'Rubik', fontSize: 16, fontWeight: FontWeight.w500),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(shape: pill)),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: Brand.ink,
      foregroundColor: Brand.lime,
      elevation: 2,
      highlightElevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      extendedTextStyle: const TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w500, fontSize: 15),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: cs.outlineVariant)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: cs.outlineVariant)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: cs.primary, width: 2)),
    ),
    chipTheme: ChipThemeData(
      shape: pill,
      side: BorderSide(color: cs.outlineVariant),
      backgroundColor: card,
      selectedColor: dark ? cs.primary : Brand.ink,
      secondarySelectedColor: Brand.ink,
      checkmarkColor: dark ? Brand.ink : Brand.lime,
      labelStyle: TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w500, color: cs.onSurface),
      secondaryLabelStyle: TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w500, color: dark ? Brand.ink : Colors.white),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 72,
      indicatorColor: dark ? cs.primaryContainer : Brand.ink,
      indicatorShape: const StadiumBorder(),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? (dark ? cs.onPrimaryContainer : Brand.lime) : cs.onSurfaceVariant),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: 'Rubik',
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? cs.onSurface : cs.onSurfaceVariant,
        ),
      ),
    ),
    listTileTheme: ListTileThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
    dialogTheme: DialogThemeData(
      backgroundColor: cs.surfaceContainerLowest,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: cs.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Brand.ink,
      contentTextStyle: const TextStyle(fontFamily: 'Rubik', color: Colors.white, fontSize: 15),
      actionTextColor: Brand.lime,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      behavior: SnackBarBehavior.floating,
    ),
    dividerTheme: DividerThemeData(color: cs.outlineVariant, thickness: 1),
    expansionTileTheme: ExpansionTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: radius),
      collapsedShape: RoundedRectangleBorder(borderRadius: radius),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : null),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
    }),
  );
}

/// A soft white rounded panel (lighter than a Card, no ripple).
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.color, this.gradient, this.border = true});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Gradient? gradient;
  final bool border;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? cs.surfaceContainerLow) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(Brand.radius),
        border: border && gradient == null ? Border.all(color: cs.outlineVariant) : null,
      ),
      child: child,
    );
  }
}

/// Coloured rounded square with the first letter(s) of a product name.
class Monogram extends StatelessWidget {
  const Monogram(this.name, {super.key, this.size = 48, this.dim = false});
  final String name;
  final double size;
  final bool dim;

  static const _tints = [
    (Color(0xFFDDF3EC), Color(0xFF0E7C66)),
    (Color(0xFFEFF8D2), Color(0xFF4D6B05)),
    (Color(0xFFFFEBD9), Color(0xFFB4530A)),
    (Color(0xFFE5ECFF), Color(0xFF3346B5)),
    (Color(0xFFFBE4EF), Color(0xFFB0306E)),
    (Color(0xFFEDE7FB), Color(0xFF6A3FC2)),
  ];

  @override
  Widget build(BuildContext context) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final letters = words.isEmpty ? '?' : (words.length == 1 ? words.first.substring(0, 1) : '${words[0][0]}${words[1][0]}').toUpperCase();
    final (bg, fg) = _tints[name.codeUnits.fold(0, (a, c) => a + c) % _tints.length];
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: dim ? Theme.of(context).colorScheme.surfaceContainerHigh : (dark ? fg.withValues(alpha: .22) : bg),
        borderRadius: BorderRadius.circular(size * .32),
      ),
      child: Text(letters,
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: size * .36, color: dim ? Theme.of(context).colorScheme.onSurfaceVariant : (dark ? bg : fg))),
    );
  }
}

/// Small rounded status label.
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.bg, this.fg, this.icon});
  final String text;
  final Color? bg, fg;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = fg ?? cs.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: bg ?? cs.surfaceContainer, borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 14, color: color), const SizedBox(width: 4)],
        Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: color)),
      ]),
    );
  }
}
