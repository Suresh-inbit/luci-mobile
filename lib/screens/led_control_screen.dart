import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luci_mobile/design/luci_design_system.dart';
import 'package:luci_mobile/l10n/failure_text.dart';
import 'package:luci_mobile/l10n/luci_localizations.dart';
import 'package:luci_mobile/models/custom_luci_page.dart';
import 'package:luci_mobile/models/led_control_status.dart';
import 'package:luci_mobile/screens/luci_web_view_screen.dart';
import 'package:luci_mobile/services/haptics.dart';
import 'package:luci_mobile/state/custom_router_services_provider.dart';
import 'package:luci_mobile/widgets/luci_app_bar.dart';
import 'package:luci_mobile/widgets/platform_ui/platform_ui.dart';
import 'package:luci_mobile/widgets/platform_ui/vocabulary.dart';

/// Native Bento control screen for the router's `luci.led-ctl` rpcd service.
class LedControlScreen extends ConsumerStatefulWidget {
  const LedControlScreen({super.key});

  @override
  ConsumerState<LedControlScreen> createState() => _LedControlScreenState();
}

class _LedControlScreenState extends ConsumerState<LedControlScreen> {
  String? _busyAction;
  bool _restarting = false;

  void _openWebFallback() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            LuciWebViewScreen(page: CustomLuciPage.defaults.first),
      ),
    );
  }

  Future<void> _sendAction(String action) async {
    if (_busyAction != null) return;
    setState(() => _busyAction = action);
    unawaited(AppHaptics.selectionClick());
    try {
      await ref.read(ledControlProvider.notifier).setAction(action);
    } catch (e) {
      if (!mounted) return;
      AdaptiveSnackBar.show(
        context,
        message: apiErrorText(context, e),
        type: AdaptiveSnackBarType.error,
      );
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  Future<void> _restartDaemon() async {
    if (_restarting) return;
    setState(() => _restarting = true);
    try {
      await ref.read(ledControlProvider.notifier).restartDaemon();
      if (!mounted) return;
      AdaptiveSnackBar.show(
        context,
        message: context.l10n.daemonRestarted,
        type: AdaptiveSnackBarType.success,
      );
    } catch (e) {
      if (!mounted) return;
      AdaptiveSnackBar.show(
        context,
        message: apiErrorText(context, e),
        type: AdaptiveSnackBarType.error,
      );
    } finally {
      if (mounted) setState(() => _restarting = false);
    }
  }

  Color _orbColor(BuildContext context, LedColorState state) {
    final telemetry = LuciTelemetryColors.of(context);
    return switch (state) {
      LedColorState.green => telemetry.healthy,
      LedColorState.blue => const Color(0xFF38BDF8),
      LedColorState.red => telemetry.critical,
      LedColorState.off => Theme.of(context).colorScheme.outlineVariant,
      LedColorState.unknown => telemetry.warning,
    };
  }

  String _stateTitle(BuildContext context, LedControlStatus status) {
    final l10n = context.l10n;
    if (status.isStealthOff) return l10n.ledStateOff;
    return switch (status.state) {
      LedColorState.green => l10n.ledStateGreen,
      LedColorState.blue => l10n.ledStateBlue,
      LedColorState.red => l10n.ledStateRed,
      LedColorState.off => l10n.ledStateOff,
      LedColorState.unknown => l10n.ledStateUnknown,
    };
  }

  String _stateDescription(BuildContext context, LedControlStatus status) {
    final l10n = context.l10n;
    if (status.isStealthOff) return l10n.ledDescOff;
    return switch (status.state) {
      LedColorState.green => l10n.ledDescGreen,
      LedColorState.blue => l10n.ledDescBlue,
      LedColorState.red => l10n.ledDescRed,
      LedColorState.off => l10n.ledDescOff,
      LedColorState.unknown => l10n.ledDescUnknown,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final asyncStatus = ref.watch(ledControlProvider);
    final isResolving = ref.watch(ledControlResolvingProvider);
    final grouped = PlatformUiCapabilities.isIOS
        ? CupertinoColors.systemGroupedBackground.resolveFrom(context)
        : null;

    return Scaffold(
      backgroundColor: grouped,
      appBar: LuciAppBar(
        title: l10n.ledControlTitle,
        showBack: true,
        backgroundColor: grouped?.withValues(alpha: 0.94),
        actions: [
          LuciAppBarAction(
            sfSymbol: 'arrow.clockwise',
            materialIcon: Icons.refresh_rounded,
            tooltip: l10n.retry,
            onPressed: () =>
                unawaited(ref.read(ledControlProvider.notifier).refresh()),
          ),
          LuciAppBarAction(
            sfSymbol: 'globe',
            materialIcon: Icons.language_rounded,
            tooltip: l10n.openInLuciWeb,
            onPressed: _openWebFallback,
          ),
        ],
      ),
      body: asyncStatus.when(
        loading: () => const Center(child: AdaptiveProgressIndicator()),
        error: (error, _) => LuciErrorDisplay(
          title: l10n.ledControlTitle,
          message: apiErrorText(context, error),
          actionLabel: l10n.retry,
          onAction: () =>
              unawaited(ref.read(ledControlProvider.notifier).refresh()),
          icon: Icons.lightbulb_outline_rounded,
        ),
        data: (status) {
          if (status == null) {
            return LuciEmptyState(
              title: l10n.ledControlTitle,
              message: l10n.ledUnavailable,
              icon: Icons.lightbulb_outline_rounded,
              actionLabel: l10n.openInLuciWeb,
              onAction: _openWebFallback,
            );
          }
          return _buildBody(context, status, isResolving);
        },
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    LedControlStatus status,
    bool isResolving,
  ) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final telemetry = LuciTelemetryColors.of(context);
    final orbColor = _orbColor(context, status.state);
    final isLit = !status.isStealthOff && status.state != LedColorState.unknown;

    return AdaptiveRefreshIndicator(
      onRefresh: () => ref.read(ledControlProvider.notifier).refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(LuciSpacing.md),
        children: [
          Container(
            decoration: LuciCardStyles.heroDecoration(context),
            padding: const EdgeInsets.all(LuciSpacing.lg),
            child: Column(
              children: [
                AnimatedContainer(
                  duration: LuciAnimations.standard,
                  curve: LuciAnimations.easeOut,
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: orbColor.withValues(alpha: isLit ? 0.22 : 0.14),
                    border: Border.all(
                      color: orbColor.withValues(alpha: isLit ? 0.72 : 0.35),
                      width: 2.5,
                    ),
                    boxShadow: isLit
                        ? [
                            BoxShadow(
                              color: orbColor.withValues(alpha: 0.45),
                              blurRadius: 28,
                              spreadRadius: 4,
                            ),
                          ]
                        : null,
                  ),
                  child: Center(
                    child: Icon(
                      status.isStealthOff
                          ? Icons.lightbulb_outline_rounded
                          : Icons.lightbulb_rounded,
                      size: 40,
                      color: orbColor,
                    ),
                  ),
                ),
                const SizedBox(height: LuciSpacing.md),
                Text(
                  _stateTitle(context, status),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _stateDescription(context, status),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (isResolving) ...[
                  const SizedBox(height: LuciSpacing.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 12,
                          height: 12,
                          child: AdaptiveProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          l10n.ledResolving,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: scheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: LuciSpacing.lg),
                Text(
                  l10n.ledChannels,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: LuciSpacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _ChannelPill(
                      label: 'R',
                      active: status.red,
                      color: telemetry.critical,
                    ),
                    const SizedBox(width: 10),
                    _ChannelPill(
                      label: 'G',
                      active: status.green,
                      color: telemetry.healthy,
                    ),
                    const SizedBox(width: 10),
                    _ChannelPill(
                      label: 'B',
                      active: status.blue,
                      color: const Color(0xFF38BDF8),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: LuciSpacing.md),
          Container(
            decoration: LuciCardStyles.bentoDecoration(context),
            padding: const EdgeInsets.all(LuciSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: AdaptiveButton(
                        label: l10n.ledModeAuto,
                        materialIcon: Icons.auto_awesome_rounded,
                        sfSymbol: const SFSymbol('sparkles'),
                        style: status.mode == LedMode.auto
                            ? AdaptiveButtonStyle.filled
                            : AdaptiveButtonStyle.tinted,
                        busy: _busyAction == 'on',
                        enabled: _busyAction == null,
                        onPressed: () => unawaited(_sendAction('on')),
                      ),
                    ),
                    const SizedBox(width: LuciSpacing.sm),
                    Expanded(
                      child: AdaptiveButton(
                        label: l10n.ledModeOff,
                        materialIcon: Icons.nights_stay_rounded,
                        sfSymbol: const SFSymbol('moon.fill'),
                        style: status.mode == LedMode.off
                            ? AdaptiveButtonStyle.filled
                            : AdaptiveButtonStyle.tinted,
                        busy: _busyAction == 'off',
                        enabled: _busyAction == null,
                        onPressed: () => unawaited(_sendAction('off')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: LuciSpacing.sm),
                AdaptiveButton(
                  label: l10n.ledToggle,
                  materialIcon: Icons.power_settings_new_rounded,
                  sfSymbol: const SFSymbol('power'),
                  style: AdaptiveButtonStyle.bordered,
                  busy: _busyAction == 'toggle',
                  enabled: _busyAction == null,
                  onPressed: () => unawaited(_sendAction('toggle')),
                ),
              ],
            ),
          ),
          const SizedBox(height: LuciSpacing.md),
          Container(
            decoration: LuciCardStyles.bentoDecoration(context),
            padding: const EdgeInsets.symmetric(
              horizontal: LuciSpacing.md,
              vertical: 14,
            ),
            child: Row(
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: status.isServiceRunning
                        ? telemetry.healthy
                        : telemetry.warning,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.ledServiceName,
                        style: LuciTextStyles.cardTitle(context),
                      ),
                      Text(
                        status.isServiceRunning
                            ? l10n.serviceRunningLabel
                            : l10n.serviceInactiveLabel,
                        style: LuciTextStyles.cardSubtitle(context),
                      ),
                    ],
                  ),
                ),
                AdaptiveButton(
                  label: l10n.restartDaemon,
                  style: AdaptiveButtonStyle.tinted,
                  size: AdaptiveButtonSize.small,
                  busy: _restarting,
                  enabled: !_restarting,
                  onPressed: () => unawaited(_restartDaemon()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChannelPill extends StatelessWidget {
  const _ChannelPill({
    required this.label,
    required this.active,
    required this.color,
  });

  final String label;
  final bool active;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final telemetry = LuciTelemetryColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: active ? color.withValues(alpha: 0.16) : telemetry.subtleFill,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: active ? color.withValues(alpha: 0.55) : telemetry.cardBorder,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active ? color : scheme.outlineVariant,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$label: ${active ? '1' : '0'}',
            style: LuciTextStyles.tabularValue(
              context,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: active ? color : scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
