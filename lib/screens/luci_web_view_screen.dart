import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luci_mobile/design/luci_design_system.dart';
import 'package:luci_mobile/l10n/luci_localizations.dart';
import 'package:luci_mobile/models/custom_luci_page.dart';
import 'package:luci_mobile/state/app_state_provider.dart';
import 'package:luci_mobile/state/router_session.dart';
import 'package:luci_mobile/widgets/custom_luci_page_helpers.dart';
import 'package:luci_mobile/widgets/luci_app_bar.dart';
import 'package:luci_mobile/widgets/platform_ui/platform_ui.dart';
import 'package:luci_mobile/widgets/platform_ui/vocabulary.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

/// Opens a custom LuCI web page inside an authenticated in-app WebView.
///
/// Injects the router session's `sysauth` cookies (`sysauth` plus
/// `sysauth_https` / `sysauth_http`) before loading the target URL so pages
/// like `/cgi-bin/luci/admin/system/led-ctl` and
/// `/cgi-bin/luci/admin/services/cc-auth` open without a second login prompt.
class LuciWebViewScreen extends ConsumerStatefulWidget {
  const LuciWebViewScreen({
    super.key,
    required this.page,
    this.webViewBuilder,
  });

  final CustomLuciPage page;

  /// Optional test seam for rendering a stand-in widget instead of a native
  /// platform WebView.
  final Widget Function(BuildContext context, Uri uri)? webViewBuilder;

  @override
  ConsumerState<LuciWebViewScreen> createState() => _LuciWebViewScreenState();
}

class _LuciWebViewScreenState extends ConsumerState<LuciWebViewScreen> {
  WebViewController? _controller;
  int _progress = 0;
  bool _canGoBack = false;
  bool _canGoForward = false;
  String? _errorMessage;
  String? _loadedSessionKey;
  Uri? _targetUri;

  void _initControllerIfNeeded(RouterSession session, Uri uri) {
    if (widget.webViewBuilder != null || session.reviewerMode || kIsWeb) {
      _targetUri = uri;
      return;
    }
    final sessionKey =
        '${session.routerId}|${session.token}|${uri.toString()}';
    if (_loadedSessionKey == sessionKey && _controller != null) return;

    _loadedSessionKey = sessionKey;
    _targetUri = uri;
    _errorMessage = null;
    _progress = 10;

    final controller = WebViewController();
    _controller = controller;

    unawaited(_configureAndLoad(controller, session, uri));
  }

  Future<void> _configureAndLoad(
    WebViewController controller,
    RouterSession session,
    Uri uri,
  ) async {
    try {
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      if (!mounted) return;
      await controller.setBackgroundColor(
        LuciTelemetryColors.of(context).cardSurface,
      );
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) {
            if (!mounted) return;
            setState(() => _progress = progress);
          },
          onPageStarted: (_) {
            if (!mounted) return;
            setState(() {
              _errorMessage = null;
            });
          },
          onPageFinished: (_) {
            unawaited(_refreshHistoryState(controller));
          },
          onWebResourceError: (error) {
            if (!mounted) return;
            if (error.isForMainFrame ?? true) {
              setState(() {
                _errorMessage = error.description;
                _progress = 100;
              });
            }
          },
          onSslAuthError: (SslAuthError request) {
            final platformError = request.platform;
            // Allow self-signed certificates strictly for the connected router.
            final isRouterHost =
                session.useHttps &&
                platformError is AndroidSslAuthError &&
                Uri.tryParse(platformError.url)?.host == uri.host;
            if (isRouterHost) {
              unawaited(request.proceed());
            } else {
              unawaited(request.cancel());
            }
          },
        ),
      );
      await _injectSessionCookies(session, uri);
      await controller.loadRequest(uri);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _progress = 100;
      });
    }
  }

  Future<void> _injectSessionCookies(RouterSession session, Uri uri) async {
    final cookieManager = WebViewCookieManager();
    final host = uri.host;
    if (host.isEmpty) return;

    await cookieManager.setCookie(
      WebViewCookie(
        name: 'sysauth',
        value: session.sysauth,
        domain: host,
        path: '/',
      ),
    );
    await cookieManager.setCookie(
      WebViewCookie(
        name: session.useHttps ? 'sysauth_https' : 'sysauth_http',
        value: session.sysauth,
        domain: host,
        path: '/',
      ),
    );
  }

  Future<void> _refreshHistoryState(WebViewController controller) async {
    final back = await controller.canGoBack();
    final forward = await controller.canGoForward();
    if (!mounted) return;
    setState(() {
      _canGoBack = back;
      _canGoForward = forward;
      _progress = 100;
    });
  }

  Future<void> _reload(RouterSession session, Uri uri) async {
    final controller = _controller;
    if (controller == null) return;
    setState(() {
      _errorMessage = null;
      _progress = 10;
    });
    await _injectSessionCookies(session, uri);
    await controller.loadRequest(uri);
  }

  Future<void> _openExternally(Uri uri) async {
    final opened = await launchUrlString(
      uri.toString(),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      AdaptiveSnackBar.show(
        context,
        message: context.l10n.couldNotOpenRepository,
        type: AdaptiveSnackBarType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final session = ref.watch(sessionProvider);
    final grouped = PlatformUiCapabilities.isIOS
        ? CupertinoColors.systemGroupedBackground.resolveFrom(context)
        : null;

    if (session == null) {
      return Scaffold(
        backgroundColor: grouped,
        appBar: LuciAppBar(
          title: widget.page.title,
          showBack: true,
          backgroundColor: grouped?.withValues(alpha: 0.94),
        ),
        body: LuciEmptyState(
          title: l10n.luciWebPages,
          message: l10n.noDashboardDataDescription,
          icon: iconForCustomLuciPage(widget.page.iconKey),
        ),
      );
    }

    final uri = buildLuciPageUri(
      ipAddress: session.ipAddress,
      useHttps: session.useHttps,
      path: widget.page.path,
    );
    _initControllerIfNeeded(session, uri);

    final telemetry = LuciTelemetryColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final showProgress =
        widget.webViewBuilder == null &&
        !session.reviewerMode &&
        _progress > 0 &&
        _progress < 100;

    return Scaffold(
      backgroundColor: grouped,
      appBar: LuciAppBar(
        title: widget.page.title,
        showBack: true,
        backgroundColor: grouped?.withValues(alpha: 0.94),
        actions: [
          LuciAppBarAction(
            sfSymbol: 'arrow.clockwise',
            materialIcon: Icons.refresh_rounded,
            tooltip: l10n.retry,
            onPressed: () {
              if (_controller != null) {
                unawaited(_reload(session, uri));
              }
            },
          ),
          LuciAppBarAction(
            sfSymbol: 'safari',
            materialIcon: Icons.open_in_browser_rounded,
            tooltip: l10n.openInBrowser,
            onPressed: () => unawaited(_openExternally(uri)),
          ),
        ],
      ),
      body: Column(
        children: [
          if (showProgress)
            Container(
              height: 3,
              width: double.infinity,
              color: telemetry.subtleFill,
              alignment: Alignment.centerLeft,
              child: AnimatedFractionallySizedBox(
                duration: const Duration(milliseconds: 180),
                widthFactor: (_progress / 100).clamp(0.05, 1.0),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [scheme.primary, scheme.secondary],
                    ),
                  ),
                ),
              ),
            ),
          Expanded(child: _buildContent(context, session, uri)),
          if (widget.webViewBuilder == null && !session.reviewerMode)
            _buildBottomBar(context, session, uri),
        ],
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    RouterSession session,
    Uri uri,
  ) {
    final l10n = context.l10n;
    if (widget.webViewBuilder != null) {
      return widget.webViewBuilder!(context, uri);
    }

    if (session.reviewerMode || kIsWeb) {
      return _buildPreviewCard(context, session, uri);
    }

    if (_errorMessage != null) {
      return LuciErrorDisplay(
        title: l10n.webViewLoadError,
        message: '$_errorMessage\n\n${uri.toString()}',
        actionLabel: l10n.retry,
        onAction: () => unawaited(_reload(session, uri)),
        icon: Icons.public_off_rounded,
      );
    }

    final controller = _controller;
    if (controller == null) {
      return const Center(child: AdaptiveProgressIndicator());
    }

    return WebViewWidget(controller: controller);
  }

  Widget _buildPreviewCard(
    BuildContext context,
    RouterSession session,
    Uri uri,
  ) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final telemetry = LuciTelemetryColors.of(context);
    final tint = tintForCustomLuciCategory(context, widget.page.category);
    final cookieName = session.useHttps ? 'sysauth_https' : 'sysauth_http';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(LuciSpacing.md),
      child: Container(
        decoration: LuciCardStyles.heroDecoration(context),
        padding: const EdgeInsets.all(LuciSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: tint.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: tint.withValues(alpha: 0.24)),
                  ),
                  child: Icon(
                    iconForCustomLuciPage(widget.page.iconKey),
                    color: tint,
                    size: 28,
                  ),
                ),
                const SizedBox(width: LuciSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.page.title,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        labelForCustomLuciCategory(
                          context,
                          widget.page.category,
                        ),
                        style: LuciTextStyles.cardSubtitle(context),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: LuciSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(LuciSpacing.md),
              decoration: BoxDecoration(
                color: telemetry.subtleFill,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: telemetry.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.pagePathLabel,
                    style: LuciTextStyles.detailLabel(context),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    uri.toString(),
                    style: LuciTextStyles.tabularValue(
                      context,
                      fontSize: 13,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(height: LuciSpacing.sm),
                  Text(
                    l10n.webViewCookieInfo,
                    style: LuciTextStyles.detailLabel(context),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'sysauth, $cookieName',
                    style: LuciTextStyles.detailValue(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: LuciSpacing.md),
            Text(
              l10n.webViewPreviewNotice,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: LuciSpacing.md),
            AdaptiveButton(
              onPressed: () => unawaited(_openExternally(uri)),
              label: l10n.openInBrowser,
              materialIcon: Icons.open_in_browser_rounded,
              sfSymbol: const SFSymbol('safari'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(
    BuildContext context,
    RouterSession session,
    Uri uri,
  ) {
    final telemetry = LuciTelemetryColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final current = _targetUri ?? uri;

    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: telemetry.cardSurface,
          border: Border(top: BorderSide(color: telemetry.cardBorder)),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: LuciSpacing.sm,
          vertical: LuciSpacing.xs,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            AdaptiveButton.icon(
              icon: Icons.arrow_back_ios_new_rounded,
              style: AdaptiveButtonStyle.plain,
              enabled: _canGoBack,
              iconColor: _canGoBack
                  ? scheme.onSurface
                  : scheme.onSurfaceVariant.withValues(alpha: 0.35),
              semanticLabel: l10n.back,
              onPressed: _canGoBack
                  ? () async {
                      await _controller?.goBack();
                      final c = _controller;
                      if (c != null) await _refreshHistoryState(c);
                    }
                  : null,
            ),
            AdaptiveButton.icon(
              icon: Icons.arrow_forward_ios_rounded,
              style: AdaptiveButtonStyle.plain,
              enabled: _canGoForward,
              iconColor: _canGoForward
                  ? scheme.onSurface
                  : scheme.onSurfaceVariant.withValues(alpha: 0.35),
              semanticLabel: 'Forward',
              onPressed: _canGoForward
                  ? () async {
                      await _controller?.goForward();
                      final c = _controller;
                      if (c != null) await _refreshHistoryState(c);
                    }
                  : null,
            ),
            AdaptiveButton.icon(
              icon: Icons.refresh_rounded,
              style: AdaptiveButtonStyle.plain,
              iconColor: scheme.onSurface,
              semanticLabel: l10n.retry,
              onPressed: () => unawaited(_reload(session, current)),
            ),
            AdaptiveButton.icon(
              icon: Icons.open_in_browser_rounded,
              style: AdaptiveButtonStyle.plain,
              iconColor: scheme.primary,
              semanticLabel: l10n.openInBrowser,
              onPressed: () => unawaited(_openExternally(current)),
            ),
          ],
        ),
      ),
    );
  }
}
