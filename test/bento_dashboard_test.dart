import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luci_mobile/design/luci_design_system.dart';
import 'package:luci_mobile/main.dart';
import 'package:luci_mobile/models/router.dart' as model;
import 'package:luci_mobile/screens/dashboard_screen.dart';
import 'package:luci_mobile/services/mock_api_service.dart';
import 'package:luci_mobile/services/mock_auth_service.dart';
import 'package:luci_mobile/state/app_state.dart';
import 'package:luci_mobile/state/custom_luci_pages_provider.dart';
import 'package:luci_mobile/widgets/bento_dashboard_widgets.dart';
import 'package:luci_mobile/widgets/platform_ui/platform_ui.dart';
import 'package:material_ui/material_ui.dart';

class _PopulatedDashboardState extends AppState {
  _PopulatedDashboardState()
    : super.forTesting(
        apiService: MockApiService(),
        authService: MockAuthService(),
      );

  @override
  bool get dashboardFetchIsFresh => true;

  @override
  model.Router? get selectedRouter => model.Router(
    id: 'r1',
    ipAddress: '192.168.1.1',
    username: 'root',
    password: '',
    useHttps: false,
    lastKnownHostname: 'OpenWrt-Home',
  );

  @override
  List<model.Router> get routers => [selectedRouter!];

  @override
  Map<String, dynamic>? get dashboardData => {
    'boardInfo': {
      'hostname': 'OpenWrt-Home',
      'model': 'GL.iNet GL-MT6000',
      'release': {
        'distribution': 'OpenWrt',
        'version': '24.10.0',
        'revision': 'r28427',
      },
    },
    'sysInfo': {
      'uptime': 90061,
      'load': [16384, 13107, 9830], // 25% load
      'memory': {
        'total': 536870912, // 512 MB
        'free': 268435456, // 256 MB
        'buffered': 67108864, // 64 MB -> 192 MB used (38%)
      },
    },
    'wireless': {
      'radio0': {
        'interfaces': [
          {
            'section': 'default_radio0',
            'config': {'ssid': 'HomeWiFi-5G', 'device': 'radio0'},
            'iwinfo': {'ssid': 'HomeWiFi-5G', 'channel': 36, 'signal': -48},
          },
        ],
      },
    },
    'interfaceDump': {
      'interface': [
        {'interface': 'wan', 'up': true, 'proto': 'dhcp'},
        {'interface': 'lan', 'up': true, 'proto': 'static'},
      ],
    },
  };

  @override
  List<double> get rxHistory => const [120000, 450000, 980000];

  @override
  List<double> get txHistory => const [40000, 180000, 320000];

  @override
  double get currentRxRate => 980000;

  @override
  double get currentTxRate => 320000;
}

ThemeData _bentoTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    extensions: [isDark ? LuciTelemetryColors.dark : LuciTelemetryColors.light],
  );
}

Future<void> _pump(
  WidgetTester tester, {
  required Size size,
  required Brightness brightness,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final state = _PopulatedDashboardState();
  final store = <String, String>{};

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appStateProvider.overrideWith((ref) => state),
        customLuciPagesStoreProvider.overrideWithValue(
          CustomLuciPagesStore(
            read: (k) async => store[k],
            write: (k, v) async => store[k] = v,
          ),
        ),
      ],
      child: MaterialApp(
        theme: _bentoTheme(brightness),
        home: const DashboardScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  tearDown(PlatformUiCapabilities.resetDebugOverrides);

  for (final variant in [
    (name: 'portrait dark', size: const Size(390, 844), brightness: Brightness.dark),
    (name: 'portrait light', size: const Size(390, 844), brightness: Brightness.light),
    (name: 'landscape dark', size: const Size(844, 390), brightness: Brightness.dark),
  ]) {
    testWidgets('renders Bento dashboard without overflow (${variant.name})', (
      tester,
    ) async {
      PlatformUiCapabilities.debugPlatformOverride = TargetPlatform.android;
      await _pump(tester, size: variant.size, brightness: variant.brightness);

      expect(tester.takeException(), isNull);
      expect(find.byType(BentoHeroRouterCard), findsOneWidget);
      expect(find.byType(BentoRadialGauge), findsNWidgets(2));
      expect(find.byType(BentoSpeedTile), findsNWidgets(2));
      expect(find.byType(BentoQuickPagesStrip), findsOneWidget);
      expect(find.text('GL.iNet GL-MT6000'), findsOneWidget);
      expect(find.text('24.10.0'), findsOneWidget);
      expect(find.text('1d 1h 1m'), findsOneWidget);
      expect(find.text('25%'), findsOneWidget);
      expect(find.text('38%'), findsOneWidget);
      expect(find.text('192 / 512 MB'), findsOneWidget);
      expect(find.text('Data Transfer Speed'), findsOneWidget);
      expect(find.text('LED Control'), findsOneWidget);
      expect(find.text('CC-Auth'), findsOneWidget);
    });
  }
}
