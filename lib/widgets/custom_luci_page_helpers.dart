import 'package:flutter/widgets.dart';
import 'package:luci_mobile/l10n/luci_localizations.dart';
import 'package:luci_mobile/models/custom_luci_page.dart';
import 'package:luci_mobile/screens/cc_auth_screen.dart';
import 'package:luci_mobile/screens/led_control_screen.dart';
import 'package:luci_mobile/screens/luci_web_view_screen.dart';
import 'package:luci_mobile/widgets/platform_ui/vocabulary.dart';

/// Maps a serialized [CustomLuciPage.iconKey] to a crisp Material icon.
IconData iconForCustomLuciPage(String iconKey) => switch (iconKey) {
  'lightbulb' => Icons.lightbulb_outline_rounded,
  'shield' => Icons.shield_outlined,
  'tune' => Icons.tune_rounded,
  'router' => Icons.router_rounded,
  'dns' => Icons.dns_outlined,
  'speed' => Icons.speed_rounded,
  'terminal' => Icons.terminal_rounded,
  'security' => Icons.security_rounded,
  'wifi' => Icons.wifi_rounded,
  _ => Icons.language_rounded,
};

/// Localized display label for a [CustomLuciCategory].
String labelForCustomLuciCategory(
  BuildContext context,
  CustomLuciCategory category,
) {
  final l10n = context.l10n;
  return switch (category) {
    CustomLuciCategory.system => l10n.categorySystem,
    CustomLuciCategory.services => l10n.categoryServices,
    CustomLuciCategory.network => l10n.categoryNetwork,
    CustomLuciCategory.other => l10n.categoryOther,
  };
}

/// Accent color tint for a [CustomLuciCategory] card/badge.
Color tintForCustomLuciCategory(
  BuildContext context,
  CustomLuciCategory category,
) {
  final scheme = Theme.of(context).colorScheme;
  return switch (category) {
    CustomLuciCategory.system => const Color(0xFFF59E0B), // Amber
    CustomLuciCategory.services => scheme.primary, // Indigo
    CustomLuciCategory.network => scheme.secondary, // Cyan
    CustomLuciCategory.other => scheme.tertiary, // Emerald
  };
}

/// Opens a [CustomLuciPage], preferring native rpcd screens for the built-in
/// `led-ctl` and `cc-auth` services and falling back to [LuciWebViewScreen] for
/// all other custom LuCI paths.
Future<void> openCustomLuciPage(BuildContext context, CustomLuciPage page) {
  final normalized = normalizeLuciPath(page.path);
  final Widget destination;
  if (page.id == 'builtin_led_ctl' ||
      normalized == '/cgi-bin/luci/admin/system/led-ctl') {
    destination = const LedControlScreen();
  } else if (page.id == 'builtin_cc_auth' ||
      normalized == '/cgi-bin/luci/admin/services/cc-auth') {
    destination = const CcAuthScreen();
  } else {
    destination = LuciWebViewScreen(page: page);
  }
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(builder: (_) => destination),
  );
}
