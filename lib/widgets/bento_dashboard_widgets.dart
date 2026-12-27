import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:luci_mobile/design/luci_design_system.dart';
import 'package:luci_mobile/l10n/luci_localizations.dart';
import 'package:luci_mobile/models/custom_luci_page.dart';
import 'package:luci_mobile/models/system_details.dart';
import 'package:luci_mobile/widgets/custom_luci_page_helpers.dart';
import 'package:luci_mobile/widgets/platform_ui/platform_ui.dart';
import 'package:luci_mobile/widgets/platform_ui/vocabulary.dart';
import 'package:luci_mobile/widgets/system_details_sheet.dart';

/// A sleek 240-degree animated radial gauge for CPU and memory utilization.
class BentoRadialGauge extends StatelessWidget {
  const BentoRadialGauge({
    super.key,
    required this.label,
    required this.valueText,
    required this.percent,
    this.caption,
    this.size = 92,
  });

  final String label;
  final String valueText;

  /// Normalized utilization percentage (0..100). Null renders an empty track.
  final double? percent;
  final String? caption;
  final double size;

  @override
  Widget build(BuildContext context) {
    final telemetry = LuciTelemetryColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final clamped = (percent ?? 0).clamp(0.0, 100.0);
    final activeColor = percent == null
        ? scheme.outlineVariant
        : telemetry.forUtilization(clamped);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: clamped / 100.0),
            duration: LuciAnimations.chart,
            curve: LuciAnimations.easeOut,
            builder: (context, progress, child) {
              return CustomPaint(
                painter: _RadialGaugePainter(
                  progress: percent == null ? 0 : progress,
                  trackColor: telemetry.subtleFill,
                  activeColor: activeColor,
                ),
                child: child,
              );
            },
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    valueText,
                    style: LuciTextStyles.tabularValue(
                      context,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: scheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        if (caption != null) ...[
          const SizedBox(height: 1),
          Text(
            caption!,
            style: LuciTextStyles.tabularValue(
              context,
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.85),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ],
    );
  }
}

class _RadialGaugePainter extends CustomPainter {
  const _RadialGaugePainter({
    required this.progress,
    required this.trackColor,
    required this.activeColor,
  });

  final double progress;
  final Color trackColor;
  final Color activeColor;

  static const double _startAngle = 150 * math.pi / 180;
  static const double _sweepAngle = 240 * math.pi / 180;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 8.5;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, _startAngle, _sweepAngle, false, trackPaint);

    if (progress > 0) {
      final activePaint = Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        rect,
        _startAngle,
        _sweepAngle * progress.clamp(0.0, 1.0),
        false,
        activePaint,
      );
    }
  }

  @override
  bool shouldRepaint(_RadialGaugePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.activeColor != activeColor;
}

/// Sleek Hero Bento card combining router identity, firmware badge, uptime,
/// CPU/Memory radial gauges, and optional GL.iNet thermal/fan telemetry.
class BentoHeroRouterCard extends StatelessWidget {
  const BentoHeroRouterCard({
    super.key,
    required this.model,
    required this.version,
    required this.channelLabel,
    required this.channelBackground,
    required this.channelForeground,
    required this.uptimeText,
    required this.cpuLabel,
    required this.cpuValueText,
    required this.cpuPercent,
    required this.memoryLabel,
    required this.memoryValueText,
    required this.memoryPercent,
    this.memoryCaption,
    this.cpuTempText,
    this.fanText,
    this.details = const [],
  });

  final String model;
  final String version;
  final String channelLabel;
  final Color channelBackground;
  final Color channelForeground;
  final String uptimeText;
  final String cpuLabel;
  final String cpuValueText;
  final double? cpuPercent;
  final String memoryLabel;
  final String memoryValueText;
  final double? memoryPercent;
  final String? memoryCaption;
  final String? cpuTempText;
  final String? fanText;
  final List<(SystemDetail, String)> details;

  @override
  Widget build(BuildContext context) {
    final telemetry = LuciTelemetryColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;

    return Container(
      decoration: LuciCardStyles.heroDecoration(context),
      clipBehavior: Clip.antiAlias,
      child: SystemDetailsTap(
        details: details,
        child: Padding(
          padding: const EdgeInsets.all(LuciSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _StatusPill(
                    dotColor: telemetry.healthy,
                    label: l10n.routerOnline,
                    background: telemetry.healthy.withValues(alpha: 0.14),
                    foreground: telemetry.healthy,
                  ),
                  const SizedBox(width: LuciSpacing.sm),
                  _InfoPill(
                    icon: Icons.schedule_rounded,
                    label: uptimeText,
                    background: telemetry.subtleFill,
                    foreground: scheme.onSurfaceVariant,
                  ),
                  const Spacer(),
                  if (details.isNotEmpty)
                    Semantics(
                      label: l10n.systemDetails,
                      button: true,
                      child: Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: LuciSpacing.sm + 2),
              Text(
                model,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: LuciSpacing.xs + 2,
                runSpacing: LuciSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    version,
                    style: LuciTextStyles.tabularValue(
                      context,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: channelBackground,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      channelLabel,
                      style: TextStyle(
                        color: channelForeground,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: LuciSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Expanded(
                    child: BentoRadialGauge(
                      label: cpuLabel,
                      valueText: cpuValueText,
                      percent: cpuPercent,
                    ),
                  ),
                  Container(width: 1, height: 76, color: telemetry.cardBorder),
                  Expanded(
                    child: BentoRadialGauge(
                      label: memoryLabel,
                      valueText: memoryValueText,
                      percent: memoryPercent,
                      caption: memoryCaption,
                    ),
                  ),
                ],
              ),
              if (cpuTempText != null || fanText != null) ...[
                const SizedBox(height: LuciSpacing.sm + 2),
                Wrap(
                  spacing: LuciSpacing.sm,
                  runSpacing: LuciSpacing.xs,
                  children: [
                    if (cpuTempText != null)
                      _InfoPill(
                        icon: Icons.thermostat_rounded,
                        label: '${l10n.cpuTemperature}: $cpuTempText',
                        background: telemetry.subtleFill,
                        foreground: scheme.onSurface,
                      ),
                    if (fanText != null)
                      _InfoPill(
                        icon: Icons.air_rounded,
                        label: '${l10n.fan}: $fanText',
                        background: telemetry.subtleFill,
                        foreground: scheme.onSurface,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.dotColor,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final Color dotColor;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: dotColor.withValues(alpha: 0.55),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: foreground),
          const SizedBox(width: 5),
          Text(
            label,
            style: LuciTextStyles.tabularValue(
              context,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact Bento speed indicator tile used for Download & Upload metrics.
class BentoSpeedTile extends StatelessWidget {
  const BentoSpeedTile({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.speedText,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String speedText;

  @override
  Widget build(BuildContext context) {
    final telemetry = LuciTelemetryColors.of(context);
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: telemetry.subtleFill,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 1),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  child: Align(
                    key: ValueKey(speedText),
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        speedText,
                        style: LuciTextStyles.tabularValue(
                          context,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One storage partition metric rendered inside [BentoStorageCard].
class BentoStorageMetric {
  const BentoStorageMetric({
    required this.label,
    required this.valueText,
    required this.caption,
    required this.percent,
    required this.icon,
    required this.color,
  });

  final String label;
  final String valueText;
  final String caption;
  final double percent;
  final IconData icon;
  final Color color;
}

/// Compact two-column Bento card displaying router storage occupancy
/// (e.g., User Storage `/` and Temp Memory `/tmp`).
class BentoStorageCard extends StatelessWidget {
  const BentoStorageCard({
    super.key,
    required this.metrics,
    this.title = 'Storage',
  });

  final String title;
  final List<BentoStorageMetric> metrics;

  @override
  Widget build(BuildContext context) {
    if (metrics.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;

    return Container(
      decoration: LuciCardStyles.bentoDecoration(context),
      padding: const EdgeInsets.all(LuciSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.storage_rounded, size: 18, color: scheme.primary),
              const SizedBox(width: 6),
              Text(
                title,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: LuciSpacing.sm + 2),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < metrics.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(child: _StorageTile(metric: metrics[i])),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StorageTile extends StatelessWidget {
  const _StorageTile({required this.metric});

  final BentoStorageMetric metric;

  @override
  Widget build(BuildContext context) {
    final telemetry = LuciTelemetryColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final clamped = metric.percent.clamp(0.0, 100.0);
    final barColor = telemetry.forUtilization(clamped);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: telemetry.subtleFill,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: metric.color.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: metric.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(metric.icon, size: 15, color: metric.color),
              ),
              const Spacer(),
              Text(
                '${clamped.toStringAsFixed(0)}%',
                style: LuciTextStyles.tabularValue(
                  context,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: barColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            metric.label.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              fontSize: 10,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              metric.valueText,
              style: LuciTextStyles.tabularValue(
                context,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: scheme.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            metric.caption,
            style: LuciTextStyles.tabularValue(
              context,
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: scheme.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 5,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: scheme.onSurface.withValues(alpha: 0.08)),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: clamped / 100.0,
                    child: ColoredBox(color: barColor),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Horizontal Bento strip of quick-launch custom LuCI web page tiles.
class BentoQuickPagesStrip extends StatelessWidget {
  const BentoQuickPagesStrip({
    super.key,
    required this.pages,
    required this.onOpenPage,
    required this.onManage,
    this.liveBadges = const {},
  });

  final List<CustomLuciPage> pages;
  final ValueChanged<CustomLuciPage> onOpenPage;
  final VoidCallback onManage;

  /// Optional live telemetry badges keyed by [CustomLuciPage.id].
  final Map<String, ({String label, Color dotColor})> liveBadges;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final telemetry = LuciTelemetryColors.of(context);
    final hasBadges = liveBadges.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            children: [
              Text(
                l10n.luciWebPages,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
              const Spacer(),
              AdaptiveButton(
                label: l10n.manage,
                style: AdaptiveButtonStyle.plain,
                size: AdaptiveButtonSize.small,
                onPressed: onManage,
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: hasBadges ? 104 : 88,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final page in pages) ...[
                _QuickPageTile(
                  page: page,
                  liveBadge: liveBadges[page.id],
                  onTap: () => onOpenPage(page),
                ),
                const SizedBox(width: 10),
              ],
              SizedBox(
                width: 96,
                child: Container(
                  decoration: BoxDecoration(
                    color: telemetry.subtleFill,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: telemetry.cardBorder),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: onManage,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_rounded,
                            color: scheme.primary,
                            size: 22,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.add,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuickPageTile extends StatelessWidget {
  const _QuickPageTile({
    required this.page,
    required this.onTap,
    this.liveBadge,
  });

  final CustomLuciPage page;
  final VoidCallback onTap;
  final ({String label, Color dotColor})? liveBadge;

  @override
  Widget build(BuildContext context) {
    final tint = tintForCustomLuciCategory(context, page.category);
    final scheme = Theme.of(context).colorScheme;
    final badge = liveBadge;

    return SizedBox(
      width: 162,
      child: Container(
        decoration: LuciCardStyles.bentoDecoration(
          context,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: tint.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: tint.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Icon(
                          iconForCustomLuciPage(page.iconKey),
                          size: 16,
                          color: tint,
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        Icons.north_east_rounded,
                        size: 14,
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.65),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        page.title,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (badge != null) ...[
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: badge.dotColor,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                badge.label,
                                style: LuciTextStyles.tabularValue(
                                  context,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: scheme.onSurfaceVariant,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
