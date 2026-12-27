import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luci_mobile/models/custom_luci_page.dart';
import 'package:luci_mobile/screens/custom_luci_pages_screen.dart';
import 'package:luci_mobile/screens/luci_web_view_screen.dart';
import 'package:luci_mobile/state/app_state_provider.dart';
import 'package:luci_mobile/state/custom_luci_pages_provider.dart';
import 'package:luci_mobile/state/router_session.dart';
import 'package:luci_mobile/widgets/platform_ui/platform_ui.dart';
import 'package:material_ui/material_ui.dart';

CustomLuciPagesStore _memoryStore() {
  final store = <String, String>{};
  return CustomLuciPagesStore(
    read: (k) async => store[k],
    write: (k, v) async => store[k] = v,
  );
}

void main() {
  tearDown(PlatformUiCapabilities.resetDebugOverrides);

  testWidgets('LuciWebViewScreen renders reviewer preview card with URL and cookies', (
    tester,
  ) async {
    PlatformUiCapabilities.debugPlatformOverride = TargetPlatform.android;
    const session = RouterSession(
      routerId: 'reviewer',
      ipAddress: '192.168.1.1',
      sysauth: 'token123',
      useHttps: true,
      token: 1,
      reviewerMode: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWithValue(session)],
        child: MaterialApp(
          home: LuciWebViewScreen(page: CustomLuciPage.defaults.first),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('LED Control'), findsWidgets);
    expect(
      find.text('https://192.168.1.1/cgi-bin/luci/admin/system/led-ctl'),
      findsOneWidget,
    );
    expect(find.text('sysauth, sysauth_https'), findsOneWidget);
    expect(
      find.textContaining('Preview mode'),
      findsOneWidget,
    );
  });

  testWidgets('LuciWebViewScreen passes resolved URI to webViewBuilder', (
    tester,
  ) async {
    PlatformUiCapabilities.debugPlatformOverride = TargetPlatform.android;
    Uri? receivedUri;
    const session = RouterSession(
      routerId: 'r1',
      ipAddress: '10.0.0.1:8080',
      sysauth: 'abc',
      useHttps: false,
      token: 2,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWithValue(session)],
        child: MaterialApp(
          home: LuciWebViewScreen(
            page: CustomLuciPage.defaults[1],
            webViewBuilder: (context, uri) {
              receivedUri = uri;
              return Text('WEBVIEW:${uri.toString()}');
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      receivedUri.toString(),
      'http://10.0.0.1:8080/cgi-bin/luci/admin/services/cc-auth',
    );
    expect(
      find.text(
        'WEBVIEW:http://10.0.0.1:8080/cgi-bin/luci/admin/services/cc-auth',
      ),
      findsOneWidget,
    );
  });

  testWidgets('CustomLuciPagesScreen shows built-ins and adds a custom page', (
    tester,
  ) async {
    PlatformUiCapabilities.debugPlatformOverride = TargetPlatform.android;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customLuciPagesStoreProvider.overrideWithValue(_memoryStore()),
        ],
        child: const MaterialApp(home: CustomLuciPagesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('LED Control'), findsOneWidget);
    expect(find.text('CC-Auth'), findsOneWidget);

    await tester.tap(find.byTooltip('Add LuCI Page'));
    await tester.pumpAndSettle();

    final fields = find.byType(AdaptiveTextField);
    expect(fields, findsNWidgets(3));
    await tester.enterText(fields.at(0), 'SQM Web');
    await tester.enterText(fields.at(1), 'network/sqm');
    await tester.enterText(fields.at(2), 'Queue settings');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('SQM Web'), findsOneWidget);
    expect(
      find.textContaining('/cgi-bin/luci/admin/network/sqm'),
      findsOneWidget,
    );
  });
}
