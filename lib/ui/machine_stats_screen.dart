import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../logic/format.dart';
import '../logic/stats.dart';
import 'app.dart';
import 'machine_form.dart';
import 'session_screen.dart';
import 'widgets.dart';

/// How many periods the charts show (the list below shows all of them).
const _chartPeriods = 12;

class MachineStatsScreen extends StatefulWidget {
  const MachineStatsScreen({super.key, required this.machineId});

  final int machineId;

  @override
  State<MachineStatsScreen> createState() => _MachineStatsScreenState();
}

class _MachineStatsScreenState extends State<MachineStatsScreen> {
  StatsPeriod _period = StatsPeriod.day;

  @override
  Widget build(BuildContext context) {
    final db = DatabaseScope.of(context);
    return StreamBuilder<Machine?>(
      stream: db.watchMachine(widget.machineId),
      builder: (context, machineSnap) {
        final machine = machineSnap.data;
        return Scaffold(
          appBar: AppBar(
            title: Text(machine?.name ?? ''),
            actions: [
              if (machine != null) ...[
                IconButton(
                  tooltip: 'Edit machine',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => showMachineForm(context, machine: machine),
                ),
                IconButton(
                  tooltip: 'Delete machine',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await deleteMachineWithConfirm(context, machine) &&
                        context.mounted) {
                      Navigator.pop(context);
                    }
                  },
                ),
              ],
            ],
          ),
          body: machine == null
              ? const SizedBox.shrink()
              : StreamBuilder<List<SetRecord>>(
                  stream: db.watchSetsOfMachine(machine.id),
                  builder: (context, setsSnap) {
                    final sets = setsSnap.data;
                    if (sets == null) return const SizedBox.shrink();
                    return _body(context, machine, sets);
                  },
                ),
        );
      },
    );
  }

  Widget _body(BuildContext context, Machine machine, List<SetRecord> sets) {
    final theme = Theme.of(context);
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Row(
        children: [
          CategoryAvatar(machine.category),
          const SizedBox(width: 12),
          Text(machine.category.label, style: theme.textTheme.titleMedium),
        ],
      ),
    );
    if (sets.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header,
          const Expanded(
            child: EmptyState(
              icon: Icons.bar_chart,
              text:
                  'No sets logged on this machine yet.\n'
                  'Add it to a session to see your progress here.',
            ),
          ),
        ],
      );
    }

    final periods = groupByPeriod(sets, _period);
    final charted = periods.sublist(
      math.max(0, periods.length - _chartPeriods),
    );
    final unit = _period.label.toLowerCase();
    final chartCaption = periods.length > _chartPeriods
        ? 'Last $_chartPeriods ${unit}s with sets'
        : 'Each $unit with sets';

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        header,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<StatsPeriod>(
            showSelectedIcon: false,
            segments: [
              for (final p in StatsPeriod.values)
                ButtonSegment(value: p, label: Text(p.label)),
            ],
            selected: {_period},
            onSelectionChanged: (s) => setState(() => _period = s.first),
          ),
        ),
        const SizedBox(height: 8),
        _ChartCard(
          title: 'Total volume (kg)',
          caption: chartCaption,
          periods: charted,
          period: _period,
          value: (p) => p.volumeKg,
          bars: true,
        ),
        _ChartCard(
          title: 'Heaviest weight (kg)',
          caption: chartCaption,
          periods: charted,
          period: _period,
          value: (p) => p.heaviestKg,
          bars: false,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text('History', style: theme.textTheme.titleMedium),
        ),
        for (final p in periods.reversed)
          _PeriodTile(stats: p, period: _period),
      ],
    );
  }
}

class _PeriodTile extends StatelessWidget {
  const _PeriodTile({required this.stats, required this.period});

  final PeriodStats stats;
  final StatsPeriod period;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sessionId = stats.sessionId;
    return ListTile(
      title: Text(formatPeriod(stats.start, period)),
      subtitle: Text(
        '${plural(stats.setCount, 'set')} · ${plural(stats.repCount, 'rep')}',
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            '${formatVolume(stats.volumeKg)} kg',
            style: theme.textTheme.titleSmall,
          ),
          Text(
            'max ${formatKg(stats.heaviestKg)} kg',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      onTap: sessionId == null
          ? null
          : () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => SessionScreen(sessionId: sessionId),
              ),
            ),
    );
  }
}

class _ChartCard extends StatefulWidget {
  const _ChartCard({
    required this.title,
    required this.caption,
    required this.periods,
    required this.period,
    required this.value,
    required this.bars,
  });

  final String title;
  final String caption;
  final List<PeriodStats> periods;
  final StatsPeriod period;
  final double Function(PeriodStats) value;
  final bool bars;

  @override
  State<_ChartCard> createState() => _ChartCardState();
}

/// Tapping a bar or point keeps its value shown until the next tap: a tap on
/// the same period, or on empty chart space, hides it again.
class _ChartCardState extends State<_ChartCard> {
  /// Index in [_ChartCard.periods] of the period whose value is shown.
  int? _selected;

  List<PeriodStats> get periods => widget.periods;
  StatsPeriod get period => widget.period;
  double value(PeriodStats p) => widget.value(p);
  bool get bars => widget.bars;

  @override
  void didUpdateWidget(_ChartCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Another grouping or other data: the index would point elsewhere.
    if (oldWidget.period != widget.period ||
        oldWidget.periods.length != widget.periods.length) {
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
    final maxValue = periods.map(value).fold<double>(0, math.max);
    final maxY = maxValue == 0 ? 1.0 : maxValue * 1.15;
    // Volume bars start at 0; the weight line starts a bit below the lowest
    // weight, so progress (e.g. 47.5 → 55 kg) is visible.
    final minValue = periods.map(value).fold<double>(maxValue, math.min);
    final minY = bars ? 0.0 : _niceFloor(minValue * 0.8);
    final labelStyle = theme.textTheme.labelSmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    // Show at most ~6 labels under the chart so they don't overlap.
    final labelEvery = (periods.length / 6).ceil();

    final titles = FlTitlesData(
      topTitles: const AxisTitles(),
      rightTitles: const AxisTitles(),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 44,
          // Skip the top label, and the bottom one unless it is 0: they
          // sit off the axis grid and crowd the next label.
          getTitlesWidget: (v, meta) =>
              v == meta.max || (v == meta.min && v != 0)
              ? const SizedBox.shrink()
              : SideTitleWidget(
                  meta: meta,
                  child: Text(_compact(v), style: labelStyle),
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
            final fromEnd = periods.length - 1 - i;
            if (i < 0 ||
                i >= periods.length ||
                fromEnd % labelEvery != 0 ||
                v != i.toDouble()) {
              return const SizedBox.shrink();
            }
            return SideTitleWidget(
              meta: meta,
              child: Text(
                formatPeriodShort(periods[i].start, period),
                style: labelStyle,
              ),
            );
          },
        ),
      ),
    );
    final grid = FlGridData(
      drawVerticalLine: false,
      getDrawingHorizontalLine: (_) =>
          FlLine(color: colors.outlineVariant, strokeWidth: 0.5),
    );
    final tooltipStyle = theme.textTheme.labelMedium?.copyWith(
      color: colors.onInverseSurface,
    );

    String tooltip(int i) =>
        '${formatPeriodShort(periods[i].start, period)}\n'
        '${bars ? formatVolume(value(periods[i])) : formatKg(value(periods[i]))} kg';

    final line = LineChartBarData(
      showingIndicators: [?_selected],
      spots: [
        for (var i = 0; i < periods.length; i++)
          FlSpot(i.toDouble(), value(periods[i])),
      ],
      color: colors.tertiary,
      barWidth: 3,
      dotData: FlDotData(
        getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
          radius: 4,
          color: colors.tertiary,
          strokeWidth: 2,
          strokeColor: colors.surface,
        ),
      ),
      belowBarData: BarAreaData(
        show: true,
        color: colors.tertiary.withValues(alpha: 0.12),
      ),
    );

    final Widget chart = bars
        ? BarChart(
            BarChartData(
              maxY: maxY,
              minY: 0,
              titlesData: titles,
              gridData: grid,
              borderData: FlBorderData(show: false),
              barTouchData: BarTouchData(
                handleBuiltInTouches: false,
                // Count taps anywhere in a bar's column, not only on the bar.
                allowTouchBarBackDraw: true,
                touchCallback: (event, response) =>
                    _onTap(event, response?.spot?.touchedBarGroupIndex),
                touchTooltipData: BarTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipColor: (_) => colors.inverseSurface,
                  getTooltipItem: (group, i, rod, j) =>
                      BarTooltipItem(tooltip(group.x), tooltipStyle!),
                ),
              ),
              barGroups: [
                for (var i = 0; i < periods.length; i++)
                  BarChartGroupData(
                    x: i,
                    showingTooltipIndicators: i == _selected ? [0] : [],
                    barRods: [
                      BarChartRodData(
                        toY: value(periods[i]),
                        // While one bar is selected, fade the others.
                        color: _selected == null || i == _selected
                            ? colors.primary
                            : colors.primary.withValues(alpha: 0.4),
                        backDrawRodData: BackgroundBarChartRodData(
                          show: true,
                          toY: maxY,
                          color: Colors.transparent,
                        ),
                        width: periods.length > 8 ? 12 : 20,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          )
        : LineChart(
            LineChartData(
              showingTooltipIndicators: [
                if (_selected != null)
                  ShowingTooltipIndicators([
                    LineBarSpot(line, 0, line.spots[_selected!]),
                  ]),
              ],
              maxY: maxY,
              minY: minY,
              minX: -0.5,
              maxX: periods.length - 0.5,
              titlesData: titles,
              gridData: grid,
              borderData: FlBorderData(show: false),
              lineTouchData: LineTouchData(
                handleBuiltInTouches: false,
                // A tap anywhere within ~30 px of a point's column selects it.
                touchSpotThreshold: 30,
                touchCallback: (event, response) => _onTap(
                  event,
                  response?.lineBarSpots?.firstOrNull?.spotIndex,
                ),
                touchTooltipData: LineTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipColor: (_) => colors.inverseSurface,
                  getTooltipItems: (spots) => [
                    for (final s in spots)
                      LineTooltipItem(tooltip(s.x.round()), tooltipStyle!),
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
            SizedBox(height: 180, child: chart),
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

/// "950", "1.2k", "15k" for the chart's left axis.
String _compact(double v) {
  if (v >= 10000) return '${(v / 1000).round()}k';
  if (v >= 1000) {
    final k = (v / 100).round() / 10;
    return '${k == k.roundToDouble() ? k.round() : k}k';
  }
  return formatKg(v);
}
