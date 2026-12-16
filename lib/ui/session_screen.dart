import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/trash.dart';
import '../logic/format.dart';
import 'app.dart';
import 'machine_picker.dart';
import 'machine_stats_screen.dart';
import 'set_form.dart';
import 'widgets.dart';

class SessionScreen extends StatelessWidget {
  const SessionScreen({super.key, required this.sessionId});

  final int sessionId;

  Future<void> _addMachine(
    BuildContext context,
    List<EntryWithSets> entries,
  ) async {
    final db = DatabaseScope.of(context);
    final machineId = await pickMachine(
      context,
      exclude: {for (final e in entries) e.machine.id},
    );
    if (machineId == null || !context.mounted) return;
    final entryId = await db.addMachineToSession(sessionId, machineId);
    if (!context.mounted) return;
    // Go straight to the first set: that's what you do next at the gym.
    await _addSet(context, entryId, machineId);
  }

  Future<void> _changeDay(BuildContext context, Session session) async {
    final db = DatabaseScope.of(context);
    final today = AppDatabase.dayOf(DateTime.now());
    final day = await showDatePicker(
      context: context,
      helpText: 'Move session to',
      initialDate: session.day.isAfter(today) ? today : session.day,
      firstDate: DateTime(2000),
      lastDate: today,
    );
    if (day == null || !context.mounted) return;
    try {
      await db.changeSessionDay(session.id, day);
    } on DayTakenException catch (e) {
      if (context.mounted) {
        showMessage(
          context,
          'There is already a session on ${formatDay(e.day)}.',
        );
      }
    }
  }

  Future<void> _delete(BuildContext context, Session session) async {
    final db = DatabaseScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await confirmTyped(
      context,
      title: 'Delete this session?',
      message:
          'All machines and sets of ${formatDay(session.day)} will be '
          'deleted.',
      action: 'Delete',
    );
    if (!ok) return;
    final trashId = await db.trashSession(session.id);
    showDeleted(messenger, db, 'Session deleted', trashId);
    if (context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final db = DatabaseScope.of(context);
    return StreamBuilder<Session?>(
      stream: db.watchSession(sessionId),
      builder: (context, sessionSnap) {
        final session = sessionSnap.data;
        return StreamBuilder<List<EntryWithSets>>(
          stream: db.watchEntries(sessionId),
          builder: (context, entriesSnap) {
            final entries = entriesSnap.data;
            final volume =
                entries?.fold<double>(0, (sum, e) => sum + e.volumeKg) ?? 0;
            final setCount =
                entries?.fold<int>(0, (sum, e) => sum + e.sets.length) ?? 0;
            return Scaffold(
              appBar: AppBar(
                title: session == null
                    ? null
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(formatDay(session.day)),
                          if (setCount > 0)
                            Text(
                              '${plural(setCount, 'set')} · '
                              '${formatVolume(volume)} kg total',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                        ],
                      ),
                actions: [
                  if (session != null)
                    PopupMenuButton<String>(
                      tooltip: 'More',
                      onSelected: (action) {
                        if (action == 'day') _changeDay(context, session);
                        if (action == 'delete') _delete(context, session);
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'day',
                          child: ListTile(
                            leading: Icon(Icons.calendar_month),
                            title: Text('Change date'),
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: ListTile(
                            leading: Icon(Icons.delete_outline),
                            title: Text('Delete session'),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              floatingActionButton: entries == null
                  ? null
                  : FloatingActionButton.extended(
                      onPressed: () => _addMachine(context, entries),
                      icon: const Icon(Icons.add),
                      label: const Text('Machine'),
                    ),
              body: entries == null
                  ? const SizedBox.shrink()
                  : entries.isEmpty
                  ? const EmptyState(
                      icon: Icons.fitness_center,
                      text:
                          'No machines in this session yet.\n'
                          'Tap "Machine" to log your first sets.',
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 88),
                      children: [for (final e in entries) _EntryCard(entry: e)],
                    ),
            );
          },
        );
      },
    );
  }
}

/// Opens the set dialog prefilled with the last set of this entry (or the
/// last set ever done on the machine) and saves a new set.
Future<void> _addSet(
  BuildContext context,
  int entryId,
  int machineId, {
  WorkoutSet? previous,
}) async {
  final db = DatabaseScope.of(context);
  final last = previous ?? await db.lastSetOfMachine(machineId);
  if (!context.mounted) return;
  final result = await showSetForm(
    context,
    title: 'Add set',
    reps: last?.reps,
    weightKg: last?.weightKg,
  );
  if (result == null) return;
  await db.addSet(entryId, result.$1, result.$2);
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({required this.entry});

  final EntryWithSets entry;

  Future<void> _remove(BuildContext context) async {
    final db = DatabaseScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await confirmTyped(
      context,
      title: 'Remove ${entry.machine.name}?',
      message: entry.sets.isEmpty
          ? 'It has no sets in this session.'
          : 'Its ${plural(entry.sets.length, 'set')} in this session '
                'will be deleted.',
      action: 'Remove',
    );
    if (!ok) return;
    final trashId = await db.trashEntry(entry.entry.id);
    showDeleted(messenger, db, '${entry.machine.name} removed', trashId);
  }

  Future<void> _edit(BuildContext context, WorkoutSet set, int number) async {
    final db = DatabaseScope.of(context);
    final result = await showSetForm(
      context,
      title: 'Edit set $number',
      reps: set.reps,
      weightKg: set.weightKg,
    );
    if (result == null) return;
    await db.updateSet(set.id, result.$1, result.$2);
  }

  Future<void> _deleteSet(BuildContext context, WorkoutSet set) async {
    final db = DatabaseScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await confirmTyped(
      context,
      title: 'Delete this set?',
      message:
          '${formatBestSet(set.weightKg, set.reps)} on '
          '${entry.machine.name}.',
      action: 'Delete',
    );
    if (!ok) return;
    final trashId = await db.trashSet(set.id);
    showDeleted(messenger, db, 'Set deleted', trashId);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final machine = entry.machine;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: CategoryAvatar(machine.category),
            title: Text(machine.name, style: theme.textTheme.titleMedium),
            subtitle: Text(
              entry.sets.isEmpty
                  ? machine.category.label
                  : '${machine.category.label} · ${formatVolume(entry.volumeKg)} kg',
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => MachineStatsScreen(machineId: machine.id),
              ),
            ),
            trailing: IconButton(
              tooltip: 'Remove from session',
              icon: const Icon(Icons.close),
              onPressed: () => _remove(context),
            ),
          ),
          for (var i = 0; i < entry.sets.length; i++)
            _SetRow(
              number: i + 1,
              set: entry.sets[i],
              onEdit: () => _edit(context, entry.sets[i], i + 1),
              onDelete: () => _deleteSet(context, entry.sets[i]),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _addSet(
                  context,
                  entry.entry.id,
                  machine.id,
                  previous: entry.sets.isEmpty ? null : entry.sets.last,
                ),
                icon: const Icon(Icons.add),
                label: const Text('Add set'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SetRow extends StatelessWidget {
  const _SetRow({
    required this.number,
    required this.set,
    required this.onEdit,
    required this.onDelete,
  });

  final int number;
  final WorkoutSet set;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onEdit,
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 4),
        child: Row(
          children: [
            SizedBox(
              width: 56,
              child: Text(
                'Set $number',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${set.reps}',
                      style: theme.textTheme.titleMedium,
                    ),
                    TextSpan(
                      text: ' reps  ×  ',
                      style: theme.textTheme.bodyMedium,
                    ),
                    TextSpan(
                      text: formatKg(set.weightKg),
                      style: theme.textTheme.titleMedium,
                    ),
                    TextSpan(text: ' kg', style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: 'Delete set',
              icon: const Icon(Icons.delete_outline),
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
