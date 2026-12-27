import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luci_mobile/models/cc_auth_models.dart';
import 'package:luci_mobile/screens/cc_auth_screen.dart';
import 'package:luci_mobile/services/mock_api_service.dart';
import 'package:luci_mobile/state/app_state_provider.dart';
import 'package:luci_mobile/state/router_session.dart';
import 'package:luci_mobile/widgets/platform_ui/platform_ui.dart';
import 'package:material_ui/material_ui.dart';

class _FakeCcAuthApi extends MockApiService {
  Map<String, dynamic> statusPayload = {
    'status': 'login_failed',
    'ip': '',
    'duration': 'month',
    'message': 'Invalid credentials',
    'updated_at': '2026-12-27 09:41:00',
    'enabled': true,
    'service': 'running',
  };
  Map<String, Object>? lastUciSet;
  String? lastUciCommit;
  bool ranOnce = false;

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
    if (object == 'luci.cc-auth' && method == 'status') {
      return [0, statusPayload];
    }
    if (object == 'luci.cc-auth' && method == 'run') {
      ranOnce = true;
      statusPayload = {
        'status': 'ok',
        'ip': '10.22.56.48',
        'duration': 'month',
        'message': 'Approved 10.22.56.48 for 1 month',
        'updated_at': '2026-12-27 09:45:00',
        'enabled': true,
        'service': 'running',
      };
      return [0, statusPayload];
    }
    return [0, const <String, dynamic>{}];
  }

  @override
  Future<dynamic> uciGetAll(
    String ipAddress,
    String sysauth,
    bool useHttps, {
    required String config,
    BuildContext? context,
  }) async {
    return [
      0,
      {
        'values': {
          'main': {
            '.type': 'cc_auth',
            'enabled': '1',
            'username': 'cs23m001',
            'password': 'secret',
            'duration': 'month',
            'interval': '82800',
          },
        },
      },
    ];
  }

  @override
  Future<dynamic> uciSet(
    String ipAddress,
    String sysauth,
    bool useHttps, {
    required String config,
    required String section,
    required Map<String, Object> values,
    BuildContext? context,
  }) async {
    lastUciSet = values;
    return [0, 'ok'];
  }

  @override
  Future<dynamic> uciCommit(
    String ipAddress,
    String sysauth,
    bool useHttps, {
    required String config,
    BuildContext? context,
  }) async {
    lastUciCommit = config;
    return [0, 'ok'];
  }
}

const _session = RouterSession(
  routerId: 'r1',
  ipAddress: '100.96.31.36',
  sysauth: 'sess-456',
  useHttps: false,
  token: 1,
);

void main() {
  tearDown(PlatformUiCapabilities.resetDebugOverrides);

  group('CcAuth models', () {
    test('parses CcAuthStatus and detects login_failed', () {
      final status = CcAuthStatus.fromJson({
        'status': 'login_failed',
        'ip': '',
        'duration': 'day',
        'message': 'Bad password',
        'updated_at': '2026-12-10 20:27:03',
        'enabled': true,
        'service': 'running',
      });
      expect(status.isLoginFailed, isTrue);
      expect(status.duration, CcAuthDuration.day);
      expect(status.isRunning, isTrue);
    });

    test('parses CcAuthConfig from UCI and serializes back', () {
      final cfg = CcAuthConfig.fromUci([
        0,
        {
          'values': {
            'main': {
              '.type': 'cc_auth',
              'enabled': '1',
              'username': 'student',
              'password': 'pw',
              'duration': 'hour',
              'interval': '3000',
            },
          },
        },
      ]);
      expect(cfg.enabled, isTrue);
      expect(cfg.duration, CcAuthDuration.hour);
      expect(cfg.intervalSeconds, 3000);
      expect(cfg.toUciValues(), {
        'enabled': '1',
        'username': 'student',
        'password': 'pw',
        'duration': 'hour',
        'interval': '3000',
      });
    });
  });

  testWidgets('CcAuthScreen displays lockout warning, validates interval, and runs auth', (
    tester,
  ) async {
    PlatformUiCapabilities.debugPlatformOverride = TargetPlatform.android;
    final api = _FakeCcAuthApi();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWithValue(_session),
          apiServiceProvider.overrideWithValue(api),
        ],
        child: const MaterialApp(home: CcAuthScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Login Failed'), findsOneWidget);
    expect(find.textContaining('prevent IITM account lockout'), findsOneWidget);

    await tester.tap(find.text('Authenticate Now'));
    await tester.pumpAndSettle();

    expect(api.ranOnce, isTrue);
    expect(find.text('Approved'), findsOneWidget);
    expect(find.text('10.22.56.48'), findsOneWidget);

    // Clear the auth success toast so it does not cover bottom controls in 800x600 test viewport.
    ScaffoldMessenger.of(
      tester.element(find.byType(CcAuthScreen)),
    ).clearSnackBars();
    await tester.pumpAndSettle();

    // Invalid interval (< 60) shows error and prevents commit.
    final intervalField = find.byType(AdaptiveTextField).last;
    await tester.ensureVisible(intervalField);
    await tester.enterText(intervalField, '30');
    await tester.ensureVisible(find.text('Save & Reload'));
    await tester.tap(find.text('Save & Reload'));
    await tester.pumpAndSettle();
    expect(find.text('Enter at least 60 seconds'), findsOneWidget);
    expect(api.lastUciCommit, isNull);

    // Valid preset saves and commits cc_auth.
    await tester.ensureVisible(find.text('1h · 3000s'));
    await tester.tap(find.text('1h · 3000s'));
    await tester.pump();
    await tester.ensureVisible(find.text('Save & Reload'));
    await tester.tap(find.text('Save & Reload'));
    await tester.pumpAndSettle();
    expect(api.lastUciSet?['interval'], '3000');
    expect(api.lastUciCommit, 'cc_auth');
  });
}
