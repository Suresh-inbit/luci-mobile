import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luci_mobile/design/luci_design_system.dart';
import 'package:luci_mobile/l10n/failure_text.dart';
import 'package:luci_mobile/l10n/luci_localizations.dart';
import 'package:luci_mobile/models/cc_auth_models.dart';
import 'package:luci_mobile/models/custom_luci_page.dart';
import 'package:luci_mobile/screens/luci_web_view_screen.dart';
import 'package:luci_mobile/services/haptics.dart';
import 'package:luci_mobile/state/custom_router_services_provider.dart';
import 'package:luci_mobile/widgets/luci_app_bar.dart';
import 'package:luci_mobile/widgets/platform_ui/platform_ui.dart';
import 'package:luci_mobile/widgets/platform_ui/vocabulary.dart';

/// Native Bento control screen for the router's `luci.cc-auth` rpcd service
/// (IITM Netaccess auto-authentication and UCI `cc_auth.main` configuration).
class CcAuthScreen extends ConsumerStatefulWidget {
  const CcAuthScreen({super.key});

  @override
  ConsumerState<CcAuthScreen> createState() => _CcAuthScreenState();
}

class _CcAuthScreenState extends ConsumerState<CcAuthScreen> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _intervalController = TextEditingController();

  bool _enabled = true;
  CcAuthDuration _duration = CcAuthDuration.month;
  bool _obscurePassword = true;
  bool _runningNow = false;
  bool _saving = false;
  bool _restarting = false;
  String? _intervalError;
  CcAuthConfig? _seededConfig;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _intervalController.dispose();
    super.dispose();
  }

  void _seedConfig(CcAuthConfig config) {
    if (_seededConfig == config) return;
    _seededConfig = config;
    _enabled = config.enabled;
    _duration = config.duration;
    _usernameController.text = config.username;
    _passwordController.text = config.password;
    _intervalController.text = config.intervalSeconds.toString();
    _intervalError = null;
  }

  void _openWebFallback() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LuciWebViewScreen(page: CustomLuciPage.defaults[1]),
      ),
    );
  }

  Future<void> _authenticateNow() async {
    if (_runningNow) return;
    setState(() => _runningNow = true);
    unawaited(AppHaptics.selectionClick());
    try {
      final result = await ref.read(ccAuthProvider.notifier).runNow();
      if (!mounted) return;
      AdaptiveSnackBar.show(
        context,
        message: result?.message.isNotEmpty == true
            ? result!.message
            : context.l10n.ccAuthRunComplete,
        type: result?.status == CcAuthState.ok
            ? AdaptiveSnackBarType.success
            : AdaptiveSnackBarType.warning,
      );
    } catch (e) {
      if (!mounted) return;
      AdaptiveSnackBar.show(
        context,
        message: apiErrorText(context, e),
        type: AdaptiveSnackBarType.error,
      );
    } finally {
      if (mounted) setState(() => _runningNow = false);
    }
  }

  Future<void> _restartDaemon() async {
    if (_restarting) return;
    setState(() => _restarting = true);
    try {
      await ref.read(ccAuthProvider.notifier).restartDaemon();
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

  Future<void> _saveConfig() async {
    if (_saving) return;
    final parsedInterval = int.tryParse(_intervalController.text.trim());
    if (parsedInterval == null ||
        parsedInterval < CcAuthConfig.minIntervalSeconds) {
      setState(() => _intervalError = context.l10n.ccAuthIntervalInvalid);
      return;
    }

    setState(() {
      _saving = true;
      _intervalError = null;
    });
    final config = CcAuthConfig(
      enabled: _enabled,
      username: _usernameController.text.trim(),
      password: _passwordController.text,
      duration: _duration,
      intervalSeconds: parsedInterval,
    );
    try {
      await ref.read(ccAuthProvider.notifier).saveConfig(config);
      _seededConfig = config;
      if (!mounted) return;
      AdaptiveSnackBar.show(
        context,
        message: context.l10n.ccAuthSaved,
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
      if (mounted) setState(() => _saving = false);
    }
  }

  ({String label, Color color}) _statusBadge(
    BuildContext context,
    CcAuthStatus status,
  ) {
    final l10n = context.l10n;
    final telemetry = LuciTelemetryColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return switch (status.status) {
      CcAuthState.ok => (label: l10n.ccAuthStatusOk, color: telemetry.healthy),
      CcAuthState.loginFailed => (
        label: l10n.ccAuthStatusLoginFailed,
        color: telemetry.critical,
      ),
      CcAuthState.error => (
        label: l10n.ccAuthStatusError,
        color: telemetry.warning,
      ),
      CcAuthState.idle => (
        label: l10n.ccAuthStatusIdle,
        color: scheme.onSurfaceVariant,
      ),
      CcAuthState.never => (
        label: l10n.ccAuthStatusNever,
        color: scheme.onSurfaceVariant,
      ),
      CcAuthState.unknown => (
        label: status.rawStatus,
        color: scheme.onSurfaceVariant,
      ),
    };
  }

  String _durationLabel(BuildContext context, CcAuthDuration duration) {
    final l10n = context.l10n;
    return switch (duration) {
      CcAuthDuration.hour => l10n.ccAuthDurationHour,
      CcAuthDuration.day => l10n.ccAuthDurationDay,
      CcAuthDuration.month => l10n.ccAuthDurationMonth,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final asyncSnapshot = ref.watch(ccAuthProvider);
    final grouped = PlatformUiCapabilities.isIOS
        ? CupertinoColors.systemGroupedBackground.resolveFrom(context)
        : null;

    return Scaffold(
      backgroundColor: grouped,
      appBar: LuciAppBar(
        title: l10n.ccAuthTitle,
        showBack: true,
        backgroundColor: grouped?.withValues(alpha: 0.94),
        actions: [
          LuciAppBarAction(
            sfSymbol: 'arrow.clockwise',
            materialIcon: Icons.refresh_rounded,
            tooltip: l10n.retry,
            onPressed: () =>
                unawaited(ref.read(ccAuthProvider.notifier).refresh()),
          ),
          LuciAppBarAction(
            sfSymbol: 'globe',
            materialIcon: Icons.language_rounded,
            tooltip: l10n.openInLuciWeb,
            onPressed: _openWebFallback,
          ),
        ],
      ),
      body: asyncSnapshot.when(
        loading: () => const Center(child: AdaptiveProgressIndicator()),
        error: (error, _) => LuciErrorDisplay(
          title: l10n.ccAuthTitle,
          message: apiErrorText(context, error),
          actionLabel: l10n.retry,
          onAction: () =>
              unawaited(ref.read(ccAuthProvider.notifier).refresh()),
          icon: Icons.shield_outlined,
        ),
        data: (snapshot) {
          if (snapshot == null) {
            return LuciEmptyState(
              title: l10n.ccAuthTitle,
              message: l10n.ccAuthUnavailable,
              icon: Icons.shield_outlined,
              actionLabel: l10n.openInLuciWeb,
              onAction: _openWebFallback,
            );
          }
          if (snapshot.config != null) {
            _seedConfig(snapshot.config!);
          }
          return _buildBody(context, snapshot);
        },
      ),
    );
  }

  Widget _buildBody(BuildContext context, CcAuthSnapshot snapshot) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final telemetry = LuciTelemetryColors.of(context);
    final status = snapshot.status;
    final badge = _statusBadge(context, status);

    return AdaptiveRefreshIndicator(
      onRefresh: () => ref.read(ccAuthProvider.notifier).refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(LuciSpacing.md),
        children: [
          Container(
            decoration: LuciCardStyles.heroDecoration(context),
            padding: const EdgeInsets.all(LuciSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: LuciSpacing.sm,
                  runSpacing: LuciSpacing.xs,
                  children: [
                    _PillBadge(
                      dotColor: badge.color,
                      label: badge.label,
                      background: badge.color.withValues(alpha: 0.14),
                      foreground: badge.color,
                    ),
                    _PillBadge(
                      dotColor: status.isRunning
                          ? telemetry.healthy
                          : telemetry.warning,
                      label: status.isRunning
                          ? l10n.serviceRunningLabel
                          : l10n.serviceInactiveLabel,
                      background: telemetry.subtleFill,
                      foreground: scheme.onSurfaceVariant,
                    ),
                  ],
                ),
                if (status.isLoginFailed) ...[
                  const SizedBox(height: LuciSpacing.md),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: telemetry.critical.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: telemetry.critical.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: telemetry.critical,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.ccAuthLockoutWarning,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: scheme.onSurface,
                                  fontWeight: FontWeight.w500,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: LuciSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: _MetricBox(
                        label: l10n.ccAuthApprovedIp,
                        value: status.ip.isNotEmpty ? status.ip : '—',
                      ),
                    ),
                    const SizedBox(width: LuciSpacing.sm),
                    Expanded(
                      child: _MetricBox(
                        label: l10n.ccAuthDuration,
                        value: _durationLabel(context, status.duration),
                      ),
                    ),
                  ],
                ),
                if (status.message.isNotEmpty) ...[
                  const SizedBox(height: LuciSpacing.sm),
                  Text(
                    status.message,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                ],
                if (status.updatedAt.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${l10n.ccAuthUpdatedAt}: ${status.updatedAt}',
                    style: LuciTextStyles.tabularValue(
                      context,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: LuciSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: AdaptiveButton(
                        label: l10n.ccAuthAuthenticateNow,
                        materialIcon: Icons.verified_user_rounded,
                        sfSymbol: const SFSymbol('checkmark.shield.fill'),
                        busy: _runningNow,
                        enabled: !_runningNow,
                        onPressed: () => unawaited(_authenticateNow()),
                      ),
                    ),
                    const SizedBox(width: LuciSpacing.sm),
                    AdaptiveButton(
                      label: l10n.restartDaemon,
                      style: AdaptiveButtonStyle.tinted,
                      busy: _restarting,
                      enabled: !_restarting,
                      onPressed: () => unawaited(_restartDaemon()),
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
                Text(
                  l10n.ccAuthSettingsTitle,
                  style: LuciTextStyles.cardTitle(context),
                ),
                const SizedBox(height: LuciSpacing.xs),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.ccAuthEnabled,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    AdaptiveSwitch(
                      value: _enabled,
                      onChanged: (v) => setState(() => _enabled = v),
                    ),
                  ],
                ),
                const SizedBox(height: LuciSpacing.sm),
                AdaptiveTextField(
                  controller: _usernameController,
                  placeholder: l10n.addonUsername,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(labelText: l10n.addonUsername),
                ),
                const SizedBox(height: LuciSpacing.sm),
                AdaptiveTextField(
                  controller: _passwordController,
                  placeholder: l10n.addonPassword,
                  obscureText: _obscurePassword,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: l10n.addonPassword,
                    suffixIcon: AdaptiveButton.icon(
                      icon: _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      style: AdaptiveButtonStyle.plain,
                      iconColor: scheme.onSurfaceVariant,
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                ),
                const SizedBox(height: LuciSpacing.md),
                Text(
                  l10n.ccAuthDuration,
                  style: LuciTextStyles.detailLabel(context),
                ),
                const SizedBox(height: LuciSpacing.xs),
                Wrap(
                  spacing: LuciSpacing.xs,
                  children: [
                    for (final d in CcAuthDuration.values)
                      AdaptiveChip.choice(
                        label: Text(_durationLabel(context, d)),
                        selected: _duration == d,
                        onSelected: (_) => setState(() => _duration = d),
                      ),
                  ],
                ),
                const SizedBox(height: LuciSpacing.md),
                AdaptiveTextField(
                  controller: _intervalController,
                  keyboardType: TextInputType.number,
                  placeholder: '82800',
                  decoration: InputDecoration(
                    labelText: l10n.ccAuthIntervalSeconds,
                    errorText: _intervalError,
                  ),
                  onChanged: (_) {
                    if (_intervalError != null) {
                      setState(() => _intervalError = null);
                    }
                  },
                ),
                const SizedBox(height: LuciSpacing.xs),
                Wrap(
                  spacing: LuciSpacing.xs,
                  children: [
                    AdaptiveChip.action(
                      label: const Text('1h · 3000s'),
                      onPressed: () => setState(() {
                        _intervalController.text = '3000';
                        _intervalError = null;
                      }),
                    ),
                    AdaptiveChip.action(
                      label: const Text('1d · 82800s'),
                      onPressed: () => setState(() {
                        _intervalController.text = '82800';
                        _intervalError = null;
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: LuciSpacing.md),
                AdaptiveButton(
                  label: l10n.ccAuthSaveReload,
                  materialIcon: Icons.save_rounded,
                  sfSymbol: const SFSymbol('checkmark.circle.fill'),
                  busy: _saving,
                  enabled: !_saving,
                  onPressed: () => unawaited(_saveConfig()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PillBadge extends StatelessWidget {
  const _PillBadge({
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
              shape: BoxShape.circle,
              color: dotColor,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricBox extends StatelessWidget {
  const _MetricBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final telemetry = LuciTelemetryColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: telemetry.subtleFill,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: telemetry.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: LuciTextStyles.tabularValue(
                context,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
