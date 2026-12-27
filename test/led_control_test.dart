import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luci_mobile/models/led_control_status.dart';
import 'package:luci_mobile/screens/led_control_screen.dart';
import 'package:luci_mobile/services/mock_api_service.dart';
import 'package:luci_mobile/state/app_state_provider.dart';
import 'package:luci_mobile/state/custom_router_services_provider.dart';
import 'package:luci_mobile/state/router_session.dart';
import 'package:luci_mobile/widgets/platform_ui/platform_ui.dart';
import 'package:material_ui/material_ui.dart';

class _FakeLedApi extends MockApiService {
  final calls = <(String, String, Map<String, dynamic>?)>[];
  Map<String, dynamic> nextStatus = {
    'mode': 'off',
    'state': 'off',
    'red': 0,
    'green': 0,
    'blue': 0,
    'service': 'inactive',
  };
  Map<String, dynamic> postOnStatus = {
    'mode': 'auto',
    'state': 'blue',
    'red': 0,
    'green': 0,
    'blue': 1,
    'service': 'running',
  };
  int _statusCount = 0;

  @override
  Future<dynamic> call(
    String ipAddress,
    String sysauth,
    bool useHttps, {
    required String object,
    required String method,
    Map<String, dynamic>? params,
    BuildContext? context,
  }) async {
    calls.add((object, method, params));
    if (object == 'luci.led-ctl' && method == 'status') {
      _statusCount++;
      if (_statusCount >= 2) {
        return [0, postOnStatus];
      }
      return [0, nextStatus];
    }
    if (object == 'luci.led-ctl' && method == 'set') {
      final action = params?['action'];
      if (action == 'on') {
        return [
          0,
          {
            'mode': 'auto',
            'state': 'unknown',
            'red': 0,
            'green': 0,
            'blue': 0,
            'service': 'running',
          },
        ];
      }
      if (action == 'off') {
        return [
          0,
          {
            'mode': 'off',
            'state': 'off',
            'red': 0,
            'green': 0,
            'blue': 0,
            'service': 'inactive',
          },
        ];
      }
      return [0, {'error': 'invalid action'}];
    }
    return [0, const <String, dynamic>{}];
  }
}

const _session = RouterSession(
  routerId: 'r1',
  ipAddress: '100.96.31.36',
  sysauth: 'sess-123',
  useHttps: false,
  token: 1,
);

void main() {
  tearDown(PlatformUiCapabilities.resetDebugOverrides);

  group('LedControlStatus', () {
    test('parses valid auto/green status JSON', () {
      final status = LedControlStatus.fromJson({
        'mode': 'auto',
        'state': 'green',
        'red': 0,
        'green': 1,
        'blue': 0,
        'service': 'running',
      });
      expect(status.mode, LedMode.auto);
      expect(status.state, LedColorState.green);
      expect(status.red, isFalse);
      expect(status.green, isTrue);
      expect(status.blue, isFalse);
      expect(status.isServiceRunning, isTrue);
      expect(status.isStealthOff, isFalse);
    });

    test('throws FormatException on error payload', () {
      expect(
        () => LedControlStatus.fromJson({'error': 'invalid action'}),
        throwsFormatException,
      );
    });
  });

  group('LedControlNotifier', () {
    test('polls status again after turning auto mode on', () async {
      final api = _FakeLedApi();
      final container = ProviderContainer(
        overrides: [
          sessionProvider.overrideWithValue(_session),
          apiServiceProvider.overrideWithValue(api),
          ledControlPollDelayProvider.overrideWithValue(
            const Duration(milliseconds: 20),
          ),
        ],
      );
      addTearDown(container.dispose);

      final initial = await container.read(ledControlProvider.future);
      expect(initial?.mode, LedMode.off);

      final immediate = await container
          .read(ledControlProvider.notifier)
          .setAction('on');
      expect(immediate?.state, LedColorState.unknown);
      expect(container.read(ledControlResolvingProvider), isTrue);

      await Future<void>.delayed(const Duration(milliseconds: 60));
      final resolved = container.read(ledControlProvider).asData?.value;
      expect(resolved?.state, LedColorState.blue);
      expect(resolved?.blue, isTrue);
      expect(container.read(ledControlResolvingProvider), isFalse);
    });
  });

  testWidgets('LedControlScreen renders live RGB state and controls', (
    tester,
  ) async {
    PlatformUiCapabilities.debugPlatformOverride = TargetPlatform.android;
    final api = _FakeLedApi()
      ..nextStatus = {
        'mode': 'auto',
        'state': 'green',
        'red': 0,
        'green': 1,
        'blue': 0,
        'service': 'running',
      };

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWithValue(_session),
          apiServiceProvider.overrideWithValue(api),
          ledControlPollDelayProvider.overrideWithValue(
            const Duration(milliseconds: 10),
          ),
        ],
        child: const MaterialApp(home: LedControlScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Auto · Green'), findsOneWidget);
    expect(find.text('WAN connected and internet reachable'), findsOneWidget);
    expect(find.text('R: 0'), findsOneWidget);
    expect(find.text('G: 1'), findsOneWidget);
    expect(find.text('B: 0'), findsOneWidget);

    await tester.tap(find.text('Stealth Off'));
    await tester.pumpAndSettle();

    expect(find.text('Stealth Off'), findsWidgets);
    expect(
      api.calls.any(
        (c) =>
            c.$1 == 'luci.led-ctl' &&
            c.$2 == 'set' &&
            c.$3?['action'] == 'off',
      ),
      isTrue,
    );
  });
}
