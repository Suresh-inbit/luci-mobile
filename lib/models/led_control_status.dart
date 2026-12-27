import 'package:flutter/foundation.dart';

/// Operating mode of the JioRouter AX6000 RGB status LEDs (`luci.led-ctl`).
enum LedMode {
  auto,
  off,
  unknown;

  static LedMode fromRaw(Object? raw) => switch (raw?.toString().toLowerCase()) {
    'auto' => LedMode.auto,
    'off' => LedMode.off,
    _ => LedMode.unknown,
  };
}

/// Resolved RGB status color reported by `luci.led-ctl`.
enum LedColorState {
  green,
  blue,
  red,
  off,
  unknown;

  static LedColorState fromRaw(Object? raw) =>
      switch (raw?.toString().toLowerCase()) {
        'green' => LedColorState.green,
        'blue' => LedColorState.blue,
        'red' => LedColorState.red,
        'off' => LedColorState.off,
        _ => LedColorState.unknown,
      };
}

/// Response snapshot from `luci.led-ctl.status` and `luci.led-ctl.set`.
@immutable
class LedControlStatus {
  const LedControlStatus({
    required this.mode,
    required this.state,
    required this.red,
    required this.green,
    required this.blue,
    required this.service,
  });

  final LedMode mode;
  final LedColorState state;
  final bool red;
  final bool green;
  final bool blue;
  final String service;

  bool get isStealthOff => mode == LedMode.off || state == LedColorState.off;

  bool get isServiceRunning => service == 'running';

  factory LedControlStatus.fromJson(Map<String, dynamic> json) {
    final error = json['error'];
    if (error != null && error.toString().isNotEmpty) {
      throw FormatException(error.toString());
    }
    bool parseChannel(Object? v) => v == true || v == 1 || v?.toString() == '1';
    return LedControlStatus(
      mode: LedMode.fromRaw(json['mode']),
      state: LedColorState.fromRaw(json['state']),
      red: parseChannel(json['red']),
      green: parseChannel(json['green']),
      blue: parseChannel(json['blue']),
      service: (json['service']?.toString() ?? 'unknown').toLowerCase(),
    );
  }

  Map<String, dynamic> toJson() => {
    'mode': mode.name,
    'state': state.name,
    'red': red ? 1 : 0,
    'green': green ? 1 : 0,
    'blue': blue ? 1 : 0,
    'service': service,
  };

  LedControlStatus copyWith({
    LedMode? mode,
    LedColorState? state,
    bool? red,
    bool? green,
    bool? blue,
    String? service,
  }) {
    return LedControlStatus(
      mode: mode ?? this.mode,
      state: state ?? this.state,
      red: red ?? this.red,
      green: green ?? this.green,
      blue: blue ?? this.blue,
      service: service ?? this.service,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LedControlStatus &&
          other.mode == mode &&
          other.state == state &&
          other.red == red &&
          other.green == green &&
          other.blue == blue &&
          other.service == service;

  @override
  int get hashCode => Object.hash(mode, state, red, green, blue, service);

  @override
  String toString() =>
      'LedControlStatus(mode: ${mode.name}, state: ${state.name}, '
      'rgb: [${red ? 1 : 0},${green ? 1 : 0},${blue ? 1 : 0}], '
      'service: $service)';
}
