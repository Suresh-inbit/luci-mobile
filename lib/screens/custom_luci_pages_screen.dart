import 'dart:async';

import 'package:flutter/services.dart' show TextCapitalization;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luci_mobile/design/luci_design_system.dart';
import 'package:luci_mobile/l10n/luci_localizations.dart';
import 'package:luci_mobile/models/custom_luci_page.dart';
import 'package:luci_mobile/screens/luci_web_view_screen.dart';
import 'package:luci_mobile/state/custom_luci_pages_provider.dart';
import 'package:luci_mobile/widgets/custom_luci_page_helpers.dart';
import 'package:luci_mobile/widgets/luci_app_bar.dart';
import 'package:luci_mobile/widgets/luci_hub_tile.dart';
import 'package:luci_mobile/widgets/platform_ui/platform_ui.dart';
import 'package:luci_mobile/widgets/platform_ui/vocabulary.dart';

/// Manages built-in (`LED Control`, `CC-Auth`) and user-added LuCI web pages.
class CustomLuciPagesScreen extends ConsumerWidget {
  const CustomLuciPagesScreen({super.key});

  Future<void> _openEditor(
    BuildContext context,
    WidgetRef ref, {
    CustomLuciPage? existing,
  }) async {
    final result = await showAdaptiveFormSheet<CustomLuciPage>(
      context: context,
      material: const AdaptiveFormMaterialPresentation.bottomSheet(),
      builder: (_) => _CustomLuciPageEditorSheet(existing: existing),
    );
    if (result == null) return;
    final notifier = ref.read(customLuciPagesProvider.notifier);
    if (existing == null) {
      await notifier.addPage(result);
    } else {
      await notifier.updatePage(result);
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    CustomLuciPage page,
  ) async {
    final l10n = context.l10n;
    final confirmed = await AdaptiveAlertDialog.confirm(
      context: context,
      title: l10n.deletePageQuestion,
      message: l10n.deletePageConfirm(page.title),
      cancelLabel: l10n.cancel,
      confirmLabel: l10n.remove,
      destructive: true,
    );
    if (!confirmed) return;
    await ref.read(customLuciPagesProvider.notifier).removePage(page.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final pages = ref.watch(customLuciPagesProvider);
    final hasMissingDefaults = CustomLuciPage.defaults.any(
      (d) => !pages.any((p) => p.id == d.id),
    );

    final grouped = PlatformUiCapabilities.isIOS
        ? CupertinoColors.systemGroupedBackground.resolveFrom(context)
        : null;

    return Scaffold(
      backgroundColor: grouped,
      appBar: LuciAppBar(
        title: l10n.luciWebPages,
        showBack: true,
        backgroundColor: grouped?.withValues(alpha: 0.94),
        actions: [
          LuciAppBarAction(
            sfSymbol: 'plus',
            materialIcon: Icons.add_rounded,
            tooltip: l10n.addLuciPage,
            onPressed: () => unawaited(_openEditor(context, ref)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: LuciSpacing.sm),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              LuciSpacing.md,
              LuciSpacing.xs,
              LuciSpacing.md,
              LuciSpacing.sm,
            ),
            child: Text(
              l10n.luciWebPagesSubtitle,
              style: LuciTextStyles.cardSubtitle(context),
            ),
          ),
          for (final category in CustomLuciCategory.values)
            ..._buildCategorySection(context, ref, category, pages),
          if (hasMissingDefaults)
            Padding(
              padding: const EdgeInsets.all(LuciSpacing.md),
              child: AdaptiveButton(
                style: AdaptiveButtonStyle.tinted,
                materialIcon: Icons.restore_rounded,
                sfSymbol: const SFSymbol('arrow.counterclockwise'),
                label: l10n.restoreDefaults,
                onPressed: () => unawaited(
                  ref.read(customLuciPagesProvider.notifier).restoreDefaults(),
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _buildCategorySection(
    BuildContext context,
    WidgetRef ref,
    CustomLuciCategory category,
    List<CustomLuciPage> allPages,
  ) {
    final matching = allPages.where((p) => p.category == category).toList();
    if (matching.isEmpty) return const [];
    final tint = tintForCustomLuciCategory(context, category);

    return [
      LuciSectionHeader(labelForCustomLuciCategory(context, category)),
      LuciHubSection(
        tiles: [
          for (final page in matching)
            LuciHubTile(
              icon: iconForCustomLuciPage(page.iconKey),
              iconColor: tint,
              title: page.title,
              subtitle: page.subtitle.isNotEmpty
                  ? '${page.subtitle}\n${page.path}'
                  : page.path,
              subtitleMaxLines: 2,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AdaptiveButton.icon(
                    icon: Icons.edit_outlined,
                    iconSize: 18,
                    style: AdaptiveButtonStyle.plain,
                    iconColor: Theme.of(context).colorScheme.onSurfaceVariant,
                    semanticLabel: context.l10n.editLuciPage,
                    onPressed: () =>
                        unawaited(_openEditor(context, ref, existing: page)),
                  ),
                  AdaptiveButton.icon(
                    icon: Icons.delete_outline_rounded,
                    iconSize: 18,
                    style: AdaptiveButtonStyle.plain,
                    iconColor: Theme.of(context).colorScheme.error,
                    semanticLabel: context.l10n.remove,
                    onPressed: () =>
                        unawaited(_confirmDelete(context, ref, page)),
                  ),
                ],
              ),
              onTap: () {
                unawaited(
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => LuciWebViewScreen(page: page),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    ];
  }
}

class _CustomLuciPageEditorSheet extends StatefulWidget {
  const _CustomLuciPageEditorSheet({this.existing});

  final CustomLuciPage? existing;

  @override
  State<_CustomLuciPageEditorSheet> createState() =>
      _CustomLuciPageEditorSheetState();
}

class _CustomLuciPageEditorSheetState
    extends State<_CustomLuciPageEditorSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _subtitleController;
  late final TextEditingController _pathController;
  late CustomLuciCategory _category;
  late String _iconKey;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _subtitleController = TextEditingController(text: existing?.subtitle ?? '');
    _pathController = TextEditingController(text: existing?.path ?? '');
    _category = existing?.category ?? CustomLuciCategory.services;
    _iconKey = existing?.iconKey ?? 'web';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _subtitleController.dispose();
    _pathController.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _titleController.text.trim();
    final path = _pathController.text.trim();
    if (title.isEmpty || path.isEmpty) {
      setState(() => _error = context.l10n.pageValidationRequired);
      return;
    }
    final existing = widget.existing;
    final page = CustomLuciPage(
      id: existing?.id ?? 'custom_${DateTime.now().microsecondsSinceEpoch}',
      title: title,
      subtitle: _subtitleController.text.trim(),
      path: normalizeLuciPath(path),
      category: _category,
      iconKey: _iconKey,
      builtIn: existing?.builtIn ?? false,
    );
    Navigator.of(context).pop(page);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final isEditing = widget.existing != null;

    return AdaptiveFormSheet(
      title: isEditing ? l10n.editLuciPage : l10n.addLuciPage,
      cancelLabel: l10n.cancel,
      confirmLabel: l10n.save,
      onConfirm: _submit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_error != null) ...[
            Text(
              _error!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.error,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: LuciSpacing.sm),
          ],
          AdaptiveTextField(
            controller: _titleController,
            placeholder: l10n.pageTitleLabel,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: l10n.pageTitleLabel),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
          const SizedBox(height: LuciSpacing.sm),
          AdaptiveTextField(
            controller: _pathController,
            placeholder: l10n.pagePathHint,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: l10n.pagePathLabel,
              hintText: l10n.pagePathHint,
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
          const SizedBox(height: LuciSpacing.sm),
          AdaptiveTextField(
            controller: _subtitleController,
            placeholder: l10n.pageSubtitleLabel,
            decoration: InputDecoration(labelText: l10n.pageSubtitleLabel),
          ),
          const SizedBox(height: LuciSpacing.md),
          Text(
            l10n.pageCategoryLabel,
            style: LuciTextStyles.detailLabel(context),
          ),
          const SizedBox(height: LuciSpacing.xs),
          Wrap(
            spacing: LuciSpacing.xs,
            runSpacing: LuciSpacing.xs,
            children: [
              for (final cat in CustomLuciCategory.values)
                AdaptiveChip.choice(
                  label: Text(labelForCustomLuciCategory(context, cat)),
                  selected: _category == cat,
                  onSelected: (_) => setState(() => _category = cat),
                ),
            ],
          ),
          const SizedBox(height: LuciSpacing.md),
          Text(
            l10n.pageIconLabel,
            style: LuciTextStyles.detailLabel(context),
          ),
          const SizedBox(height: LuciSpacing.xs),
          Wrap(
            spacing: LuciSpacing.xs,
            runSpacing: LuciSpacing.xs,
            children: [
              for (final key in CustomLuciPage.availableIconKeys)
                AdaptiveChip.choice(
                  label: Icon(iconForCustomLuciPage(key), size: 18),
                  selected: _iconKey == key,
                  onSelected: (_) => setState(() => _iconKey = key),
                  showCheckmark: false,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
