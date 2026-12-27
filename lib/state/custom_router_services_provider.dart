import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luci_mobile/models/cc_auth_models.dart';
import 'package:luci_mobile/models/led_control_status.dart';
import 'package:luci_mobile/services/api_service.dart';
import 'package:luci_mobile/services/custom_router_services.dart';
import 'package:luci_mobile/state/app_state_provider.dart';

/// Combined live status and editable UCI config for IITM Netaccess CC-Auth.
@immutable
class CcAuthSnapshot {
  const CcAuthSnapshot({required this.status, this.config});

  final CcAuthStatus status;
  final CcAuthConfig? config;

  CcAuthSnapshot copyWith({CcAuthStatus? status, CcAuthConfig? config}) {
    return CcAuthSnapshot(
      status: status ?? this.status,
      config: config ?? this.config,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CcAuthSnapshot &&
          other.status == status &&
          other.config == config;

  @override
  int get hashCode => Object.hash(status, config);
}

final ledControlServiceProvider = Provider<LedControlService>(
  (_) => const LedControlService(),
);

final ccAuthServiceProvider = Provider<CcAuthService>(
  (_) => const CcAuthService(),
);

/// Delay before polling `luci.led-ctl.status` after turning auto mode on so
/// `wan-led` finishes probing internet reachability and resolves green/blue/red.
final ledControlPollDelayProvider = Provider<Duration>(
  (_) => const Duration(milliseconds: 2500),
);

/// True while waiting on the ~2.5s post-`on` follow-up poll for `luci.led-ctl`.
class LedControlResolvingNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setResolving(bool value) => state = value;
}

final ledControlResolvingProvider =
    NotifierProvider<LedControlResolvingNotifier, bool>(
      LedControlResolvingNotifier.new,
    );

/// State provider for `luci.led-ctl`.
///
/// Resolves to `null` when no router session is active or when the router does
/// not have `luci.led-ctl` installed.
class LedControlNotifier extends AsyncNotifier<LedControlStatus?> {
  Timer? _pollTimer;

  @override
  Future<LedControlStatus?> build() async {
    ref.onDispose(_cancelPoll);
    final session = ref.watch(sessionProvider);
    final api = ref.watch(apiServiceProvider);
    if (session == null || api == null) return null;

    try {
      return await ref.read(ledControlServiceProvider).fetchStatus(api, session);
    } on RpcException catch (e) {
      if (e.isUnavailable) return null;
      rethrow;
    }
  }

  void _cancelPoll() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<void> refresh() async {
    final session = ref.read(sessionProvider);
    final api = ref.read(apiServiceProvider);
    if (session == null || api == null) {
      state = const AsyncData(null);
      return;
    }
    _cancelPoll();
    ref.read(ledControlResolvingProvider.notifier).setResolving(false);
    try {
      final status = await ref
          .read(ledControlServiceProvider)
          .fetchStatus(api, session);
      if (!ref.mounted) return;
      state = AsyncData(status);
    } on RpcException catch (e) {
      if (!ref.mounted) return;
      if (e.isUnavailable) {
        state = const AsyncData(null);
      } else {
        state = AsyncError(e, StackTrace.current);
      }
    } catch (e, stack) {
      if (!ref.mounted) return;
      state = AsyncError(e, stack);
    }
  }

  /// Sends `"on"`, `"off"`, or `"toggle"` to `luci.led-ctl.set` and schedules a
  /// follow-up poll when switching into `auto` mode so the resolved color updates.
  Future<LedControlStatus?> setAction(String action) async {
    final session = ref.read(sessionProvider);
    final api = ref.read(apiServiceProvider);
    if (session == null || api == null) return null;

    _cancelPoll();
    final updated = await ref
        .read(ledControlServiceProvider)
        .setAction(api, session, action);
    if (!ref.mounted) return updated;
    state = AsyncData(updated);

    final shouldResolve =
        action == 'on' || (action == 'toggle' && updated.mode == LedMode.auto);
    if (shouldResolve) {
      final delay = ref.read(ledControlPollDelayProvider);
      ref.read(ledControlResolvingProvider.notifier).setResolving(true);
      _pollTimer = Timer(delay, () {
        unawaited(_pollResolvedStatus());
      });
    } else {
      ref.read(ledControlResolvingProvider.notifier).setResolving(false);
    }
    return updated;
  }

  Future<void> _pollResolvedStatus() async {
    final session = ref.read(sessionProvider);
    final api = ref.read(apiServiceProvider);
    if (session == null || api == null || !ref.mounted) return;
    try {
      final latest = await ref
          .read(ledControlServiceProvider)
          .fetchStatus(api, session);
      if (!ref.mounted) return;
      state = AsyncData(latest);
    } catch (_) {
      // Keep the immediate status returned by `set` if follow-up poll fails.
    } finally {
      if (ref.mounted) {
        ref.read(ledControlResolvingProvider.notifier).setResolving(false);
      }
    }
  }

  Future<void> restartDaemon() async {
    final session = ref.read(sessionProvider);
    final api = ref.read(apiServiceProvider);
    if (session == null || api == null) return;
    await ref.read(ledControlServiceProvider).restartService(api, session);
    if (!ref.mounted) return;
    await refresh();
  }
}

final ledControlProvider =
    AsyncNotifierProvider<LedControlNotifier, LedControlStatus?>(
      LedControlNotifier.new,
    );

/// State provider for `luci.cc-auth` + `cc_auth` UCI configuration.
///
/// Resolves to `null` when no router session is active or when the router does
/// not have `luci.cc-auth` installed.
class CcAuthNotifier extends AsyncNotifier<CcAuthSnapshot?> {
  @override
  Future<CcAuthSnapshot?> build() async {
    final session = ref.watch(sessionProvider);
    final api = ref.watch(apiServiceProvider);
    if (session == null || api == null) return null;

    final service = ref.read(ccAuthServiceProvider);
    try {
      final status = await service.fetchStatus(api, session);
      CcAuthConfig? config;
      try {
        config = await service.fetchConfig(api, session);
      } catch (_) {
        // Keep status readable even if UCI read is denied or missing.
      }
      return CcAuthSnapshot(status: status, config: config);
    } on RpcException catch (e) {
      if (e.isUnavailable) return null;
      rethrow;
    }
  }

  Future<void> refresh() async {
    final session = ref.read(sessionProvider);
    final api = ref.read(apiServiceProvider);
    if (session == null || api == null) {
      state = const AsyncData(null);
      return;
    }
    final service = ref.read(ccAuthServiceProvider);
    try {
      final status = await service.fetchStatus(api, session);
      CcAuthConfig? config = state.asData?.value?.config;
      try {
        config = await service.fetchConfig(api, session);
      } catch (_) {}
      if (!ref.mounted) return;
      state = AsyncData(CcAuthSnapshot(status: status, config: config));
    } on RpcException catch (e) {
      if (!ref.mounted) return;
      if (e.isUnavailable) {
        state = const AsyncData(null);
      } else {
        state = AsyncError(e, StackTrace.current);
      }
    } catch (e, stack) {
      if (!ref.mounted) return;
      state = AsyncError(e, stack);
    }
  }

  Future<CcAuthStatus?> runNow() async {
    final session = ref.read(sessionProvider);
    final api = ref.read(apiServiceProvider);
    if (session == null || api == null) return null;

    final updated = await ref
        .read(ccAuthServiceProvider)
        .runOnce(api, session);
    if (!ref.mounted) return updated;
    final currentConfig = state.asData?.value?.config;
    state = AsyncData(CcAuthSnapshot(status: updated, config: currentConfig));
    return updated;
  }

  Future<void> saveConfig(CcAuthConfig config) async {
    final session = ref.read(sessionProvider);
    final api = ref.read(apiServiceProvider);
    if (session == null || api == null) return;

    await ref.read(ccAuthServiceProvider).saveConfig(api, session, config);
    if (!ref.mounted) return;
    await refresh();
  }

  Future<void> restartDaemon() async {
    final session = ref.read(sessionProvider);
    final api = ref.read(apiServiceProvider);
    if (session == null || api == null) return;

    await ref.read(ccAuthServiceProvider).restartService(api, session);
    if (!ref.mounted) return;
    await refresh();
  }
}

final ccAuthProvider =
    AsyncNotifierProvider<CcAuthNotifier, CcAuthSnapshot?>(
      CcAuthNotifier.new,
    );
