import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../logic/format.dart';
import '../logic/stats.dart';
import 'app.dart';
import 'kg_chart.dart';
import 'weight_form.dart';
import 'widgets.dart';

/// Body weight: one weigh-in per day, shown per day or as the average per
/// week, month or year.
class WeightTab extends StatefulWidget {
  const WeightTab({super.key});

  @override
  State<WeightTab> createState() => _WeightTabState();
}

class _WeightTabState extends State<WeightTab> {
  StatsPeriod _period = StatsPeriod.day;

  @override
  Widget build(BuildContext context) {
    final db = DatabaseScope.of(context);
    return StreamBuilder<List<BodyWeight>>(
      stream: db.watchBodyWeights(),
      builder: (context, snapshot) {
        final weights = snapshot.data;
        final today = AppDatabase.dayOf(DateTime.now());
        final hasToday = weights != null && weights.any((w) => w.day == today);
        return Scaffold(
          appBar: AppBar(title: const Text('Weight')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => showWeightForm(context),
            icon: Icon(hasToday ? Icons.edit_outlined : Icons.add),
            label: Text(hasToday ? "Today's weight" : 'Weight'),
          ),
          body: switch (weights) {
            null => const SizedBox.shrink(),
            [] => const EmptyState(
              icon: Icons.monitor_weight_outlined,
              text:
                  'No weight logged yet.\n'
                  'Tap "Weight" to log what you weigh today.',
            ),
            _ => _body(context, weights, today),
          },
        );
      },
    );
  }

  Widget _body(BuildContext context, List<BodyWeight> weights, DateTime today) {
    final theme = Theme.of(context);
    final periods = groupBodyWeights(weights, _period);
    final isDay = _period == StatsPeriod.day;
    // A month of daily weigh-ins, or a year of weekly/monthly averages.
    final chartCount = isDay ? 30 : 12;
    final charted = periods.sublist(math.max(0, periods.length - chartCount));
    final unit = _period.label.toLowerCase();
    final caption = periods.length > chartCount
        ? 'Last $chartCount ${unit}s weighed'
        : 'Each $unit weighed';

    return ListView(
      padding: const EdgeInsets.only(bottom: 88),
      children: [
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
        KgLineChart(
          title: isDay ? 'Body weight (kg)' : 'Average body weight (kg)',
          caption: caption,
          period: _period,
          starts: [for (final p in charted) p.start],
          values: [for (final p in charted) p.averageKg],
          valueText: (i) => '${formatBodyKg(charted[i].averageKg)} kg',
          closeRange: true,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text('History', style: theme.textTheme.titleMedium),
        ),
        for (final p in periods.reversed)
          isDay
              ? _DayTile(stats: p, today: today)
              : _PeriodTile(stats: p, period: _period),
      ],
    );
  }
}

class _DayTile extends StatelessWidget {
  const _DayTile({required this.stats, required this.today});

  final WeightPeriodStats stats;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(stats.start == today ? 'Today' : formatDay(stats.start)),
      trailing: Text(
        '${formatBodyKg(stats.averageKg)} kg',
        style: Theme.of(context).textTheme.titleSmall,
      ),
      onTap: () => showWeightForm(context, day: stats.start),
    );
  }
}

class _PeriodTile extends StatelessWidget {
  const _PeriodTile({required this.stats, required this.period});

  final WeightPeriodStats stats;
  final StatsPeriod period;

  @override
  Widget build(BuildContext context) {
    final range = stats.days == 1
        ? ''
        : ' · ${formatBodyKg(stats.lowestKg)}–'
              '${formatBodyKg(stats.highestKg)} kg';
    return ListTile(
      title: Text(formatPeriod(stats.start, period)),
      subtitle: Text('Average of ${plural(stats.days, 'day')}$range'),
      trailing: Text(
        '${formatBodyKg(stats.averageKg)} kg',
        style: Theme.of(context).textTheme.titleSmall,
      ),
    );
  }
}
