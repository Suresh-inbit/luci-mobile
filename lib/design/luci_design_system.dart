import 'package:material_ui/material_ui.dart';

/// Semantic telemetry palette for the Sleek Bento UI.
///
/// Always access via [LuciTelemetryColors.of] so standalone widget tests
/// that mount screens under a plain `MaterialApp` still get crisp defaults.
@immutable
class LuciTelemetryColors extends ThemeExtension<LuciTelemetryColors> {
  const LuciTelemetryColors({
    required this.download,
    required this.upload,
    required this.healthy,
    required this.warning,
    required this.critical,
    required this.heroStart,
    required this.heroEnd,
    required this.cardSurface,
    required this.cardBorder,
    required this.subtleFill,
    required this.accentGlow,
  });

  final Color download;
  final Color upload;
  final Color healthy;
  final Color warning;
  final Color critical;
  final Color heroStart;
  final Color heroEnd;
  final Color cardSurface;
  final Color cardBorder;
  final Color subtleFill;
  final Color accentGlow;

  static const LuciTelemetryColors light = LuciTelemetryColors(
    download: Color(0xFF059669), // Emerald 600
    upload: Color(0xFF0891B2), // Cyan 600
    healthy: Color(0xFF059669), // Emerald 600
    warning: Color(0xFFD97706), // Amber 600
    critical: Color(0xFFE11D48), // Rose 600
    heroStart: Color(0xFFEEF2FF), // Indigo 50
    heroEnd: Color(0xFFFFFFFF), // Pure white
    cardSurface: Color(0xFFFFFFFF),
    cardBorder: Color(0xFFE2E8F0), // Slate 200
    subtleFill: Color(0xFFF1F5F9), // Slate 100
    accentGlow: Color(0xFF4F46E5), // Indigo 600
  );

  static const LuciTelemetryColors dark = LuciTelemetryColors(
    download: Color(0xFF10B981), // Emerald 500
    upload: Color(0xFF22D3EE), // Cyan 400
    healthy: Color(0xFF10B981), // Emerald 500
    warning: Color(0xFFF59E0B), // Amber 500
    critical: Color(0xFFFB7185), // Rose 400
    heroStart: Color(0xFF172038), // Deep indigo-slate
    heroEnd: Color(0xFF131B2C), // Bento card dark
    cardSurface: Color(0xFF131B2C),
    cardBorder: Color(0xFF243049), // Tonal slate border
    subtleFill: Color(0xFF1B253A),
    accentGlow: Color(0xFF818CF8), // Indigo 400
  );

  static LuciTelemetryColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<LuciTelemetryColors>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  /// Picks healthy / warning / critical for a 0..100 utilization percentage.
  Color forUtilization(double percent) {
    if (percent >= 85) return critical;
    if (percent >= 60) return warning;
    return healthy;
  }

  @override
  LuciTelemetryColors copyWith({
    Color? download,
    Color? upload,
    Color? healthy,
    Color? warning,
    Color? critical,
    Color? heroStart,
    Color? heroEnd,
    Color? cardSurface,
    Color? cardBorder,
    Color? subtleFill,
    Color? accentGlow,
  }) {
    return LuciTelemetryColors(
      download: download ?? this.download,
      upload: upload ?? this.upload,
      healthy: healthy ?? this.healthy,
      warning: warning ?? this.warning,
      critical: critical ?? this.critical,
      heroStart: heroStart ?? this.heroStart,
      heroEnd: heroEnd ?? this.heroEnd,
      cardSurface: cardSurface ?? this.cardSurface,
      cardBorder: cardBorder ?? this.cardBorder,
      subtleFill: subtleFill ?? this.subtleFill,
      accentGlow: accentGlow ?? this.accentGlow,
    );
  }

  @override
  LuciTelemetryColors lerp(
    covariant ThemeExtension<LuciTelemetryColors>? other,
    double t,
  ) {
    if (other is! LuciTelemetryColors) return this;
    return LuciTelemetryColors(
      download: Color.lerp(download, other.download, t)!,
      upload: Color.lerp(upload, other.upload, t)!,
      healthy: Color.lerp(healthy, other.healthy, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      critical: Color.lerp(critical, other.critical, t)!,
      heroStart: Color.lerp(heroStart, other.heroStart, t)!,
      heroEnd: Color.lerp(heroEnd, other.heroEnd, t)!,
      cardSurface: Color.lerp(cardSurface, other.cardSurface, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      subtleFill: Color.lerp(subtleFill, other.subtleFill, t)!,
      accentGlow: Color.lerp(accentGlow, other.accentGlow, t)!,
    );
  }
}

/// Standardized spacing constants for consistent layout
class LuciSpacing {
  static const double xs = 4.0; // Micro spacing
  static const double sm = 8.0; // Small spacing
  static const double md = 16.0; // Standard spacing
  static const double lg = 24.0; // Large spacing
  static const double xl = 32.0; // Extra large spacing
  static const double xxl = 48.0; // Section spacing
}

/// Standardized text styles for consistent typography
class LuciTextStyles {
  static TextStyle sectionHeader(BuildContext context) {
    return Theme.of(context).textTheme.titleSmall!.copyWith(
      color: Theme.of(context).colorScheme.primary,
      fontWeight: FontWeight.w800,
      letterSpacing: 1.0,
    );
  }

  static TextStyle cardTitle(BuildContext context) {
    return Theme.of(context).textTheme.titleMedium!.copyWith(
      fontWeight: FontWeight.w700,
      color: Theme.of(context).colorScheme.onSurface,
    );
  }

  static TextStyle cardSubtitle(BuildContext context) {
    return Theme.of(context).textTheme.bodySmall!.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      fontSize: 12,
      fontWeight: FontWeight.w400,
      letterSpacing: 0.1,
    );
  }

  static TextStyle detailLabel(BuildContext context) {
    return Theme.of(context).textTheme.bodySmall!.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
  }

  static TextStyle detailValue(BuildContext context) {
    return Theme.of(context).textTheme.bodyMedium!.copyWith(
      fontWeight: FontWeight.w600,
      color: Theme.of(context).colorScheme.onSurface,
    );
  }

  static TextStyle tabularValue(
    BuildContext context, {
    double? fontSize,
    FontWeight fontWeight = FontWeight.w700,
    Color? color,
  }) {
    return (Theme.of(context).textTheme.titleMedium ?? const TextStyle())
        .copyWith(
          fontSize: fontSize,
          fontWeight: fontWeight,
          color: color ?? Theme.of(context).colorScheme.onSurface,
          fontFeatures: const [FontFeature.tabularFigures()],
        );
  }

  static TextStyle errorText(BuildContext context) {
    return Theme.of(context).textTheme.bodyMedium!
        .copyWith(color: Theme.of(context).colorScheme.onErrorContainer);
  }
}

/// Standardized animation constants for consistent motion
class LuciAnimations {
  // Standard durations
  static const Duration fast = Duration(
    milliseconds: 200,
  ); // Micro interactions
  static const Duration standard = Duration(
    milliseconds: 400,
  ); // Card expansions
  static const Duration slow = Duration(milliseconds: 600); // Page transitions
  static const Duration chart = Duration(
    milliseconds: 800,
  ); // Data visualizations

  // Standard curves
  static const Curve easeOut = Curves.easeOutCubic;
  static const Curve easeInOut = Curves.easeInOutCubic;
  static const Curve elastic = Curves.elasticOut;
}

/// Standardized card design system
class LuciCardStyles {
  static BorderRadius standardRadius = BorderRadius.circular(16.0);
  static BorderRadius largeRadius = BorderRadius.circular(20.0);

  static BoxDecoration bentoDecoration(
    BuildContext context, {
    BorderRadius? borderRadius,
    Color? color,
  }) {
    final telemetry = LuciTelemetryColors.of(context);
    return BoxDecoration(
      color: color ?? telemetry.cardSurface,
      borderRadius: borderRadius ?? largeRadius,
      border: Border.all(color: telemetry.cardBorder, width: 1),
    );
  }

  static BoxDecoration heroDecoration(
    BuildContext context, {
    BorderRadius? borderRadius,
  }) {
    final telemetry = LuciTelemetryColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [telemetry.heroStart, telemetry.heroEnd],
      ),
      borderRadius: borderRadius ?? largeRadius,
      border: Border.all(
        color: isDark
            ? telemetry.accentGlow.withValues(alpha: 0.28)
            : telemetry.cardBorder,
        width: 1,
      ),
      boxShadow: [
        BoxShadow(
          color: telemetry.accentGlow.withValues(alpha: isDark ? 0.10 : 0.06),
          blurRadius: 20,
          offset: const Offset(0, 6),
        ),
      ],
    );
  }

  static BoxDecoration standardCard(
    BuildContext context, {
    bool isElevated = false,
    bool isSelected = false,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final telemetry = LuciTelemetryColors.of(context);
    return BoxDecoration(
      color: telemetry.cardSurface,
      borderRadius: largeRadius,
      border: Border.all(
        color: isSelected
            ? colorScheme.primary.withValues(alpha: 0.45)
            : telemetry.cardBorder,
        width: isSelected ? 1.5 : 1,
      ),
      boxShadow: isElevated
          ? [
              BoxShadow(
                color: Theme.of(context).shadowColor.withValues(alpha: 0.06),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ]
          : null,
    );
  }

  static Widget standardCardWrapper({
    required BuildContext context,
    required Widget child,
    bool isElevated = false,
    bool isSelected = false,
    VoidCallback? onTap,
    EdgeInsets? margin,
    EdgeInsets? padding,
  }) {
    return Container(
      margin: margin ?? const EdgeInsets.symmetric(vertical: LuciSpacing.sm),
      decoration: standardCard(
        context,
        isElevated: isElevated,
        isSelected: isSelected,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: largeRadius,
        child: InkWell(
          borderRadius: largeRadius,
          onTap: onTap,
          child: Padding(
            padding: padding ?? const EdgeInsets.all(LuciSpacing.md),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Standardized status indicators
class LuciStatusIndicators {
  static Widget statusDot(
    BuildContext context,
    bool isActive, {
    double size = 10.0,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isActive ? Colors.green : colorScheme.error,
        shape: BoxShape.circle,
        border: Border.all(color: colorScheme.surface, width: 1.5),
      ),
    );
  }

  static Widget statusChip(BuildContext context, String label, bool isActive) {
    final colorScheme = Theme.of(context).colorScheme;
    return Chip(
      label: Text(label),
      labelStyle: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: isActive ? colorScheme.onPrimary : colorScheme.onError,
      ),
      backgroundColor: isActive
          ? colorScheme.primary.withValues(alpha: 0.8)
          : colorScheme.error.withValues(alpha: 0.7),
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
    );
  }
}
