import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luci_mobile/models/custom_luci_page.dart';
import 'package:luci_mobile/state/custom_luci_pages_provider.dart';

void main() {
  group('normalizeLuciPath', () {
    test('keeps canonical /cgi-bin/luci/ paths', () {
      expect(
        normalizeLuciPath('/cgi-bin/luci/admin/system/led-ctl'),
        '/cgi-bin/luci/admin/system/led-ctl',
      );
      expect(
        normalizeLuciPath('  /cgi-bin/luci/admin/services/cc-auth  '),
        '/cgi-bin/luci/admin/services/cc-auth',
      );
    });

    test('prefixes /cgi-bin/luci for admin paths', () {
      expect(
        normalizeLuciPath('/admin/services/cc-auth'),
        '/cgi-bin/luci/admin/services/cc-auth',
      );
      expect(
        normalizeLuciPath('admin/system/led-ctl'),
        '/cgi-bin/luci/admin/system/led-ctl',
      );
    });

    test('prefixes /cgi-bin/luci/admin for short relative paths', () {
      expect(
        normalizeLuciPath('system/led-ctl'),
        '/cgi-bin/luci/admin/system/led-ctl',
      );
      expect(
        normalizeLuciPath('/services/cc-auth'),
        '/cgi-bin/luci/admin/services/cc-auth',
      );
    });

    test('strips pasted scheme and host', () {
      expect(
        normalizeLuciPath('http://192.168.1.1/cgi-bin/luci/admin/system/led-ctl'),
        '/cgi-bin/luci/admin/system/led-ctl',
      );
      expect(
        normalizeLuciPath(
          'https://router.local:8443/cgi-bin/luci/admin/services/cc-auth?tab=1#top',
        ),
        '/cgi-bin/luci/admin/services/cc-auth?tab=1#top',
      );
    });

    test('returns root LuCI path for empty input', () {
      expect(normalizeLuciPath(''), '/cgi-bin/luci/');
      expect(normalizeLuciPath('   '), '/cgi-bin/luci/');
    });
  });

  group('buildLuciPageUri', () {
    test('builds HTTP and HTTPS URIs', () {
      expect(
        buildLuciPageUri(
          ipAddress: '192.168.1.1',
          useHttps: false,
          path: '/cgi-bin/luci/admin/system/led-ctl',
        ).toString(),
        'http://192.168.1.1/cgi-bin/luci/admin/system/led-ctl',
      );
      expect(
        buildLuciPageUri(
          ipAddress: '192.168.1.1',
          useHttps: true,
          path: 'services/cc-auth',
        ).toString(),
        'https://192.168.1.1/cgi-bin/luci/admin/services/cc-auth',
      );
    });

    test('preserves custom ports, IPv6 literals, and explicit schemes', () {
      expect(
        buildLuciPageUri(
          ipAddress: '192.168.1.1:8443',
          useHttps: true,
          path: '/cgi-bin/luci/admin/services/cc-auth',
        ).toString(),
        'https://192.168.1.1:8443/cgi-bin/luci/admin/services/cc-auth',
      );
      expect(
        buildLuciPageUri(
          ipAddress: 'fd00::1',
          useHttps: false,
          path: '/cgi-bin/luci/admin/system/led-ctl',
        ).toString(),
        'http://[fd00::1]/cgi-bin/luci/admin/system/led-ctl',
      );
      expect(
        buildLuciPageUri(
          ipAddress: 'https://router.example:9443/',
          useHttps: false,
          path: '/cgi-bin/luci/admin/services/cc-auth',
        ).toString(),
        'https://router.example:9443/cgi-bin/luci/admin/services/cc-auth',
      );
    });
  });

  group('CustomLuciPage model', () {
    test('defaults include LED Control and CC-Auth', () {
      final defaults = CustomLuciPage.defaults;
      expect(
        defaults.any(
          (p) =>
              p.title == 'LED Control' &&
              p.path == '/cgi-bin/luci/admin/system/led-ctl' &&
              p.category == CustomLuciCategory.system &&
              p.builtIn,
        ),
        isTrue,
      );
      expect(
        defaults.any(
          (p) =>
              p.title == 'CC-Auth' &&
              p.path == '/cgi-bin/luci/admin/services/cc-auth' &&
              p.category == CustomLuciCategory.services &&
              p.builtIn,
        ),
        isTrue,
      );
    });

    test('round-trips JSON cleanly', () {
      final original = CustomLuciPage.defaults.first;
      final restored = CustomLuciPage.fromJson(original.toJson());
      expect(restored, original);
    });
  });

  group('CustomLuciPagesNotifier', () {
    test('hydrates, adds, updates, removes, and restores defaults', () async {
      final memory = <String, String>{};
      final container = ProviderContainer(
        overrides: [
          customLuciPagesStoreProvider.overrideWithValue(
            CustomLuciPagesStore(
              read: (key) async => memory[key],
              write: (key, value) async => memory[key] = value,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(customLuciPagesProvider), hasLength(2));

      final notifier = container.read(customLuciPagesProvider.notifier);
      const custom = CustomLuciPage(
        id: 'custom_wireguard',
        title: 'WireGuard Status',
        path: 'status/wireguard',
        category: CustomLuciCategory.network,
        iconKey: 'security',
      );
      await notifier.addPage(custom);
      expect(container.read(customLuciPagesProvider), hasLength(3));
      expect(
        container.read(customLuciPagesProvider).last.path,
        '/cgi-bin/luci/admin/status/wireguard',
      );

      await notifier.updatePage(custom.copyWith(title: 'WG Peers'));
      expect(
        container
            .read(customLuciPagesProvider)
            .firstWhere((p) => p.id == 'custom_wireguard')
            .title,
        'WG Peers',
      );

      await notifier.removePage('builtin_led_ctl');
      expect(notifier.hasMissingDefaults, isTrue);
      expect(
        container
            .read(customLuciPagesProvider)
            .any((p) => p.id == 'builtin_led_ctl'),
        isFalse,
      );

      await notifier.restoreDefaults();
      expect(notifier.hasMissingDefaults, isFalse);
      final restored = container.read(customLuciPagesProvider);
      expect(restored.any((p) => p.id == 'builtin_led_ctl'), isTrue);
      expect(restored.any((p) => p.id == 'custom_wireguard'), isTrue);

      // Verify persisted JSON hydrates in a fresh container.
      final persisted = jsonDecode(memory[customLuciPagesStorageKey]!) as List;
      expect(persisted, hasLength(3));

      final secondContainer = ProviderContainer(
        overrides: [
          customLuciPagesStoreProvider.overrideWithValue(
            CustomLuciPagesStore(
              read: (key) async => memory[key],
              write: (key, value) async => memory[key] = value,
            ),
          ),
        ],
      );
      addTearDown(secondContainer.dispose);
      secondContainer.read(customLuciPagesProvider);
      await Future<void>.delayed(Duration.zero);
      expect(
        secondContainer
            .read(customLuciPagesProvider)
            .any((p) => p.title == 'WG Peers'),
        isTrue,
      );
    });
  });
}
