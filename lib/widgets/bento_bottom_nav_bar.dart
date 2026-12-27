import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:luci_mobile/design/luci_design_system.dart';
import 'package:luci_mobile/services/haptics.dart';
import 'package:luci_mobile/widgets/platform_ui/vocabulary.dart';

/// Destination metadata for [BentoBottomNavBar].
@immutable
class BentoNavItem {
  const BentoNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    this.tooltip,
    this.locked = false,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final String? tooltip;
  final bool locked;
}

/// Modern floating Bento pill bottom navigation dock for Android/Material.
///
/// Uses an expanding active pill indicator, rounded icons, subtle elevation,
/// haptic feedback on tab selection, and full button/selected semantics.
class BentoBottomNavBar extends StatelessWidget {
  const BentoBottomNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onTap,
  });

  final List<BentoNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onTap;

  /// Approximate height consumed above the system bottom inset so scrollable
  /// bodies can clear the floating dock cleanly.
  static const double floatingHeight = 82;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final telemetry = LuciTelemetryColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        child: Container(
          height: 66,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: telemetry.cardSurface.withValues(
              alpha: isDark ? 0.96 : 0.98,
            ),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: isDark
                  ? telemetry.accentGlow.withValues(alpha: 0.20)
                  : telemetry.cardBorder,
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.36 : 0.08),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                _DockButton(
                  item: items[i],
                  selected: i == selectedIndex,
                  scheme: scheme,
                  telemetry: telemetry,
                  onTap: () {
                    if (i != selectedIndex && !items[i].locked) {
                      unawaited(AppHaptics.selectionClick());
                    }
                    onTap(i);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DockButton extends StatelessWidget {
  const _DockButton({
    required this.item,
    required this.selected,
    required this.scheme,
    required this.telemetry,
    required this.onTap,
  });

  final BentoNavItem item;
  final bool selected;
  final ColorScheme scheme;
  final LuciTelemetryColors telemetry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeColor = scheme.primary;
    final inactiveColor = item.locked
        ? scheme.onSurface.withValues(alpha: 0.32)
        : scheme.onSurfaceVariant;
    final iconColor = selected ? activeColor : inactiveColor;

    final content = Tooltip(
      message: item.tooltip ?? item.label,
      child: Semantics(
        selected: selected,
        button: true,
        enabled: !item.locked,
        label: item.label,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: item.locked ? null : onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              height: double.infinity,
              padding: EdgeInsets.symmetric(horizontal: selected ? 10 : 4),
              decoration: BoxDecoration(
                color: selected
                    ? activeColor.withValues(alpha: 0.14)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(22),
                border: selected
                    ? Border.all(
                        color: activeColor.withValues(alpha: 0.24),
                        width: 1,
                      )
                    : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedScale(
                    scale: selected ? 1.08 : 1.0,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutBack,
                    child: Opacity(
                      opacity: item.locked ? 0.5 : 1.0,
                      child: Icon(
                        selected ? item.selectedIcon : item.icon,
                        size: 21,
                        color: iconColor,
                      ),
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: 5),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          item.label,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: activeColor,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return Expanded(flex: selected ? 13 : 5, child: content);
  }
}
