import 'package:flutter/foundation.dart';

/// Groups custom LuCI web pages in the app's UI.
enum CustomLuciCategory {
  system,
  services,
  network,
  other;

  static CustomLuciCategory fromName(String? value) =>
      CustomLuciCategory.values.firstWhere(
        (c) => c.name == value,
        orElse: () => CustomLuciCategory.other,
      );
}

/// A saved LuCI web page that opens inside the authenticated in-app WebView.
@immutable
class CustomLuciPage {
  const CustomLuciPage({
    required this.id,
    required this.title,
    this.subtitle = '',
    required this.path,
    this.category = CustomLuciCategory.other,
    this.iconKey = 'web',
    this.builtIn = false,
  });

  final String id;
  final String title;
  final String subtitle;
  final String path;
  final CustomLuciCategory category;
  final String iconKey;
  final bool builtIn;

  /// Supported icon keys for serializing page icons without importing UI libs.
  static const List<String> availableIconKeys = [
    'lightbulb',
    'shield',
    'tune',
    'router',
    'dns',
    'speed',
    'terminal',
    'security',
    'wifi',
    'web',
  ];

  /// Built-in custom LuCI pages shipped out of the box.
  static const List<CustomLuciPage> defaults = [
    CustomLuciPage(
      id: 'builtin_led_ctl',
      title: 'LED Control',
      subtitle: 'Control router LEDs and indicator profiles',
      path: '/cgi-bin/luci/admin/system/led-ctl',
      category: CustomLuciCategory.system,
      iconKey: 'lightbulb',
      builtIn: true,
    ),
    CustomLuciPage(
      id: 'builtin_cc_auth',
      title: 'CC-Auth',
      subtitle: 'Manage CC-Auth authentication service',
      path: '/cgi-bin/luci/admin/services/cc-auth',
      category: CustomLuciCategory.services,
      iconKey: 'shield',
      builtIn: true,
    ),
  ];

  CustomLuciPage copyWith({
    String? id,
    String? title,
    String? subtitle,
    String? path,
    CustomLuciCategory? category,
    String? iconKey,
    bool? builtIn,
  }) {
    return CustomLuciPage(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      path: path ?? this.path,
      category: category ?? this.category,
      iconKey: iconKey ?? this.iconKey,
      builtIn: builtIn ?? this.builtIn,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'subtitle': subtitle,
    'path': normalizeLuciPath(path),
    'category': category.name,
    'iconKey': iconKey,
    'builtIn': builtIn,
  };

  factory CustomLuciPage.fromJson(Map<String, dynamic> json) {
    return CustomLuciPage(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      subtitle: (json['subtitle'] as String?) ?? '',
      path: normalizeLuciPath((json['path'] as String?) ?? ''),
      category: CustomLuciCategory.fromName(json['category'] as String?),
      iconKey: (json['iconKey'] as String?) ?? 'web',
      builtIn: (json['builtIn'] as bool?) ?? false,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CustomLuciPage &&
          other.id == id &&
          other.title == title &&
          other.subtitle == subtitle &&
          other.path == path &&
          other.category == category &&
          other.iconKey == iconKey &&
          other.builtIn == builtIn;

  @override
  int get hashCode =>
      Object.hash(id, title, subtitle, path, category, iconKey, builtIn);

  @override
  String toString() =>
      'CustomLuciPage(id: $id, title: $title, path: $path, '
      'category: ${category.name}, builtIn: $builtIn)';
}

/// Normalizes a user-supplied LuCI path into a canonical `/cgi-bin/luci/...`
/// path without scheme or host.
String normalizeLuciPath(String raw) {
  var value = raw.trim();
  if (value.isEmpty) return '/cgi-bin/luci/';

  // Strip an accidentally pasted scheme + host (e.g. http://192.168.1.1/cgi-bin/luci/...).
  final parsed = Uri.tryParse(value);
  if (parsed != null && parsed.hasScheme && parsed.host.isNotEmpty) {
    value = parsed.path;
    if (parsed.hasQuery) {
      value = '$value?${parsed.query}';
    }
    if (parsed.hasFragment) {
      value = '$value#${parsed.fragment}';
    }
    if (value.isEmpty) return '/cgi-bin/luci/';
  }

  if (!value.startsWith('/')) {
    value = '/$value';
  }

  if (value == '/cgi-bin/luci') {
    return '/cgi-bin/luci/';
  }
  if (value.startsWith('/cgi-bin/luci/')) {
    return value;
  }
  if (value.startsWith('/admin/')) {
    return '/cgi-bin/luci$value';
  }
  if (value == '/admin') {
    return '/cgi-bin/luci/admin/';
  }
  return '/cgi-bin/luci/admin$value';
}

/// Builds a full router URI for a LuCI web page, mirroring `api_service.dart`'s
/// `_buildUrl` handling of explicit schemes, custom ports, and bare IPv6 hosts.
Uri buildLuciPageUri({
  required String ipAddress,
  required bool useHttps,
  required String path,
}) {
  final normalizedPath = normalizeLuciPath(path);
  final trimmed = ipAddress.trim();
  final scheme = useHttps ? 'https' : 'http';

  String base;
  if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    base = trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  } else {
    var host = trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
    // Bracket bare IPv6 literals (2+ colons) so Uri.parse produces a valid authority.
    if (!host.startsWith('[') && ':'.allMatches(host).length > 1) {
      host = '[$host]';
    }
    base = '$scheme://$host';
  }

  return Uri.parse('$base$normalizedPath');
}
