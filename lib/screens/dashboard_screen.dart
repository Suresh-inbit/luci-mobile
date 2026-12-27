import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:luci_mobile/design/luci_design_system.dart';
import 'package:luci_mobile/l10n/failure_text.dart';
import 'package:luci_mobile/utils/uci_values.dart';
import 'package:luci_mobile/models/system_details.dart';
import 'package:luci_mobile/screens/custom_luci_pages_screen.dart';
import 'package:luci_mobile/screens/luci_web_view_screen.dart';
import 'package:luci_mobile/state/app_state.dart';
import 'package:luci_mobile/state/custom_luci_pages_provider.dart';
import 'package:luci_mobile/main.dart';
import 'package:luci_mobile/navigation/luci_tab.dart';
import 'package:luci_mobile/widgets/bento_dashboard_widgets.dart';
import 'package:luci_mobile/widgets/luci_app_bar.dart';
import 'package:luci_mobile/widgets/platform_ui/platform_ui.dart';
import 'package:luci_mobile/widgets/luci_animation_system.dart';
import 'package:luci_mobile/models/glinet_data.dart';
import 'package:luci_mobile/models/router.dart' as model;
import 'package:luci_mobile/utils/wifi_utils.dart';
import 'package:luci_mobile/navigation/tab_bar_inset.dart';
import 'package:luci_mobile/l10n/luci_localizations.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  final ScrollController _wirelessScrollController = ScrollController();
  bool _showWirelessLeftArrow = false;
  bool _showWirelessRightArrow = false;

  final ScrollController _wanScrollController = ScrollController();
  bool _showWanLeftArrow = false;
  bool _showWanRightArrow = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final appState = ref.read(appStateProvider);
      // Logging in has just fetched, or is still fetching; coming back to
      // this tab later still refreshes.
      if (!appState.dashboardFetchIsFresh) appState.fetchDashboardData();
      // Initialize arrows after layout
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _updateWirelessArrows();
        _updateWanArrows();
      });
    });
    _wirelessScrollController.addListener(_updateWirelessArrows);
    _wanScrollController.addListener(_updateWanArrows);
  }

  @override
  void didUpdateWidget(covariant DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateWirelessArrows();
      _updateWanArrows();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateWirelessArrows();
      _updateWanArrows();
    });
  }

  void _updateWirelessArrows() {
    if (!mounted || !_wirelessScrollController.hasClients) return;
    final max = _wirelessScrollController.position.maxScrollExtent;
    final min = _wirelessScrollController.position.minScrollExtent;
    final offset = _wirelessScrollController.offset;
    final showLeft = offset > min + 2;
    final showRight = offset < max - 2;
    // Skip redundant rebuilds - scroll listeners fire on every pixel.
    if (showLeft == _showWirelessLeftArrow &&
        showRight == _showWirelessRightArrow) {
      return;
    }
    setState(() {
      _showWirelessLeftArrow = showLeft;
      _showWirelessRightArrow = showRight;
    });
  }

  void _updateWanArrows() {
    if (!mounted || !_wanScrollController.hasClients) return;
    final max = _wanScrollController.position.maxScrollExtent;
    final min = _wanScrollController.position.minScrollExtent;
    final offset = _wanScrollController.offset;
    final showLeft = offset > min + 2;
    final showRight = offset < max - 2;
    if (showLeft == _showWanLeftArrow && showRight == _showWanRightArrow) {
      return;
    }
    setState(() {
      _showWanLeftArrow = showLeft;
      _showWanRightArrow = showRight;
    });
  }

  @override
  void dispose() {
    _wirelessScrollController.removeListener(_updateWirelessArrows);
    _wirelessScrollController.dispose();
    _wanScrollController.removeListener(_updateWanArrows);
    _wanScrollController.dispose();
    super.dispose();
  }

  String _formatUptime(int seconds) {
    final duration = Duration(seconds: seconds);
    final days = duration.inDays;
    final hours = duration.inHours.remainder(24);
    final minutes = duration.inMinutes.remainder(60);
    final parts = <String>[];
    if (days > 0) parts.add('${days}d');
    if (hours > 0 || days > 0) parts.add('${hours}h');
    parts.add('${minutes}m');
    return parts.join(' ');
  }

  String _formatCpuLoad(
    List<dynamic> load, {
    int? cores,
    bool showRawLoad = false,
  }) {
    if (load.isEmpty) return 'N/A';
    final loadAvg = load[0] / 65536;
    if (cores != null && cores > 0) {
      final percent = (loadAvg / cores * 100).clamp(0, 100).toInt();
      return '$percent%';
    }
    if (showRawLoad) return loadAvg.toStringAsFixed(2);
    final percent = (loadAvg * 100).clamp(0, 100);
    return '${percent.toStringAsFixed(0)}%';
  }

  String _deriveReleaseChannel(Map<String, dynamic>? release) {
    if (release == null || release.isEmpty) {
      return 'stable';
    }

    final buffer = StringBuffer();
    // Check ALL release fields, not just a hardcoded subset
    for (final value in release.values) {
      if (value == null) continue;
      buffer
        ..write(' ')
        ..write(value.toString().toLowerCase());
    }

    final combined = buffer.toString();

    if (combined.contains('snapshot')) {
      return 'snapshot';
    }
    if (combined.contains('beta')) {
      return 'beta';
    }
    // Use pattern matching for 'rc' to avoid false positives on words like "source"
    if (RegExp(r'[\b\-_.]rc[\d\b\-_.]').hasMatch(combined) ||
        combined.contains('-rc') ||
        combined.endsWith('rc')) {
      return 'rc';
    }
    if (combined.contains('testing')) {
      return 'testing';
    }

    return 'stable';
  }

  ({Color background, Color foreground}) _channelColors(String channel) {
    switch (channel) {
      case 'snapshot':
        return (
          background: Colors.orange.withValues(alpha: 0.15),
          foreground: Colors.orange.shade800,
        );
      case 'beta':
        return (
          background: Colors.blue.withValues(alpha: 0.15),
          foreground: Colors.blue.shade800,
        );
      case 'rc':
        return (
          background: Colors.purple.withValues(alpha: 0.15),
          foreground: Colors.purple.shade800,
        );
      case 'testing':
        return (
          background: Colors.amber.withValues(alpha: 0.18),
          foreground: Colors.amber.shade900,
        );
      default:
        return (
          background: Colors.green.withValues(alpha: 0.15),
          foreground: Colors.green.shade800,
        );
    }
  }

  String _channelLabel(String channel) => switch (channel) {
    'snapshot' => context.l10n.releaseSnapshot,
    'beta' => context.l10n.releaseBeta,
    'rc' => context.l10n.releaseCandidate,
    'testing' => context.l10n.releaseTesting,
    _ => context.l10n.releaseStable,
  };

  Widget _buildHeroRouterCard(AppState appState) {
    final boardInfo =
        appState.dashboardData?['boardInfo'] as Map<String, dynamic>?;
    final model = '${boardInfo?['model'] ?? 'N/A'}';
    final release = boardInfo?['release'] as Map<String, dynamic>?;
    final version = '${release?['version'] ?? 'N/A'}';
    final channel = _deriveReleaseChannel(release);
    final channelLabel = _channelLabel(channel);
    final channelColors = _channelColors(channel);
    final details = SystemDetail.of(boardInfo);

    final sysInfo = appState.dashboardData?['sysInfo'] as Map<String, dynamic>?;
    final uptime = sysInfo?['uptime'] as int?;
    final uptimeValue = uptime != null ? _formatUptime(uptime) : 'N/A';

    final cpuLoad = sysInfo?['load'] as List<dynamic>?;
    final glInetData = appState.dashboardData?['glinet'] as GlInetData?;
    final cpuCores = glInetData?.cpuCores;
    double? cpuPercent;
    if (cpuLoad != null && cpuLoad.isNotEmpty) {
      final loadAvg = (cpuLoad[0] as num) / 65536.0;
      cpuPercent = (cpuCores != null && cpuCores > 0
              ? loadAvg / cpuCores * 100
              : loadAvg * 100)
          .clamp(0.0, 100.0);
    }
    final cpuValueText = cpuLoad != null
        ? _formatCpuLoad(
            cpuLoad,
            cores: cpuCores,
            showRawLoad: glInetData != null && cpuCores == null,
          )
        : 'N/A';
    final cpuLabel = glInetData == null
        ? context.l10n.cpuLoad
        : (cpuCores == null ? context.l10n.load : context.l10n.cpu);

    final memMap = sysInfo?['memory'] as Map<String, dynamic>?;
    final totalMem = (memMap?['total'] as num?)?.toInt() ?? 0;
    final freeMem = (memMap?['free'] as num?)?.toInt() ?? 0;
    final bufferedMem = (memMap?['buffered'] as num?)?.toInt() ?? 0;
    final usedMem = (totalMem - freeMem - bufferedMem).clamp(0, totalMem);
    final memoryPercent = totalMem > 0
        ? (usedMem / totalMem * 100).clamp(0.0, 100.0)
        : null;
    final memoryValueText = memoryPercent != null
        ? '${memoryPercent.toStringAsFixed(0)}%'
        : 'N/A';
    final memoryCaption = totalMem > 0
        ? '${(usedMem / (1024 * 1024)).round()} / ${(totalMem / (1024 * 1024)).round()} MB'
        : null;

    final cpuTemp = glInetData?.cpuTemperature;
    final fanActive = glInetData?.fanActive;
    final fanSpeed = glInetData?.fanSpeed;

    return BentoHeroRouterCard(
      model: model,
      version: version,
      channelLabel: channelLabel,
      channelBackground: channelColors.background,
      channelForeground: channelColors.foreground,
      uptimeText: uptimeValue,
      cpuLabel: cpuLabel,
      cpuValueText: cpuValueText,
      cpuPercent: cpuPercent,
      memoryLabel: context.l10n.memory,
      memoryValueText: memoryValueText,
      memoryPercent: memoryPercent,
      memoryCaption: memoryCaption,
      cpuTempText: cpuTemp != null ? '${cpuTemp.toStringAsFixed(1)}\u00B0C' : null,
      fanText: fanActive != null
          ? (fanActive
                ? (fanSpeed == null ? context.l10n.on : '$fanSpeed RPM')
                : context.l10n.off)
          : null,
      details: details,
    );
  }

  Widget _buildTitleWithTimestamp(String title, AppState appState) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }

  Widget _buildRealtimeThroughputCard(AppState appState) {
    final prefs = appState.dashboardPreferences;
    final telemetry = LuciTelemetryColors.of(context);
    final scheme = Theme.of(context).colorScheme;

    // Determine which throughput data to use
    List<double> rxHistory;
    List<double> txHistory;
    double currentRxRate;
    double currentTxRate;
    String? interfaceTag;

    if (!prefs.showAllThroughput && prefs.primaryThroughputInterface != null) {
      final interface = prefs.primaryThroughputInterface!;
      rxHistory = appState.getRxHistoryForInterface(interface);
      txHistory = appState.getTxHistoryForInterface(interface);
      currentRxRate = appState.getCurrentRxRateForInterface(interface);
      currentTxRate = appState.getCurrentTxRateForInterface(interface);
      // On a client-facing interface the router *sends* what clients download.
      if (appState.isClientFacingInterface(interface)) {
        (rxHistory, txHistory) = (txHistory, rxHistory);
        (currentRxRate, currentTxRate) = (currentTxRate, currentRxRate);
      }
      interfaceTag = interface;
    } else {
      rxHistory = appState.rxHistory;
      txHistory = appState.txHistory;
      currentRxRate = appState.currentRxRate;
      currentTxRate = appState.currentTxRate;
    }

    final hasValidData =
        rxHistory.isNotEmpty ||
        txHistory.isNotEmpty ||
        currentRxRate > 0 ||
        currentTxRate > 0;
    final isSwitchingRouter =
        appState.isLoading && appState.dashboardData == null;

    final dlColor = telemetry.download;
    final ulColor = telemetry.upload;

    return Container(
      decoration: LuciCardStyles.bentoDecoration(context),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              LuciSpacing.md,
              14,
              LuciSpacing.md,
              LuciSpacing.sm,
            ),
            child: Row(
              children: [
                Text(
                  context.l10n.liveThroughput,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
                const Spacer(),
                if (interfaceTag != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: telemetry.subtleFill,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      context.l10n.throughputForInterface(interfaceTag),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: LuciSpacing.md),
            child: Row(
              children: [
                Expanded(
                  child: BentoSpeedTile(
                    icon: Icons.arrow_downward_rounded,
                    color: dlColor,
                    label: context.l10n.download,
                    speedText: _formatSpeed(
                      isSwitchingRouter ? 0.0 : currentRxRate,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: BentoSpeedTile(
                    icon: Icons.arrow_upward_rounded,
                    color: ulColor,
                    label: context.l10n.upload,
                    speedText: _formatSpeed(
                      isSwitchingRouter ? 0.0 : currentTxRate,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 4, 0, 0),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 500),
                transitionBuilder: (Widget child, Animation<double> animation) {
                  return FadeTransition(opacity: animation, child: child);
                },
                child: hasValidData && !isSwitchingRouter
                    ? LineChart(
                        key: ValueKey('chart_${appState.selectedRouter?.id}'),
                        LineChartData(
                          gridData: FlGridData(
                            show: true,
                            drawVerticalLine: false,
                            getDrawingHorizontalLine: (_) => FlLine(
                              color: telemetry.cardBorder.withValues(
                                alpha: 0.55,
                              ),
                              strokeWidth: 1,
                              dashArray: const [4, 4],
                            ),
                          ),
                          titlesData: FlTitlesData(show: false),
                          borderData: FlBorderData(show: false),
                          lineTouchData: LineTouchData(
                            touchTooltipData: LineTouchTooltipData(
                              fitInsideVertically: true,
                              getTooltipColor: (LineBarSpot spot) =>
                                  telemetry.cardSurface.withValues(alpha: 0.96),
                              tooltipBorderRadius: BorderRadius.circular(10),
                              tooltipBorder: BorderSide(
                                color: telemetry.cardBorder,
                              ),
                              tooltipPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              getTooltipItems:
                                  (List<LineBarSpot> touchedSpots) {
                                    return touchedSpots.map((barSpot) {
                                      final Color color =
                                          barSpot.bar.gradient?.colors.first ??
                                          barSpot.bar.color ??
                                          scheme.onSurface;
                                      return LineTooltipItem(
                                        _formatSpeed(barSpot.y),
                                        TextStyle(
                                          color: color,
                                          fontWeight: FontWeight.w800,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                        textAlign: TextAlign.left,
                                      );
                                    }).toList();
                                  },
                            ),
                          ),
                          lineBarsData: [
                            _buildLineChartBarData(rxHistory, [
                              dlColor,
                              dlColor.withValues(alpha: 0.72),
                            ]),
                            _buildLineChartBarData(txHistory, [
                              ulColor,
                              ulColor.withValues(alpha: 0.72),
                            ]),
                          ],
                        ),
                        duration: const Duration(milliseconds: 600),
                        curve: Curves.easeInOut,
                      )
                    : Center(
                        key: ValueKey('loading_${appState.selectedRouter?.id}'),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.trending_up_rounded,
                              size: 36,
                              color: scheme.onSurfaceVariant.withValues(
                                alpha: 0.55,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              isSwitchingRouter
                                  ? context.l10n.switchingRouter
                                  : context.l10n.collectingThroughput,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  LineChartBarData _buildLineChartBarData(
    List<double> data,
    List<Color> gradientColors,
  ) {
    // Handle single data point case - show a flat line at that value
    if (data.length == 1) {
      return LineChartBarData(
        spots: [
          FlSpot(0, data[0]),
          FlSpot(1, data[0]), // Duplicate the point to create a flat line
        ],
        isCurved: false, // Don't curve a flat line
        gradient: LinearGradient(colors: gradientColors),
        barWidth: 3,
        isStrokeCapRound: true,
        dotData: FlDotData(
          show: true,
          getDotPainter: (spot, percent, barData, index) {
            return FlDotCirclePainter(
              radius: 3,
              color: gradientColors.first,
              strokeWidth: 0,
            );
          },
        ),
        belowBarData: BarAreaData(
          show: true,
          gradient: LinearGradient(
            colors: gradientColors
                .map((color) => color.withValues(alpha: 0.1))
                .toList(),
          ),
        ),
      );
    }

    // Don't show chart data if we don't have any data points
    if (data.isEmpty) {
      return LineChartBarData(
        spots: [],
        isCurved: true,
        gradient: LinearGradient(colors: gradientColors),
        barWidth: 3,
        isStrokeCapRound: true,
        dotData: FlDotData(show: false),
        belowBarData: BarAreaData(show: false),
      );
    }

    return LineChartBarData(
      spots: data
          .asMap()
          .entries
          .map((e) => FlSpot(e.key.toDouble(), e.value))
          .toList(),
      isCurved: true,
      gradient: LinearGradient(colors: gradientColors),
      barWidth: 3,
      isStrokeCapRound: true,
      dotData: FlDotData(show: false),
      belowBarData: BarAreaData(
        show: true,
        gradient: LinearGradient(
          colors: gradientColors
              .map((color) => color.withValues(alpha: 0.3))
              .toList(),
        ),
      ),
    );
  }

  String _formatSpeed(double bytesPerSecond) {
    // Handle edge cases
    if (bytesPerSecond.isNaN ||
        bytesPerSecond.isInfinite ||
        bytesPerSecond < 0) {
      return '0 bps';
    }

    final bitsPerSecond = bytesPerSecond * 8;
    if (bitsPerSecond < 1_000) return '${bitsPerSecond.toStringAsFixed(0)} bps';
    if (bitsPerSecond < 1_000_000) {
      return '${(bitsPerSecond / 1_000).toStringAsFixed(1)} Kbps';
    }
    return '${(bitsPerSecond / 1_000_000).toStringAsFixed(2)} Mbps';
  }

  Widget _buildWirelessInfoCardContent(
    BuildContext context, {
    required String ssid,
    required bool isEnabled,
    required int? signal,
    required String channel,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final telemetry = LuciTelemetryColors.of(context);
    final accent = isEnabled ? scheme.primary : scheme.onSurfaceVariant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: isEnabled ? 0.14 : 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                Icons.wifi_rounded,
                color: accent,
                size: 16,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                ssid,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 4,
          children: [
            if (signal != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: telemetry.subtleFill,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.network_cell_rounded,
                      size: 12,
                      color: telemetry.healthy,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      '$signal dBm',
                      style: LuciTextStyles.tabularValue(
                        context,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: telemetry.subtleFill,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.settings_input_antenna_rounded,
                    size: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    context.l10n.channelValue(channel),
                    style: LuciTextStyles.tabularValue(
                      context,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildWirelessNetworksCard(AppState appState) {
    final prefs = appState.dashboardPreferences;
    final wirelessRadios =
        appState.dashboardData?['wireless'] as Map<String, dynamic>?;
    final uciWirelessConfig = appState.dashboardData?['uciWirelessConfig'];
    final glInetData = appState.dashboardData?['glinet'] as GlInetData?;

    // Track which interfaces we've already added from runtime data
    final addedInterfaces = <String>{};

    List<Widget> networkCardWidgets = [];

    // First, add interfaces from runtime wireless data
    if (wirelessRadios != null) {
      wirelessRadios.forEach((radioName, radioData) {
        final interfaces = radioData['interfaces'] as List<dynamic>?;
        if (interfaces != null) {
          for (var interface in interfaces) {
            final config = interface['config'] ?? {};
            final iwinfo = interface['iwinfo'] ?? {};
            final ssid = iwinfo['ssid'] ?? config['ssid'] ?? 'N/A';
            if (ssid == 'N/A') continue;

            final deviceName = config['device'] ?? radioName;
            final interfaceId = '$ssid ($deviceName)';
            final uciName = interface['section'] as String?;

            if (uciName != null) {
              addedInterfaces.add(uciName);
            }

            // If preferences are not empty, check if this interface should be shown
            // Empty preferences means show all interfaces by default
            if (prefs.enabledWirelessInterfaces.isNotEmpty &&
                !prefs.enabledWirelessInterfaces.contains(interfaceId)) {
              continue; // Skip this interface
            }

            final isEnabled = !(config['disabled'] as bool? ?? false);
            final glInetRadio = glInetData?.radioForDevice(radioName);
            final channel =
                normalizeWifiChannel(iwinfo['channel']) ??
                normalizeWifiChannel(config['channel']) ??
                normalizeWifiChannel(glInetRadio?.channel) ??
                'N/A';
            final bandStr =
                glInetRadio?.band ?? config['band']?.toString() ?? '';
            final bandLabel = formatWifiBand(bandStr);
            final signal = iwinfo['signal'] as int?;

            networkCardWidgets.add(
              AdaptiveCard(
                margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(
                    color: LuciTelemetryColors.of(context).cardBorder,
                  ),
                ),
                borderRadius: BorderRadius.circular(18),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onLongPress: () {
                    // Navigate to interfaces tab with the specific interface name
                    final appState = ref.read(appStateProvider);
                    appState.requestTab(
                      LuciTab.network,
                      interfaceToScroll: uciName,
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(6.0),
                    child: _buildWirelessInfoCardContent(
                      context,
                      ssid: bandLabel.isNotEmpty ? '$ssid ($bandLabel)' : ssid,
                      isEnabled: isEnabled,
                      signal: signal,
                      channel: channel,
                    ),
                  ),
                ),
              ),
            );
          }
        }
      });
    }

    // Now add disabled interfaces from UCI config that aren't in runtime data
    if (uciWirelessConfig != null) {
      final uciValues = uciSectionsOf(uciWirelessConfig, config: 'wireless');
      final uciRadios = <String, Map>{
        for (final e in uciSections(uciValues, 'wifi-device')) e.key: e.value,
      };
      final uciInterfaces = <String, Map>{
        for (final e in uciSections(uciValues, 'wifi-iface')) e.key: e.value,
      };

      // Add interfaces that aren't in runtime data
      uciInterfaces.forEach((uciName, config) {
        if (!addedInterfaces.contains(uciName)) {
          final ssid = config['ssid'] ?? 'Unnamed';
          final device = uciString(config['device']);
          final interfaceId = '$ssid ($device)';

          // Check if this interface should be shown based on preferences
          if (prefs.enabledWirelessInterfaces.isNotEmpty &&
              !prefs.enabledWirelessInterfaces.contains(interfaceId)) {
            return; // Skip this interface
          }

          final isRadioEnabled = !uciBool(uciRadios[device]?['disabled']);
          final isIfaceEnabled = !uciBool(config['disabled']);
          final isEnabled = isRadioEnabled && isIfaceEnabled;
          final glInetRadio = glInetData?.radioForDevice(device);
          final channel = resolveWifiChannel(
            actual: glInetRadio?.channel,
            configured: uciRadios[device]?['channel'],
          );

          networkCardWidgets.add(
            AdaptiveCard(
              margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(
                  color: LuciTelemetryColors.of(context).cardBorder,
                ),
              ),
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onLongPress: () {
                  // Navigate to interfaces tab with the specific interface name
                  final appState = ref.read(appStateProvider);
                  appState.requestTab(
                    LuciTab.network,
                    interfaceToScroll: uciName,
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(6.0),
                  child: _buildWirelessInfoCardContent(
                    context,
                    ssid: ssid,
                    isEnabled: isEnabled,
                    signal: null, // No signal for disabled interfaces
                    channel: channel,
                  ),
                ),
              ),
            ),
          );
        }
      });
    }

    if (networkCardWidgets.isEmpty) {
      return const SizedBox.shrink();
    }

    List<Widget> rowChildren = [];
    final isScrollable = networkCardWidgets.length > 2;
    for (int i = 0; i < networkCardWidgets.length; i++) {
      if (isScrollable) {
        rowChildren.add(SizedBox(width: 180, child: networkCardWidgets[i]));
      } else {
        rowChildren.add(Expanded(child: networkCardWidgets[i]));
      }
      if (i < networkCardWidgets.length - 1) {
        rowChildren.add(SizedBox(width: isScrollable ? 4 : 8));
      }
    }

    if (isScrollable) {
      return Stack(
        children: [
          SizedBox(
            height: 90,
            child: ListView(
              controller: _wirelessScrollController,
              scrollDirection: Axis.horizontal,
              children: rowChildren,
            ),
          ),
          if (_showWirelessRightArrow)
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              child: IgnorePointer(
                child: Container(
                  width: 28,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Theme.of(context).colorScheme.surface
                            .withValues(alpha: 0),
                        Theme.of(context).colorScheme.surface,
                      ],
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 18,
                    color: Theme.of(context).colorScheme.onSurface
                        .withValues(alpha: 0.45),
                  ),
                ),
              ),
            ),
          if (_showWirelessLeftArrow)
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              child: IgnorePointer(
                child: Container(
                  width: 28,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerRight,
                      end: Alignment.centerLeft,
                      colors: [
                        Theme.of(context).colorScheme.surface
                            .withValues(alpha: 0),
                        Theme.of(context).colorScheme.surface,
                      ],
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 18,
                    color: Theme.of(context).colorScheme.onSurface
                        .withValues(alpha: 0.45),
                  ),
                ),
              ),
            ),
        ],
      );
    } else {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: rowChildren,
      );
    }
  }

  IconData _getInterfaceIcon(String name, String proto) {
    final lower = name.toLowerCase();

    // Check name-based patterns first
    if (lower.contains('wan')) {
      return Icons.public_rounded;
    }
    if (lower.contains('lan')) {
      return Icons.router_rounded;
    }
    if (lower.contains('iot')) {
      return Icons.sensors_rounded;
    }
    if (lower.contains('guest')) {
      return Icons.people_rounded;
    }
    if (lower.contains('dmz')) {
      return Icons.security_rounded;
    }
    if (lower.contains('docker')) {
      return Icons.computer_rounded;
    }
    if (lower.contains('bridge') || lower.startsWith('br-')) {
      return Icons.hub_rounded;
    }
    if (lower.contains('vlan')) {
      return Icons.layers_rounded;
    }
    if (lower.startsWith('eth')) {
      return Icons.cable_rounded;
    }
    if (lower.startsWith('wlan')) {
      return Icons.wifi_rounded;
    }

    // Check protocol-based patterns
    switch (proto) {
      case 'wireguard':
      case 'openvpn':
        return Icons.vpn_key_rounded;
      case 'pppoe':
        return Icons.settings_ethernet_rounded;
      case 'dhcp':
      case 'static':
        return Icons.lan_rounded;
      default:
        return Icons.lan_rounded;
    }
  }

  Widget _buildInterfaceStatusCards(AppState appState) {
    final prefs = appState.dashboardPreferences;
    final interfaces =
        appState.dashboardData?['interfaceDump']?['interface']
            as List<dynamic>?;
    if (interfaces == null || interfaces.isEmpty) {
      return const SizedBox.shrink();
    }

    final wanVpnInterfaces = interfaces.where((item) {
      final interface = item as Map<String, dynamic>;
      final name = interface['interface'] as String? ?? '';

      // Skip loopback interface
      if (name == 'loopback' || name == 'lo') return false;

      // If preferences are empty, show all interfaces by default
      if (prefs.enabledWiredInterfaces.isEmpty) {
        return true; // Show all interfaces when no specific preferences
      }

      // Otherwise, check if this interface is in the enabled list
      return prefs.enabledWiredInterfaces.contains(name);
    }).toList();

    if (wanVpnInterfaces.isEmpty) {
      return const SizedBox.shrink();
    }

    List<Widget> interfaceCardWidgets = [];
    for (var item in wanVpnInterfaces) {
      final interface = item as Map<String, dynamic>;
      final name = interface['interface'] as String? ?? 'N/A';
      final isUp = interface['up'] as bool? ?? false;
      final proto = interface['proto'] as String? ?? '';

      interfaceCardWidgets.add(
        AdaptiveCard(
          margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
              color: LuciTelemetryColors.of(context).cardBorder,
            ),
          ),
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onLongPress: () {
              // Navigate to interfaces tab with the specific interface name
              final appState = ref.read(appStateProvider);
              appState.requestTab(LuciTab.network, interfaceToScroll: name);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: 6.0,
                horizontal: 8.0,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(
                    _getInterfaceIcon(name, proto),
                    color: Theme.of(context).colorScheme.primary,
                    size: 18,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    name.toUpperCase(),
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: isUp
                          ? LuciTelemetryColors.of(context).healthy.withValues(
                              alpha: 0.14,
                            )
                          : LuciTelemetryColors.of(context).critical.withValues(
                              alpha: 0.14,
                            ),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: SizedBox(
                      width: 63,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isUp
                                    ? LuciTelemetryColors.of(context).healthy
                                    : LuciTelemetryColors.of(context).critical,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isUp ? context.l10n.up : context.l10n.down,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: isUp
                                    ? LuciTelemetryColors.of(context).healthy
                                    : LuciTelemetryColors.of(context).critical,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    List<Widget> rowChildren = [];
    final isScrollable = interfaceCardWidgets.length >= 5;
    for (int i = 0; i < interfaceCardWidgets.length; i++) {
      rowChildren.add(Expanded(child: interfaceCardWidgets[i]));
      if (i < interfaceCardWidgets.length - 1) {
        rowChildren.add(const SizedBox(width: 6));
      }
    }

    if (isScrollable) {
      return LayoutBuilder(
        builder: (context, constraints) {
          // 4 cards visible, 3 gaps between them
          final totalSpacing = 6.0 * 3;
          final width = constraints.maxWidth;
          final calculatedCardWidth = (width - totalSpacing) / 4;
          final localRowChildren = <Widget>[];
          for (int i = 0; i < interfaceCardWidgets.length; i++) {
            localRowChildren.add(
              SizedBox(
                width: calculatedCardWidth,
                child: interfaceCardWidgets[i],
              ),
            );
            if (i < interfaceCardWidgets.length - 1) {
              localRowChildren.add(const SizedBox(width: 6));
            }
          }
          return Stack(
            children: [
              SizedBox(
                height: 90,
                child: ListView(
                  controller: _wanScrollController,
                  scrollDirection: Axis.horizontal,
                  children: localRowChildren,
                ),
              ),
              if (_showWanRightArrow)
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    child: Container(
                      width: 28,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            Theme.of(context).colorScheme.surface
                                .withValues(alpha: 0),
                            Theme.of(context).colorScheme.surface,
                          ],
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 18,
                        color: Theme.of(context).colorScheme.onSurface
                            .withValues(alpha: 0.45),
                      ),
                    ),
                  ),
                ),
              if (_showWanLeftArrow)
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    child: Container(
                      width: 28,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerRight,
                          end: Alignment.centerLeft,
                          colors: [
                            Theme.of(context).colorScheme.surface
                                .withValues(alpha: 0),
                            Theme.of(context).colorScheme.surface,
                          ],
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 18,
                        color: Theme.of(context).colorScheme.onSurface
                            .withValues(alpha: 0.45),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      );
    } else {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: rowChildren,
      );
    }
  }

  /// What the router switcher calls [r]: the connected router's hostname,
  /// another's last known one (stale, as it may have changed since), or
  /// else its address.
  static ({String routerTitle, bool isStale}) _routerTitle(
    model.Router r, {
    required bool isSelected,
    required Map<String, dynamic>? boardInfo,
  }) {
    if (isSelected && boardInfo != null) {
      final hostname = boardInfo['hostname']?.toString();
      return (
        routerTitle: (hostname != null && hostname.isNotEmpty)
            ? hostname
            : (r.lastKnownHostname ?? r.ipAddress),
        isStale: false,
      );
    }
    if (r.lastKnownHostname case final known? when known.isNotEmpty) {
      return (routerTitle: known, isStale: true);
    }
    return (routerTitle: r.ipAddress, isStale: false);
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appStateProvider);
    final List<model.Router> routers = appState.routers;
    final model.Router? selected = appState.selectedRouter;
    final boardInfo =
        appState.dashboardData?['boardInfo'] as Map<String, dynamic>?;
    final hostname = boardInfo?['hostname']?.toString();
    final headerText = (hostname != null && hostname.isNotEmpty)
        ? hostname
        : (selected?.ipAddress ?? context.l10n.loading);
    // iOS lays the dashboard out as Health lays out its summaries: flat
    // tiles on the grouped background.
    final grouped = PlatformUiCapabilities.isIOS
        ? CupertinoColors.systemGroupedBackground.resolveFrom(context)
        : null;
    return Scaffold(
      backgroundColor: grouped,
      appBar: LuciAppBar(
        backgroundColor: grouped?.withValues(alpha: 0.94),
        centerTitle: true,
        title: null, // Always use titleWidget now
        titleWidget: routers.length > 1 && PlatformUiCapabilities.isIOS
            ? AdaptiveTitleMenu<String>(
                // Named as its checked choice in the menu: until the board
                // info arrives, the saved hostname rather than the address.
                title: selected == null
                    ? headerText
                    : _routerTitle(
                        selected,
                        isSelected: true,
                        boardInfo: boardInfo,
                      ).routerTitle,
                menuTitle: context.l10n.selectRouter,
                value: selected?.id,
                choices: [
                  for (final r in routers)
                    AdaptiveFormChoice(
                      r.id,
                      _routerTitle(
                        r,
                        isSelected: r.id == selected?.id,
                        boardInfo: boardInfo,
                      ).routerTitle,
                      subtitle: r.ipAddress,
                    ),
                ],
                onChanged: (id) async {
                  if (id != selected?.id && mounted) {
                    await appState.selectRouter(id, context: context);
                  }
                },
              )
            : routers.length > 1
            ? Center(
                child: Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                      width: 1.1,
                    ),
                  ),
                  constraints: const BoxConstraints(minHeight: 36),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () async {
                        final selectedId = await showModalBottomSheet<String>(
                          context: context,
                          isScrollControlled: false,
                          backgroundColor: Theme.of(context)
                              .colorScheme
                              .surface,
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(18),
                            ),
                          ),
                          builder: (context) {
                            return SafeArea(
                              child: Padding(
                                padding: const EdgeInsets.only(
                                  top: 12,
                                  left: 8,
                                  right: 8,
                                  bottom: 8,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Center(
                                      child: Container(
                                        width: 40,
                                        height: 4,
                                        margin: const EdgeInsets.only(
                                          bottom: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .outlineVariant,
                                          borderRadius: BorderRadius.circular(
                                            2,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12.0,
                                        vertical: 4,
                                      ),
                                      child: Center(
                                        child: Text(
                                          context.l10n.selectRouter,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                    ),
                                    const Divider(height: 16),
                                    ...routers.map((r) {
                                      final isSelected = r.id == selected?.id;
                                      final (
                                        :routerTitle,
                                        :isStale,
                                      ) = _routerTitle(
                                        r,
                                        isSelected: isSelected,
                                        boardInfo: boardInfo,
                                      );
                                      return ListTile(
                                        leading: Icon(
                                          Icons.router,
                                          color: isSelected
                                              ? Theme.of(context)
                                                    .colorScheme
                                                    .primary
                                              : Theme.of(context)
                                                    .colorScheme
                                                    .onSurfaceVariant,
                                        ),
                                        title: Tooltip(
                                          message: isStale
                                              ? context
                                                    .l10n
                                                    .lastKnownHostnameWarning
                                              : '',
                                          child: Text(
                                            routerTitle,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium
                                                ?.copyWith(
                                                  fontWeight: FontWeight.bold,
                                                  color: isStale
                                                      ? Theme.of(context)
                                                            .colorScheme
                                                            .onSurfaceVariant
                                                            .withValues(
                                                              alpha: 0.7,
                                                            )
                                                      : Theme.of(context)
                                                            .colorScheme
                                                            .onSurface,
                                                ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        subtitle: Text(
                                          r.ipAddress,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                        trailing: isSelected
                                            ? Icon(
                                                Icons.check_circle,
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .primary,
                                              )
                                            : null,
                                        selected: isSelected,
                                        selectedTileColor: Theme.of(context)
                                            .colorScheme
                                            .primary
                                            .withValues(alpha: 0.07),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        onTap: () =>
                                            Navigator.of(context).pop(r.id),
                                      );
                                    }),
                                    const SizedBox(height: 8),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                        if (selectedId != null &&
                            selectedId != selected?.id &&
                            context.mounted) {
                          await appState.selectRouter(
                            selectedId,
                            context: context,
                          );
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.only(
                          left: 16.0,
                          right: 8.0,
                          top: 4.0,
                          bottom: 4.0,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              headerText,
                              style:
                                  Theme.of(context)
                                      .appBarTheme
                                      .titleTextStyle ??
                                  Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: Theme.of(context)
                                            .appBarTheme
                                            .titleTextStyle
                                            ?.color,
                                      ),
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.arrow_drop_down,
                              size: 20,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              )
            : _buildTitleWithTimestamp(headerText, appState),
      ),
      body: Stack(children: [_buildBody(appState)]),
    );
  }

  Widget _buildQuickPagesStrip() {
    final pages = ref.watch(customLuciPagesProvider);
    return BentoQuickPagesStrip(
      pages: pages,
      onOpenPage: (page) {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => LuciWebViewScreen(page: page),
          ),
        );
      },
      onManage: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const CustomLuciPagesScreen(),
          ),
        );
      },
    );
  }

  Widget _buildBody(AppState appState) {
    final failure = appState.appFailure;
    if (failure != null) {
      return LuciErrorDisplay(
        title: context.l10n.unableToLoadDashboard,
        // Worded here, where there is a BuildContext to look it up with.
        message: appFailureText(context, failure),
        actionLabel: context.l10n.retryConnection,
        onAction: () => appState.fetchDashboardData(),
        icon: Icons.wifi_off_rounded,
      );
    }

    if (appState.isDashboardLoading && appState.dashboardData == null) {
      return const LuciLoadingWidget();
    }

    if (appState.dashboardData == null) {
      return LuciEmptyState(
        title: context.l10n.noDataAvailable,
        message: context.l10n.noDashboardDataDescription,
        icon: Icons.dashboard_outlined,
        actionLabel: context.l10n.fetchData,
        onAction: () => appState.fetchDashboardData(),
      );
    }

    return AdaptiveRefreshIndicator(
      onRefresh: () => appState.fetchDashboardData(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isLandscape =
              MediaQuery.of(context).orientation == Orientation.landscape;
          final bottomPad = 24.0 + TabBarInset.of(context);

          if (isLandscape) {
            final landscapeContent = [
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _buildHeroRouterCard(appState)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 272,
                      child: _buildRealtimeThroughputCard(appState),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _buildQuickPagesStrip(),
              const SizedBox(height: 14),
              _buildWirelessNetworksCard(appState),
              const SizedBox(height: 10),
              _buildInterfaceStatusCards(appState),
              SizedBox(height: bottomPad),
            ];

            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: LuciStaggeredAnimation(
                staggerDelay: const Duration(milliseconds: 45),
                children: landscapeContent,
              ),
            );
          }

          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(16, 10, 16, bottomPad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeroRouterCard(appState),
                const SizedBox(height: 12),
                SizedBox(
                  height: 224,
                  child: _buildRealtimeThroughputCard(appState),
                ),
                const SizedBox(height: 14),
                _buildQuickPagesStrip(),
                const SizedBox(height: 12),
                _buildWirelessNetworksCard(appState),
                const SizedBox(height: 8),
                _buildInterfaceStatusCards(appState),
              ],
            ),
          );
        },
      ),
    );
  }
}
