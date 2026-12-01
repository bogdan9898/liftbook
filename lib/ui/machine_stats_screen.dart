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
        _WeightChart(periods: charted, period: _period, caption: chartCaption),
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
      trailing: Text(
        formatBestSet(stats.heaviestKg, stats.repsAtHeaviest),
        style: theme.textTheme.titleSmall,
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

/// Line chart of the heaviest weight per period. Tapping a point keeps its
/// best set shown until the next tap: a tap on the same point, or on empty
/// chart space, hides it again.
class _WeightChart extends StatefulWidget {
  const _WeightChart({
    required this.periods,
    required this.period,
    required this.caption,
  });

  final List<PeriodStats> periods;
  final StatsPeriod period;
  final String caption;

  @override
  State<_WeightChart> createState() => _WeightChartState();
}

class _WeightChartState extends State<_WeightChart> {
  /// Index in [_WeightChart.periods] of the point whose value is shown.
  int? _selected;

  List<PeriodStats> get periods => widget.periods;

  @override
  void didUpdateWidget(_WeightChart oldWidget) {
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
    final weights = [for (final p in periods) p.heaviestKg];
    final maxValue = weights.fold<double>(0, math.max);
    final maxY = maxValue == 0 ? 1.0 : maxValue * 1.15;
    // Start a bit below the lowest weight, so progress (e.g. 47.5 → 55 kg)
    // is visible instead of a flat line far above 0.
    final minY = _niceFloor(weights.fold<double>(maxValue, math.min) * 0.8);
    final labelStyle = theme.textTheme.labelSmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    // Show at most ~6 labels under the chart so they don't overlap.
    final labelEvery = (periods.length / 6).ceil();
    final tooltipStyle = theme.textTheme.labelMedium?.copyWith(
      color: colors.onInverseSurface,
    );

    final line = LineChartBarData(
      showingIndicators: [?_selected],
      spots: [
        for (var i = 0; i < periods.length; i++)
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
        maxX: periods.length - 0.5,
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
                    formatPeriodShort(periods[i].start, widget.period),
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
                  '${formatPeriodShort(periods[s.spotIndex].start, widget.period)}\n'
                  '${formatBestSet(periods[s.spotIndex].heaviestKg, periods[s.spotIndex].repsAtHeaviest)}',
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
              child: Text(
                'Heaviest weight (kg)',
                style: theme.textTheme.titleSmall,
              ),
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
