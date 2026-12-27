// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luci_mobile/l10n/app_localizations.dart';
import 'package:luci_mobile/l10n/luci_localizations.dart';
import 'package:luci_mobile/main.dart';
import 'package:luci_mobile/models/cc_auth_models.dart';
import 'package:luci_mobile/models/client.dart';
import 'package:luci_mobile/models/glinet_data.dart';
import 'package:luci_mobile/models/led_control_status.dart';
import 'package:luci_mobile/models/router.dart' as model;
import 'package:luci_mobile/navigation/luci_tab.dart';
import 'package:luci_mobile/screens/cc_auth_screen.dart';
import 'package:luci_mobile/screens/interfaces_screen.dart';
import 'package:luci_mobile/screens/led_control_screen.dart';
import 'package:luci_mobile/screens/login_screen.dart';
import 'package:luci_mobile/screens/main_screen.dart';
import 'package:luci_mobile/services/mock_api_service.dart';
import 'package:luci_mobile/services/mock_auth_service.dart';
import 'package:luci_mobile/state/app_state.dart';
import 'package:luci_mobile/state/app_state_provider.dart';
import 'package:luci_mobile/state/custom_luci_pages_provider.dart';
import 'package:luci_mobile/state/custom_router_services_provider.dart';
import 'package:luci_mobile/state/router_session.dart';
import 'package:luci_mobile/widgets/platform_ui/platform_ui.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> _readMockJson(String filename) =>
    jsonDecode(File('assets/mock/$filename').readAsStringSync())
        as Map<String, dynamic>;

Future<void> _loadFonts() async {
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '/opt/flutter';
  final fontsDir = '$flutterRoot/bin/cache/artifacts/material_fonts';

  Future<ByteData> loadFile(String name) async {
    final bytes = await File('$fontsDir/$name').readAsBytes();
    return ByteData.sublistView(bytes);
  }

  for (final family in ['Roboto', 'FlutterTest', 'Ahem']) {
    final roboto = FontLoader(family)
      ..addFont(loadFile('Roboto-Light.ttf'))
      ..addFont(loadFile('Roboto-Regular.ttf'))
      ..addFont(loadFile('Roboto-Medium.ttf'))
      ..addFont(loadFile('Roboto-Bold.ttf'))
      ..addFont(loadFile('Roboto-Black.ttf'));
    await roboto.load();
  }

  final icons = FontLoader('MaterialIcons')
    ..addFont(loadFile('MaterialIcons-Regular.otf'));
  await icons.load();
}

final _homeRouter = model.Router(
  id: 'home',
  ipAddress: '192.168.1.1',
  username: 'root',
  password: '',
  useHttps: true,
  lastKnownHostname: 'OpenWrt-Home',
);

final _officeRouter = model.Router(
  id: 'office',
  ipAddress: '10.0.0.1',
  username: 'root',
  password: '',
  useHttps: true,
  lastKnownHostname: 'Office-AP',
);

final List<Client> _mockClients = [
  Client(
    ipAddress: '192.168.1.101',
    macAddress: 'AA:BB:CC:44:55:66',
    hostname: 'MacBook-Pro',
    vendor: 'Apple',
    connectionType: ConnectionType.wireless,
    wifiBand: '5G',
    isOnline: true,
    activeTime: 18420,
    routerId: 'home',
    routerLabel: 'OpenWrt-Home',
  ),
  Client(
    ipAddress: '192.168.1.103',
    macAddress: 'AA:BB:CC:AA:BB:CC',
    hostname: 'Gaming-PC',
    vendor: 'Intel',
    connectionType: ConnectionType.wired,
    isOnline: true,
    activeTime: 92400,
    routerId: 'home',
    routerLabel: 'OpenWrt-Home',
  ),
  Client(
    ipAddress: '192.168.1.100',
    macAddress: 'AA:BB:CC:11:22:33',
    hostname: 'Pixel-9-Pro',
    vendor: 'Google',
    connectionType: ConnectionType.wireless,
    wifiBand: '5G',
    isOnline: true,
    activeTime: 12180,
    routerId: 'home',
    routerLabel: 'OpenWrt-Home',
  ),
  Client(
    ipAddress: '192.168.1.120',
    macAddress: 'CC:DD:EE:DD:EE:FF',
    hostname: 'Home-Server-Pi',
    vendor: 'Raspberry Pi',
    connectionType: ConnectionType.wired,
    isOnline: true,
    activeTime: 345600,
    routerId: 'home',
    routerLabel: 'OpenWrt-Home',
  ),
  Client(
    ipAddress: '192.168.1.102',
    macAddress: 'AA:BB:CC:77:88:99',
    hostname: 'Living-Room-TV',
    vendor: 'LG Electronics',
    connectionType: ConnectionType.wireless,
    wifiBand: '5G',
    isOnline: true,
    activeTime: 43200,
    routerId: 'home',
    routerLabel: 'OpenWrt-Home',
  ),
  Client(
    ipAddress: '192.168.1.104',
    macAddress: 'AA:BB:CC:DD:EE:FF',
    hostname: 'Nest-Thermostat',
    vendor: 'Google Nest',
    connectionType: ConnectionType.wireless,
    wifiBand: '2G',
    isOnline: true,
    activeTime: 259200,
    routerId: 'home',
    routerLabel: 'OpenWrt-Home',
  ),
];

class _InstantLedNotifier extends LedControlNotifier {
  @override
  Future<LedControlStatus?> build() async => const LedControlStatus(
    mode: LedMode.auto,
    state: LedColorState.green,
    red: false,
    green: true,
    blue: false,
    service: 'running',
  );
}

class _InstantCcAuthNotifier extends CcAuthNotifier {
  @override
  Future<CcAuthSnapshot?> build() async => const CcAuthSnapshot(
    status: CcAuthStatus(
      status: CcAuthState.ok,
      rawStatus: 'ok',
      ip: '10.22.56.48',
      duration: CcAuthDuration.month,
      message: 'Approved 10.22.56.48 for 1 month',
      updatedAt: '2026-12-27 09:41:00',
      enabled: true,
      service: 'running',
    ),
    config: CcAuthConfig(
      enabled: true,
      username: 'cs23m001',
      password: 'password',
      duration: CcAuthDuration.month,
      intervalSeconds: 82800,
    ),
  );
}

class _ScreenshotAppState extends AppState {
  _ScreenshotAppState({required this.mockDashboard})
    : super.forTesting(
        apiService: MockApiService(),
        authService: MockAuthService(),
      );

  final Map<String, dynamic> mockDashboard;

  @override
  bool get dashboardFetchIsFresh => true;

  @override
  bool get isDashboardLoading => false;

  @override
  bool get isLoading => false;

  @override
  bool? get canReboot => true;

  @override
  bool get rebootAccessUnknown => false;

  @override
  model.Router? get selectedRouter => _homeRouter;

  @override
  List<model.Router> get routers => [_homeRouter, _officeRouter];

  @override
  Map<String, dynamic>? get dashboardData => mockDashboard;

  @override
  double get currentRxRate => 2420000; // ~19.36 Mbps

  @override
  double get currentTxRate => 560000; // ~4.48 Mbps

  @override
  Future<void> fetchDashboardData({bool isRetryAfterFallback = false}) async {}

  @override
  Future<List<Client>> fetchClientsForSelectedRouter() async => _mockClients;

  @override
  Future<List<Client>> fetchAggregatedClients() async => _mockClients;
}

CustomLuciPagesStore _mockPagesStore() {
  final memory = <String, String>{};
  return CustomLuciPagesStore(
    read: (k) async => memory[k],
    write: (k, v) async => memory[k] = v,
  );
}

ThemeData _withRoboto(ThemeData base) => base.copyWith(
  textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
  primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'Roboto'),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      textStyle: const TextStyle(fontFamily: 'Roboto'),
    ),
  ),
);

Future<void> _capture(
  WidgetTester tester, {
  required Widget child,
  required ThemeData theme,
  required String filename,
  required _ScreenshotAppState state,
  bool settle = true,
}) async {
  const pixelRatio = 8 / 3;
  PlatformUiCapabilities.debugPlatformOverride = TargetPlatform.android;
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = pixelRatio; // 405 x 900 logical dp

  const session = RouterSession(
    routerId: 'home',
    ipAddress: '192.168.1.1',
    sysauth: 'screenshot-session',
    useHttps: true,
    token: 1,
    reviewerMode: true,
  );

  final effectiveTheme = _withRoboto(theme);
  final key = GlobalKey();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appStateProvider.overrideWith((ref) => state),
        sessionProvider.overrideWithValue(session),
        customLuciPagesStoreProvider.overrideWithValue(_mockPagesStore()),
        ledControlProvider.overrideWith(_InstantLedNotifier.new),
        ccAuthProvider.overrideWith(_InstantCcAuthNotifier.new),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: effectiveTheme,
        localizationsDelegates: luciLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: RepaintBoundary(
          key: key,
          child: DefaultTextStyle.merge(
            style: const TextStyle(fontFamily: 'Roboto'),
            child: child,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 900));
  if (settle) {
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
  } else {
    await tester.pump(const Duration(milliseconds: 120));
  }

  final outPath =
      'fastlane/metadata/android/en-US/images/phoneScreenshots/$filename';
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    await File(outPath).writeAsBytes(byteData!.buffer.asUint8List());
  });
}

void main() {
  late Map<String, dynamic> dashboard;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();

    const secureStorageChannel = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureStorageChannel, (call) async {
          if (call.method == 'readAll') return <String, String>{};
          return null;
        });

    const packageInfoChannel = MethodChannel(
      'dev.fluttercommunity.plus/package_info',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(packageInfoChannel, (call) async {
          if (call.method == 'getAll') {
            return <String, dynamic>{
              'appName': 'LuCI Mobile',
              'packageName': 'com.cogwheel.LuCIMobile',
              'version': '2.0.1',
              'buildNumber': '15',
            };
          }
          return null;
        });

    final interfaceDump = _readMockJson('interface_dump.json');
    final networkDevices = _readMockJson('network_devices.json');
    final wirelessDevices = _readMockJson('wireless_devices.json');

    dashboard = {
      'fetchedAt': DateTime(2026, 12, 27, 9, 41),
      'boardInfo': {
        'hostname': 'OpenWrt-Home',
        'model': 'GL.iNet GL-MT6000',
        'release': {
          'distribution': 'OpenWrt',
          'version': '24.10.0',
          'revision': 'r28427-6df0e3d02a',
          'target': 'mediatek/filogic',
        },
        'kernel': '6.6.73',
        'system': 'ARMv8 Processor rev 4',
      },
      'sysInfo': {
        'uptime': 378420, // 4d 9h 7m
        'load': [18350, 15728, 13107],
        'memory': {
          'total': 1073741824, // 1024 MB
          'free': 524288000,
          'buffered': 104857600, // 424 / 1024 MB (~41%)
        },
        'root': {
          'total': 104960, // ~102.5 MB
          'free': 73011,
          'used': 31949, // ~31.2 MB used
          'avail': 73011,
        },
        'tmp': {
          'total': 247500, // ~241.7 MB
          'free': 234496,
          'used': 13004, // ~12.7 MB used
          'avail': 234496,
        },
      },
      'glinet': const GlInetData(
        cpuTemperature: 49.5,
        cpuCores: 4,
        fanActive: true,
        fanSpeed: 2150,
      ),
      'interfaceDump': interfaceDump,
      'networkDevices': networkDevices,
      'wireless': wirelessDevices,
    };
  });

  tearDown(PlatformUiCapabilities.resetDebugOverrides);

  testWidgets('flutter_01: Dashboard (Dark Bento)', (tester) async {
    await _capture(
      tester,
      child: const MainScreen(initialTab: LuciTab.dashboard),
      theme: LuCIApp.darkTheme,
      filename: 'flutter_01.png',
      state: _ScreenshotAppState(mockDashboard: dashboard),
    );
  });

  testWidgets('flutter_02: Dashboard (Light Bento)', (tester) async {
    await _capture(
      tester,
      child: const MainScreen(initialTab: LuciTab.dashboard),
      theme: LuCIApp.lightTheme,
      filename: 'flutter_02.png',
      state: _ScreenshotAppState(mockDashboard: dashboard),
    );
  });

  testWidgets('flutter_03: Native LED Control', (tester) async {
    await _capture(
      tester,
      child: const LedControlScreen(),
      theme: LuCIApp.darkTheme,
      filename: 'flutter_03.png',
      state: _ScreenshotAppState(mockDashboard: dashboard),
    );
  });

  testWidgets('flutter_04: Native CC-Auth', (tester) async {
    await _capture(
      tester,
      child: const CcAuthScreen(),
      theme: LuCIApp.darkTheme,
      filename: 'flutter_04.png',
      state: _ScreenshotAppState(mockDashboard: dashboard),
    );
  });

  testWidgets('flutter_05: Connected Clients', (tester) async {
    await _capture(
      tester,
      child: const MainScreen(initialTab: LuciTab.clients),
      theme: LuCIApp.darkTheme,
      filename: 'flutter_05.png',
      state: _ScreenshotAppState(mockDashboard: dashboard),
    );
  });

  testWidgets('flutter_06: Interfaces', (tester) async {
    await _capture(
      tester,
      child: const InterfacesScreen(),
      theme: LuCIApp.darkTheme,
      filename: 'flutter_06.png',
      state: _ScreenshotAppState(mockDashboard: dashboard),
    );
  });

  testWidgets('flutter_07: Settings Hub', (tester) async {
    await _capture(
      tester,
      child: const MainScreen(initialTab: LuciTab.settings),
      theme: LuCIApp.darkTheme,
      filename: 'flutter_07.png',
      state: _ScreenshotAppState(mockDashboard: dashboard),
    );
  });

  testWidgets('flutter_08: Login Screen', (tester) async {
    await _capture(
      tester,
      child: const LoginScreen(),
      theme: LuCIApp.darkTheme,
      filename: 'flutter_08.png',
      state: _ScreenshotAppState(mockDashboard: dashboard),
      settle: false,
    );
  });
}
