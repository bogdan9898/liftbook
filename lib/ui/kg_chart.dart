import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/format.dart';
import '../logic/stats.dart';

/// Line chart of one kg value per period, in a card. Tapping a point keeps
/// its value shown until the next tap: a tap on the same point, or on empty
/// chart space, hides it again.
class KgLineChart extends StatefulWidget {
  const KgLineChart({
    super.key,
    required this.title,
    required this.caption,
    required this.period,
    required this.starts,
    required this.values,
    required this.valueText,
    this.closeRange = false,
  });

  final String title;
  final String caption;
  final StatsPeriod period;

  /// First day of each period, oldest first; one point per period.
  final List<DateTime> starts;
  final List<double> values;

  /// What a tapped point shows under its date, e.g. "55 kg × 8".
  final String Function(int index) valueText;

  /// Fit the y axis closely around the values (for body weight, where a
  /// change of 1 kg matters) instead of starting at 80 % of the lowest.
  final bool closeRange;

  @override
  State<KgLineChart> createState() => _KgLineChartState();
}

class _KgLineChartState extends State<KgLineChart> {
  /// Index of the point whose value is shown.
  int? _selected;

  List<DateTime> get starts => widget.starts;

  @override
  void didUpdateWidget(KgLineChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Another grouping or other data: the index would point elsewhere.
    if (oldWidget.period != widget.period ||
        oldWidget.starts.length != widget.starts.length) {
      _selected = null;
    }
  }

  void _onTap(FlTouchEvent event, int? index) {
    if (event is! FlTapUpEvent) return;
    setState(
      () => _selected = (index == null || index == _selected) ? null : index,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final weights = widget.values;
    final maxValue = weights.fold<double>(0, math.max);
    final minValue = weights.fold<double>(maxValue, math.min);
    final double minY, maxY;
    if (widget.closeRange) {
      // At least 2 kg of room, so a steady weight isn't drawn as noise.
      final pad = math.max(1.0, (maxValue - minValue) * 0.25);
      minY = math.max(0, (minValue - pad).floorToDouble());
      maxY = (maxValue + pad).ceilToDouble();
    } else {
      maxY = maxValue == 0 ? 1.0 : maxValue * 1.15;
      // Start a bit below the lowest weight, so progress (e.g. 47.5 → 55
      // kg) is visible instead of a flat line far above 0.
      minY = _niceFloor(minValue * 0.8);
    }
    final labelStyle = theme.textTheme.labelSmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    // Show at most ~6 labels under the chart so they don't overlap.
    final labelEvery = (starts.length / 6).ceil();
    final tooltipStyle = theme.textTheme.labelMedium?.copyWith(
      color: colors.onInverseSurface,
    );

    final line = LineChartBarData(
      showingIndicators: [?_selected],
      spots: [
        for (var i = 0; i < starts.length; i++)
          FlSpot(i.toDouble(), weights[i]),
      ],
      color: colors.primary,
      barWidth: 3,
      dotData: FlDotData(
        getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
          radius: 4,
          color: colors.primary,
          strokeWidth: 2,
          strokeColor: colors.surface,
        ),
      ),
      belowBarData: BarAreaData(
        show: true,
        color: colors.primary.withValues(alpha: 0.12),
      ),
    );

    final chart = LineChart(
      LineChartData(
        maxY: maxY,
        minY: minY,
        minX: -0.5,
        maxX: starts.length - 0.5,
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: colors.outlineVariant, strokeWidth: 0.5),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              // Skip the top and bottom labels: they sit off the axis grid
              // and crowd the next label.
              getTitlesWidget: (v, meta) =>
                  v == meta.max || (v == meta.min && v != 0)
                  ? const SizedBox.shrink()
                  : SideTitleWidget(
                      meta: meta,
                      child: Text(formatKg(v), style: labelStyle),
                    ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: 1,
              getTitlesWidget: (v, meta) {
                final i = v.round();
                final fromEnd = starts.length - 1 - i;
                if (i < 0 ||
                    i >= starts.length ||
                    fromEnd % labelEvery != 0 ||
                    v != i.toDouble()) {
                  return const SizedBox.shrink();
                }
                return SideTitleWidget(
                  meta: meta,
                  child: Text(
                    formatPeriodShort(starts[i], widget.period),
                    style: labelStyle,
                  ),
                );
              },
            ),
          ),
        ),
        showingTooltipIndicators: [
          if (_selected != null)
            ShowingTooltipIndicators([
              LineBarSpot(line, 0, line.spots[_selected!]),
            ]),
        ],
        lineTouchData: LineTouchData(
          handleBuiltInTouches: false,
          // A tap within ~30 px of a point's column selects it.
          touchSpotThreshold: 30,
          touchCallback: (event, response) =>
              _onTap(event, response?.lineBarSpots?.firstOrNull?.spotIndex),
          touchTooltipData: LineTouchTooltipData(
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipColor: (_) => colors.inverseSurface,
            getTooltipItems: (spots) => [
              for (final s in spots)
                LineTooltipItem(
                  '${formatPeriodShort(starts[s.spotIndex], widget.period)}\n'
                  '${widget.valueText(s.spotIndex)}',
                  tooltipStyle!,
                ),
            ],
          ),
        ),
        lineBarsData: [line],
      ),
    );

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(widget.title, style: theme.textTheme.titleSmall),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 12),
              child: Text(widget.caption, style: labelStyle),
            ),
            SizedBox(height: 200, child: chart),
          ],
        ),
      ),
    );
  }
}

/// Rounds down to a tidy axis start: 37 → 35, 7.3 → 7, 183 → 180.
double _niceFloor(double v) {
  if (v <= 0) return 0;
  final step = v >= 100 ? 10.0 : (v >= 20 ? 5.0 : 1.0);
  return (v / step).floor() * step;
}
