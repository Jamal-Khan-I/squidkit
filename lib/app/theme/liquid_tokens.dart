import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// Runtime accent palettes supported by Liquid Expressive.
enum LiquidAccent {
  vermilion('vermilion', 'Signal vermilion'),
  cobalt('cobalt', 'Bioluminescent cobalt'),
  monochrome('monochrome', 'Pure monochrome');

  const LiquidAccent(this.storageKey, this.label);

  final String storageKey;
  final String label;

  static LiquidAccent fromStorageKey(String? key) {
    for (final value in values) {
      if (value.storageKey == key) return value;
    }
    return LiquidAccent.vermilion;
  }

  Color resolveFor(Brightness brightness) {
    return switch (this) {
      LiquidAccent.vermilion =>
        brightness == Brightness.dark
            ? const Color(0xFFFF573B)
            : const Color(0xFFFF4D2E),
      LiquidAccent.cobalt => const Color(0xFF2E5BFF),
      LiquidAccent.monochrome =>
        brightness == Brightness.dark
            ? const Color(0xFFF4F2EE)
            : const Color(0xFF111116),
    };
  }

  Color onAccentFor(Brightness brightness) {
    return switch (this) {
      LiquidAccent.vermilion => const Color(0xFFFFFFFF),
      LiquidAccent.cobalt => const Color(0xFFFFFFFF),
      LiquidAccent.monochrome =>
        brightness == Brightness.dark
            ? const Color(0xFF0E0D0C)
            : const Color(0xFFF7F5F0),
    };
  }
}

/// Design token extension for Squidkit's Liquid Expressive visual system.
@immutable
class LiquidTokens extends ThemeExtension<LiquidTokens> {
  const LiquidTokens({
    required this.brightness,
    required this.accentVariant,
    required this.canvas,
    required this.elevated,
    required this.secondary,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.accentActiveFg,
    required this.cardBorder,
    required this.chromeBorder,
    required this.iconBadgeBg,
    required this.iconBadgeBorder,
    required this.dockGlassBg,
    required this.glassTint,
    required this.glassOpacity,
    required this.glassBlur,
    required this.auraPrimary,
    required this.auraSecondary,
    required this.hairlineHighlight,
    required this.radiusSmall,
    required this.radiusMedium,
    required this.radiusLarge,
    required this.radiusPill,
    required this.spaceXs,
    required this.spaceSm,
    required this.spaceMd,
    required this.spaceLg,
    required this.spaceXl,
  });

  factory LiquidTokens.dark(LiquidAccent accentVariant) {
    final accentColor = accentVariant.resolveFor(Brightness.dark);
    final accentSoftColor = switch (accentVariant) {
      LiquidAccent.vermilion => const Color(0x26FF573B),
      LiquidAccent.cobalt => const Color(0x262E5BFF),
      LiquidAccent.monochrome => const Color(0x26F4F2EE),
    };
    final activeFg = switch (accentVariant) {
      LiquidAccent.vermilion => const Color(0xFFFF6B52),
      LiquidAccent.cobalt => const Color(0xFF6B8FFF),
      LiquidAccent.monochrome => const Color(0xFFF4F2EE),
    };
    return LiquidTokens(
      brightness: Brightness.dark,
      accentVariant: accentVariant,
      canvas: const Color(0xFF0E0D0C),
      elevated: const Color(0xFF181715),
      secondary: const Color(0xFF22201E),
      textPrimary: const Color(0xFFF4F2EE),
      textSecondary: const Color(0xFF9E9A93),
      accent: accentColor,
      onAccent: accentVariant.onAccentFor(Brightness.dark),
      accentSoft: accentSoftColor,
      accentActiveFg: activeFg,
      cardBorder: const Color(0x14FFFFFF),
      chromeBorder: const Color(0x1FFFFFFF),
      iconBadgeBg: const Color(0xFF242220),
      iconBadgeBorder: const Color(0x12FFFFFF),
      dockGlassBg: const Color(0xE61D1B19),
      glassTint: const Color(0xFF22201E),
      glassOpacity: 0.90,
      glassBlur: 24,
      auraPrimary: accentVariant == LiquidAccent.monochrome
          ? const Color(0xFFFFFFFF).withValues(alpha: 0.04)
          : accentColor.withValues(alpha: 0.08),
      auraSecondary: const Color(0x000E0D0C),
      hairlineHighlight: const Color(0x14FFFFFF),
      radiusSmall: 12,
      radiusMedium: 20,
      radiusLarge: 28,
      radiusPill: 999,
      spaceXs: 4,
      spaceSm: 8,
      spaceMd: 16,
      spaceLg: 24,
      spaceXl: 32,
    );
  }

  factory LiquidTokens.light(LiquidAccent accentVariant) {
    final accentColor = accentVariant.resolveFor(Brightness.light);
    return LiquidTokens(
      brightness: Brightness.light,
      accentVariant: accentVariant,
      canvas: const Color(0xFFF7F5F0),
      elevated: const Color(0xFFFFFFFF),
      secondary: const Color(0xFFEFECE6),
      textPrimary: const Color(0xFF111116),
      textSecondary: const Color(0xFF636672),
      accent: accentColor,
      onAccent: accentVariant.onAccentFor(Brightness.light),
      accentSoft: accentColor.withValues(alpha: 0.12),
      accentActiveFg: accentColor,
      cardBorder: Colors.transparent,
      chromeBorder: Colors.transparent,
      iconBadgeBg: const Color(0xFFEFECE6),
      iconBadgeBorder: Colors.transparent,
      dockGlassBg: const Color(0xC2FFFFFF),
      glassTint: const Color(0xFFFFFFFF),
      glassOpacity: 0.76,
      glassBlur: 22,
      auraPrimary: accentColor.withValues(
        alpha: accentVariant == LiquidAccent.monochrome ? 0.06 : 0.10,
      ),
      auraSecondary: const Color(0xFF2E5BFF).withValues(
        alpha: accentVariant == LiquidAccent.monochrome ? 0.03 : 0.05,
      ),
      hairlineHighlight: Colors.white.withValues(alpha: 0.65),
      radiusSmall: 12,
      radiusMedium: 20,
      radiusLarge: 28,
      radiusPill: 999,
      spaceXs: 4,
      spaceSm: 8,
      spaceMd: 16,
      spaceLg: 24,
      spaceXl: 32,
    );
  }

  final Brightness brightness;
  final LiquidAccent accentVariant;
  final Color canvas;
  final Color elevated;
  final Color secondary;
  final Color textPrimary;
  final Color textSecondary;
  final Color accent;
  final Color onAccent;
  final Color accentSoft;
  final Color accentActiveFg;
  final Color cardBorder;
  final Color chromeBorder;
  final Color iconBadgeBg;
  final Color iconBadgeBorder;
  final Color dockGlassBg;
  final Color glassTint;
  final double glassOpacity;
  final double glassBlur;
  final Color auraPrimary;
  final Color auraSecondary;
  final Color hairlineHighlight;
  final double radiusSmall;
  final double radiusMedium;
  final double radiusLarge;
  final double radiusPill;
  final double spaceXs;
  final double spaceSm;
  final double spaceMd;
  final double spaceLg;
  final double spaceXl;

  /// Display tracking (-0.03em) applied to Plus Jakarta Sans headings.
  TextStyle displayHeading({double fontSize = 30}) {
    return GoogleFonts.plusJakartaSans(
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      letterSpacing: fontSize * -0.03,
      height: 1.12,
      color: textPrimary,
    );
  }

  /// Reserved exclusively for Welcome and Wrapped display headers.
  TextStyle editorialDisplay({double fontSize = 44}) {
    return GoogleFonts.instrumentSerif(
      fontSize: fontSize,
      fontWeight: FontWeight.w400,
      letterSpacing: fontSize * -0.02,
      height: 1.05,
      color: textPrimary,
    );
  }

  /// Tabular numeric style required on every counter, timer, and metric.
  TextStyle metricStyle({
    double fontSize = 24,
    FontWeight fontWeight = FontWeight.w600,
    Color? color,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: fontSize * -0.02,
      fontFeatures: const [FontFeature.tabularFigures()],
      color: color ?? textPrimary,
    );
  }

  @override
  LiquidTokens copyWith({
    Brightness? brightness,
    LiquidAccent? accentVariant,
    Color? canvas,
    Color? elevated,
    Color? secondary,
    Color? textPrimary,
    Color? textSecondary,
    Color? accent,
    Color? onAccent,
    Color? accentSoft,
    Color? accentActiveFg,
    Color? cardBorder,
    Color? chromeBorder,
    Color? iconBadgeBg,
    Color? iconBadgeBorder,
    Color? dockGlassBg,
    Color? glassTint,
    double? glassOpacity,
    double? glassBlur,
    Color? auraPrimary,
    Color? auraSecondary,
    Color? hairlineHighlight,
    double? radiusSmall,
    double? radiusMedium,
    double? radiusLarge,
    double? radiusPill,
    double? spaceXs,
    double? spaceSm,
    double? spaceMd,
    double? spaceLg,
    double? spaceXl,
  }) {
    return LiquidTokens(
      brightness: brightness ?? this.brightness,
      accentVariant: accentVariant ?? this.accentVariant,
      canvas: canvas ?? this.canvas,
      elevated: elevated ?? this.elevated,
      secondary: secondary ?? this.secondary,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      accentSoft: accentSoft ?? this.accentSoft,
      accentActiveFg: accentActiveFg ?? this.accentActiveFg,
      cardBorder: cardBorder ?? this.cardBorder,
      chromeBorder: chromeBorder ?? this.chromeBorder,
      iconBadgeBg: iconBadgeBg ?? this.iconBadgeBg,
      iconBadgeBorder: iconBadgeBorder ?? this.iconBadgeBorder,
      dockGlassBg: dockGlassBg ?? this.dockGlassBg,
      glassTint: glassTint ?? this.glassTint,
      glassOpacity: glassOpacity ?? this.glassOpacity,
      glassBlur: glassBlur ?? this.glassBlur,
      auraPrimary: auraPrimary ?? this.auraPrimary,
      auraSecondary: auraSecondary ?? this.auraSecondary,
      hairlineHighlight: hairlineHighlight ?? this.hairlineHighlight,
      radiusSmall: radiusSmall ?? this.radiusSmall,
      radiusMedium: radiusMedium ?? this.radiusMedium,
      radiusLarge: radiusLarge ?? this.radiusLarge,
      radiusPill: radiusPill ?? this.radiusPill,
      spaceXs: spaceXs ?? this.spaceXs,
      spaceSm: spaceSm ?? this.spaceSm,
      spaceMd: spaceMd ?? this.spaceMd,
      spaceLg: spaceLg ?? this.spaceLg,
      spaceXl: spaceXl ?? this.spaceXl,
    );
  }

  @override
  LiquidTokens lerp(ThemeExtension<LiquidTokens>? other, double t) {
    if (other is! LiquidTokens) return this;
    return LiquidTokens(
      brightness: t < 0.5 ? brightness : other.brightness,
      accentVariant: t < 0.5 ? accentVariant : other.accentVariant,
      canvas: Color.lerp(canvas, other.canvas, t)!,
      elevated: Color.lerp(elevated, other.elevated, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      accentActiveFg: Color.lerp(accentActiveFg, other.accentActiveFg, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      chromeBorder: Color.lerp(chromeBorder, other.chromeBorder, t)!,
      iconBadgeBg: Color.lerp(iconBadgeBg, other.iconBadgeBg, t)!,
      iconBadgeBorder: Color.lerp(iconBadgeBorder, other.iconBadgeBorder, t)!,
      dockGlassBg: Color.lerp(dockGlassBg, other.dockGlassBg, t)!,
      glassTint: Color.lerp(glassTint, other.glassTint, t)!,
      glassOpacity: lerpDouble(glassOpacity, other.glassOpacity, t),
      glassBlur: lerpDouble(glassBlur, other.glassBlur, t),
      auraPrimary: Color.lerp(auraPrimary, other.auraPrimary, t)!,
      auraSecondary: Color.lerp(auraSecondary, other.auraSecondary, t)!,
      hairlineHighlight: Color.lerp(
        hairlineHighlight,
        other.hairlineHighlight,
        t,
      )!,
      radiusSmall: lerpDouble(radiusSmall, other.radiusSmall, t),
      radiusMedium: lerpDouble(radiusMedium, other.radiusMedium, t),
      radiusLarge: lerpDouble(radiusLarge, other.radiusLarge, t),
      radiusPill: lerpDouble(radiusPill, other.radiusPill, t),
      spaceXs: lerpDouble(spaceXs, other.spaceXs, t),
      spaceSm: lerpDouble(spaceSm, other.spaceSm, t),
      spaceMd: lerpDouble(spaceMd, other.spaceMd, t),
      spaceLg: lerpDouble(spaceLg, other.spaceLg, t),
      spaceXl: lerpDouble(spaceXl, other.spaceXl, t),
    );
  }

  static double lerpDouble(double a, double b, double t) => a + (b - a) * t;
}

extension LiquidTokensBuildContext on BuildContext {
  LiquidTokens get liquid =>
      Theme.of(this).extension<LiquidTokens>() ??
      LiquidTokens.dark(LiquidAccent.vermilion);
}
