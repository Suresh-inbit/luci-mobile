import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luci_mobile/models/custom_luci_page.dart';
import 'package:luci_mobile/services/secure_storage_service.dart';
import 'package:luci_mobile/utils/logger.dart';

/// Persistence key in [SecureStorageService] for custom LuCI web pages.
const String customLuciPagesStorageKey = 'custom_luci_pages_v1';

/// Lightweight storage abstraction so tests can supply an in-memory store.
typedef CustomLuciRead = Future<String?> Function(String key);
typedef CustomLuciWrite = Future<void> Function(String key, String value);

class CustomLuciPagesStore {
  const CustomLuciPagesStore({required this.read, required this.write});

  final CustomLuciRead read;
  final CustomLuciWrite write;

  static CustomLuciPagesStore secureStorage([SecureStorageService? service]) {
    final storage = service ?? SecureStorageService();
    return CustomLuciPagesStore(
      read: storage.readValue,
      write: storage.writeValue,
    );
  }
}

/// Provides the persistence backend for [customLuciPagesProvider].
final customLuciPagesStoreProvider = Provider<CustomLuciPagesStore>(
  (ref) => CustomLuciPagesStore.secureStorage(),
);

/// Manages the user's saved LuCI web page shortcuts (built-ins + custom).
class CustomLuciPagesNotifier extends Notifier<List<CustomLuciPage>> {
  int _generation = 0;

  @override
  List<CustomLuciPage> build() {
    final store = ref.watch(customLuciPagesStoreProvider);
    final generation = ++_generation;
    unawaited(_hydrate(store, generation));
    return List<CustomLuciPage>.unmodifiable(CustomLuciPage.defaults);
  }

  Future<void> _hydrate(CustomLuciPagesStore store, int generation) async {
    try {
      final raw = await store.read(customLuciPagesStorageKey);
      if (raw == null || raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final loaded = decoded
          .whereType<Map<String, dynamic>>()
          .map(CustomLuciPage.fromJson)
          .where((p) => p.id.isNotEmpty && p.title.isNotEmpty)
          .toList();
      if (generation == _generation && loaded.isNotEmpty) {
        state = List<CustomLuciPage>.unmodifiable(loaded);
      }
    } catch (e, stack) {
      Logger.exception('Failed to load custom LuCI pages', e, stack);
    }
  }

  Future<void> _persist(List<CustomLuciPage> pages) async {
    final store = ref.read(customLuciPagesStoreProvider);
    try {
      final payload = jsonEncode(pages.map((p) => p.toJson()).toList());
      await store.write(customLuciPagesStorageKey, payload);
    } catch (e, stack) {
      Logger.exception('Failed to save custom LuCI pages', e, stack);
    }
  }

  Future<void> addPage(CustomLuciPage page) async {
    final normalized = page.copyWith(
      title: page.title.trim(),
      subtitle: page.subtitle.trim(),
      path: normalizeLuciPath(page.path),
    );
    _generation++;
    final next = [...state, normalized];
    state = List<CustomLuciPage>.unmodifiable(next);
    await _persist(next);
  }

  Future<void> updatePage(CustomLuciPage page) async {
    final normalized = page.copyWith(
      title: page.title.trim(),
      subtitle: page.subtitle.trim(),
      path: normalizeLuciPath(page.path),
    );
    _generation++;
    final next = [
      for (final existing in state)
        if (existing.id == normalized.id) normalized else existing,
    ];
    state = List<CustomLuciPage>.unmodifiable(next);
    await _persist(next);
  }

  Future<void> removePage(String id) async {
    _generation++;
    final next = state.where((p) => p.id != id).toList();
    state = List<CustomLuciPage>.unmodifiable(next);
    await _persist(next);
  }

  /// Re-inserts any missing built-in pages (LED Control, CC-Auth) while
  /// preserving user-added custom entries.
  Future<void> restoreDefaults() async {
    _generation++;
    final existingIds = state.map((p) => p.id).toSet();
    final missing = CustomLuciPage.defaults
        .where((p) => !existingIds.contains(p.id))
        .toList();
    if (missing.isEmpty) return;
    final next = [...missing, ...state];
    state = List<CustomLuciPage>.unmodifiable(next);
    await _persist(next);
  }

  /// True when at least one built-in default page has been removed.
  bool get hasMissingDefaults {
    final ids = state.map((p) => p.id).toSet();
    return CustomLuciPage.defaults.any((p) => !ids.contains(p.id));
  }
}

final customLuciPagesProvider =
    NotifierProvider<CustomLuciPagesNotifier, List<CustomLuciPage>>(
      CustomLuciPagesNotifier.new,
    );

/// Convenience provider filtering saved pages by [CustomLuciCategory].
final customLuciPagesByCategoryProvider =
    Provider.family<List<CustomLuciPage>, CustomLuciCategory>((ref, category) {
      return ref
          .watch(customLuciPagesProvider)
          .where((p) => p.category == category)
          .toList();
    });
