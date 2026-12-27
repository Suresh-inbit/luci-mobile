import 'package:flutter/foundation.dart';
import 'package:luci_mobile/utils/uci_values.dart';
import 'package:luci_mobile/utils/wifi_utils.dart';

/// Authentication outcome reported by `luci.cc-auth`.
enum CcAuthState {
  ok,
  loginFailed,
  error,
  idle,
  never,
  unknown;

  static CcAuthState fromRaw(Object? raw) =>
      switch (raw?.toString().toLowerCase()) {
        'ok' => CcAuthState.ok,
        'login_failed' => CcAuthState.loginFailed,
        'error' => CcAuthState.error,
        'idle' => CcAuthState.idle,
        'never' => CcAuthState.never,
        _ => CcAuthState.unknown,
      };

  String get wireValue => switch (this) {
    CcAuthState.ok => 'ok',
    CcAuthState.loginFailed => 'login_failed',
    CcAuthState.error => 'error',
    CcAuthState.idle => 'idle',
    CcAuthState.never => 'never',
    CcAuthState.unknown => 'unknown',
  };
}

/// Netaccess approval duration option stored in `cc_auth.main.duration`.
enum CcAuthDuration {
  hour,
  day,
  month;

  static CcAuthDuration fromRaw(Object? raw) =>
      switch (raw?.toString().toLowerCase()) {
        'hour' => CcAuthDuration.hour,
        'day' => CcAuthDuration.day,
        'month' => CcAuthDuration.month,
        _ => CcAuthDuration.month,
      };
}

/// Response snapshot from `luci.cc-auth.status` and `luci.cc-auth.run`.
@immutable
class CcAuthStatus {
  const CcAuthStatus({
    required this.status,
    required this.rawStatus,
    required this.ip,
    required this.duration,
    required this.message,
    required this.updatedAt,
    required this.enabled,
    required this.service,
  });

  final CcAuthState status;
  final String rawStatus;
  final String ip;
  final CcAuthDuration duration;
  final String message;
  final String updatedAt;
  final bool enabled;
  final String service;

  bool get isLoginFailed => status == CcAuthState.loginFailed;

  bool get isRunning => service == 'running';

  factory CcAuthStatus.fromJson(Map<String, dynamic> json) {
    final rawStatus = (json['status']?.toString() ?? 'unknown').toLowerCase();
    final enabledRaw = json['enabled'];
    final enabled =
        enabledRaw == true ||
        enabledRaw == 1 ||
        enabledRaw?.toString() == '1' ||
        enabledRaw?.toString().toLowerCase() == 'true';

    return CcAuthStatus(
      status: CcAuthState.fromRaw(rawStatus),
      rawStatus: rawStatus,
      ip: json['ip']?.toString() ?? '',
      duration: CcAuthDuration.fromRaw(json['duration']),
      message: json['message']?.toString() ?? '',
      updatedAt: json['updated_at']?.toString() ?? '',
      enabled: enabled,
      service: (json['service']?.toString() ?? 'inactive').toLowerCase(),
    );
  }

  Map<String, dynamic> toJson() => {
    'status': status == CcAuthState.unknown ? rawStatus : status.wireValue,
    'ip': ip,
    'duration': duration.name,
    'message': message,
    'updated_at': updatedAt,
    'enabled': enabled,
    'service': service,
  };

  CcAuthStatus copyWith({
    CcAuthState? status,
    String? rawStatus,
    String? ip,
    CcAuthDuration? duration,
    String? message,
    String? updatedAt,
    bool? enabled,
    String? service,
  }) {
    return CcAuthStatus(
      status: status ?? this.status,
      rawStatus: rawStatus ?? this.rawStatus,
      ip: ip ?? this.ip,
      duration: duration ?? this.duration,
      message: message ?? this.message,
      updatedAt: updatedAt ?? this.updatedAt,
      enabled: enabled ?? this.enabled,
      service: service ?? this.service,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CcAuthStatus &&
          other.status == status &&
          other.rawStatus == rawStatus &&
          other.ip == ip &&
          other.duration == duration &&
          other.message == message &&
          other.updatedAt == updatedAt &&
          other.enabled == enabled &&
          other.service == service;

  @override
  int get hashCode => Object.hash(
    status,
    rawStatus,
    ip,
    duration,
    message,
    updatedAt,
    enabled,
    service,
  );
}

/// UCI configuration stored at `cc_auth.main` (type `cc_auth`).
@immutable
class CcAuthConfig {
  const CcAuthConfig({
    this.enabled = false,
    this.username = '',
    this.password = '',
    this.duration = CcAuthDuration.month,
    this.intervalSeconds = defaultIntervalSeconds,
  });

  static const int minIntervalSeconds = 60;
  static const int defaultIntervalSeconds = 82800; // 23h for daily renewal

  final bool enabled;
  final String username;
  final String password;
  final CcAuthDuration duration;
  final int intervalSeconds;

  factory CcAuthConfig.fromUci(dynamic raw) {
    final values = raw is List
        ? uciValuesOf(raw, config: 'cc_auth')
        : uciSectionsOf(raw, config: 'cc_auth');
    Map? section;
    if (values['main'] is Map) {
      section = values['main'] as Map;
    } else {
      final matches = uciSections(values, 'cc_auth');
      if (matches.isNotEmpty) section = matches.first.value;
    }
    if (section == null) {
      return const CcAuthConfig();
    }
    final parsedInterval =
        int.tryParse(uciString(section['interval']).trim()) ??
        defaultIntervalSeconds;
    return CcAuthConfig(
      enabled: uciBool(section['enabled']),
      username: uciString(section['username']),
      password: uciString(section['password']),
      duration: CcAuthDuration.fromRaw(uciString(section['duration'])),
      intervalSeconds: parsedInterval < minIntervalSeconds
          ? minIntervalSeconds
          : parsedInterval,
    );
  }

  Map<String, Object> toUciValues() => {
    'enabled': enabled ? '1' : '0',
    'username': username,
    'password': password,
    'duration': duration.name,
    'interval': intervalSeconds.toString(),
  };

  CcAuthConfig copyWith({
    bool? enabled,
    String? username,
    String? password,
    CcAuthDuration? duration,
    int? intervalSeconds,
  }) {
    return CcAuthConfig(
      enabled: enabled ?? this.enabled,
      username: username ?? this.username,
      password: password ?? this.password,
      duration: duration ?? this.duration,
      intervalSeconds: intervalSeconds ?? this.intervalSeconds,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CcAuthConfig &&
          other.enabled == enabled &&
          other.username == username &&
          other.password == password &&
          other.duration == duration &&
          other.intervalSeconds == intervalSeconds;

  @override
  int get hashCode =>
      Object.hash(enabled, username, password, duration, intervalSeconds);
}
