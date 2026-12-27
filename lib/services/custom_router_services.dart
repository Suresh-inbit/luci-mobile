import 'package:luci_mobile/models/cc_auth_models.dart';
import 'package:luci_mobile/models/led_control_status.dart';
import 'package:luci_mobile/services/api_service.dart';
import 'package:luci_mobile/services/interfaces/api_service_interface.dart';
import 'package:luci_mobile/state/router_session.dart';

Map<String, dynamic> _extractMapResult(
  dynamic result, {
  required String object,
  required String method,
}) {
  final valid = validateRpcResult(result, object: object, method: method);
  final data = valid.length > 1 ? valid[1] : null;
  if (data is Map<String, dynamic>) return data;
  if (data is Map) return Map<String, dynamic>.from(data);
  throw RpcException(
    object: object,
    method: method,
    detail: 'expected object response',
  );
}

/// Client for the router's `luci.led-ctl` rpcd object and `wan-led` daemon.
class LedControlService {
  const LedControlService();

  static const String objectName = 'luci.led-ctl';
  static const String serviceName = 'wan-led';

  Future<LedControlStatus> fetchStatus(
    IApiService api,
    RouterSession session,
  ) async {
    final result = await api.call(
      session.ipAddress,
      session.sysauth,
      session.useHttps,
      object: objectName,
      method: 'status',
      params: const {},
    );
    final map = _extractMapResult(result, object: objectName, method: 'status');
    return LedControlStatus.fromJson(map);
  }

  /// Sets LED mode via `action`: `"on"`, `"off"`, or `"toggle"`.
  Future<LedControlStatus> setAction(
    IApiService api,
    RouterSession session,
    String action,
  ) async {
    final result = await api.call(
      session.ipAddress,
      session.sysauth,
      session.useHttps,
      object: objectName,
      method: 'set',
      params: {'action': action},
    );
    final map = _extractMapResult(result, object: objectName, method: 'set');
    return LedControlStatus.fromJson(map);
  }

  Future<bool> restartService(IApiService api, RouterSession session) {
    return api.rcInit(
      session.ipAddress,
      session.sysauth,
      session.useHttps,
      name: serviceName,
      action: 'restart',
    );
  }
}

/// Client for the router's `luci.cc-auth` rpcd object, `cc_auth` UCI config,
/// and `cc-auth` procd daemon.
class CcAuthService {
  const CcAuthService();

  static const String objectName = 'luci.cc-auth';
  static const String uciConfigName = 'cc_auth';
  static const String uciSectionName = 'main';
  static const String serviceName = 'cc-auth';

  Future<CcAuthStatus> fetchStatus(
    IApiService api,
    RouterSession session,
  ) async {
    final result = await api.call(
      session.ipAddress,
      session.sysauth,
      session.useHttps,
      object: objectName,
      method: 'status',
      params: const {},
    );
    final map = _extractMapResult(result, object: objectName, method: 'status');
    return CcAuthStatus.fromJson(map);
  }

  /// Runs a synchronous one-shot login (`cc-auth once`) on the router.
  ///
  /// Uses a 30s receive timeout on [RealApiService] because negotiating with
  /// `https://cc.iitm.ac.in` can exceed the default 15s RPC timeout.
  Future<CcAuthStatus> runOnce(
    IApiService api,
    RouterSession session,
  ) async {
    final dynamic result;
    if (api is RealApiService) {
      result = await api.call(
        session.ipAddress,
        session.sysauth,
        session.useHttps,
        object: objectName,
        method: 'run',
        params: const {},
        receiveTimeout: const Duration(seconds: 30),
      );
    } else {
      result = await api.call(
        session.ipAddress,
        session.sysauth,
        session.useHttps,
        object: objectName,
        method: 'run',
        params: const {},
      );
    }
    final map = _extractMapResult(result, object: objectName, method: 'run');
    return CcAuthStatus.fromJson(map);
  }

  Future<CcAuthConfig> fetchConfig(
    IApiService api,
    RouterSession session,
  ) async {
    final result = await api.uciGetAll(
      session.ipAddress,
      session.sysauth,
      session.useHttps,
      config: uciConfigName,
    );
    final valid = validateRpcResult(result, object: 'uci', method: 'get');
    return CcAuthConfig.fromUci(valid);
  }

  /// Writes `cc_auth.main` and commits `cc_auth`, triggering procd's reload.
  Future<void> saveConfig(
    IApiService api,
    RouterSession session,
    CcAuthConfig config,
  ) async {
    final setResult = await api.uciSet(
      session.ipAddress,
      session.sysauth,
      session.useHttps,
      config: uciConfigName,
      section: uciSectionName,
      values: config.toUciValues(),
    );
    validateRpcResult(setResult, object: 'uci', method: 'set');

    final commitResult = await api.uciCommit(
      session.ipAddress,
      session.sysauth,
      session.useHttps,
      config: uciConfigName,
    );
    validateRpcResult(commitResult, object: 'uci', method: 'commit');
  }

  Future<bool> restartService(IApiService api, RouterSession session) {
    return api.rcInit(
      session.ipAddress,
      session.sysauth,
      session.useHttps,
      name: serviceName,
      action: 'restart',
    );
  }
}
