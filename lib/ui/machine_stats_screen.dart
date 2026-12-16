import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../logic/format.dart';
import '../logic/stats.dart';
import 'app.dart';
import 'kg_chart.dart';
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
              for (final p in machinePeriods)
                ButtonSegment(value: p, label: Text(p.label)),
            ],
            selected: {_period},
            onSelectionChanged: (s) => setState(() => _period = s.first),
          ),
        ),
        const SizedBox(height: 8),
        KgLineChart(
          title: 'Heaviest weight (kg)',
          caption: chartCaption,
          period: _period,
          starts: [for (final p in charted) p.start],
          values: [for (final p in charted) p.heaviestKg],
          valueText: (i) =>
              formatBestSet(charted[i].heaviestKg, charted[i].repsAtHeaviest),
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
