import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../logic/energy.dart';
import '../logic/format.dart';
import '../logic/stats.dart';
import 'app.dart';
import 'backup_actions.dart';
import 'energy_screen.dart';
import 'month_calendar.dart';
import 'saved_backups_screen.dart';
import 'session_screen.dart';
import 'trash_screen.dart';
import 'widgets.dart';

class SessionsTab extends StatefulWidget {
  const SessionsTab({super.key});

  @override
  State<SessionsTab> createState() => _SessionsTabState();
}

class _SessionsTabState extends State<SessionsTab> {
  /// First day of the month shown in the calendar.
  DateTime _month = _thisMonth();

  static DateTime _thisMonth() {
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  Future<void> _openSession(int id) => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => SessionScreen(sessionId: id)),
  );

  void _push(Widget screen) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

  Future<void> _openDay(DateTime day) async {
    final id = await DatabaseScope.of(context).openSession(day);
    if (mounted) await _openSession(id);
  }

  /// A training day opens its session; any other (past) day asks first.
  Future<void> _onDayTap(DateTime day, Map<DateTime, int> sessionOfDay) async {
    final id = sessionOfDay[day];
    if (id != null) return _openSession(id);
    final ok = await confirm(
      context,
      title: 'Log a session?',
      message: 'Start a session on ${formatDay(day)}?',
      action: 'Start',
    );
    if (ok && mounted) await _openDay(day);
  }

  @override
  Widget build(BuildContext context) {
    final db = DatabaseScope.of(context);
    return StreamBuilder<List<SessionSummary>>(
      stream: db.watchSessionSummaries(),
      builder: (context, snapshot) {
        final sessions = snapshot.data;
        final today = AppDatabase.dayOf(DateTime.now());
        final hasToday = sessions?.any((s) => s.day == today) ?? false;
        final isThisMonth = _month == _thisMonth();
        return Scaffold(
          appBar: AppBar(
            title: const Text('Liftbook'),
            actions: [
              if (!isThisMonth)
                TextButton(
                  onPressed: () => setState(() => _month = _thisMonth()),
                  child: const Text('This month'),
                ),
              PopupMenuButton<String>(
                tooltip: 'More',
                onSelected: (action) {
                  if (action == 'export') exportBackup(context);
                  if (action == 'import') importBackup(context);
                  if (action == 'backups') _push(const SavedBackupsScreen());
                  if (action == 'trash') _push(const TrashScreen());
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'export',
                    child: ListTile(
                      leading: Icon(Icons.upload_file),
                      title: Text('Export backup'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'import',
                    child: ListTile(
                      leading: Icon(Icons.download),
                      title: Text('Import backup'),
                    ),
                  ),
                  PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'backups',
                    child: ListTile(
                      leading: Icon(Icons.history),
                      title: Text('Automatic backups'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'trash',
                    child: ListTile(
                      leading: Icon(Icons.delete_outline),
                      title: Text('Recently deleted'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _openDay(today),
            icon: Icon(hasToday ? Icons.today : Icons.add),
            label: Text(hasToday ? "Today's session" : 'Start today'),
          ),
          body: sessions == null
              ? const SizedBox.shrink()
              : _body(context, sessions, today),
        );
      },
    );
  }

  Widget _body(
    BuildContext context,
    List<SessionSummary> sessions,
    DateTime today,
  ) {
    final theme = Theme.of(context);
    final sessionOfDay = {for (final s in sessions) s.day: s.id};
    // Sessions come newest first; keep that order for the month's list.
    final inMonth = [
      for (final s in sessions)
        if (s.day.year == _month.year && s.day.month == _month.month) s,
    ];
    final monthName = formatPeriod(_month, StatsPeriod.month);
    final volume = inMonth.fold<double>(0, (sum, s) => sum + s.volumeKg);

    return ListView(
      padding: const EdgeInsets.only(bottom: 88),
      children: [
        Card(
          margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          // The months slide in and out at the card's edges.
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: MonthCalendar(
              month: _month,
              today: today,
              trainingDays: sessionOfDay.keys.toSet(),
              onMonthChanged: (m) => setState(() => _month = m),
              onDayTap: (day) => _onDayTap(day, sessionOfDay),
            ),
          ),
        ),
        _EnergyTile(sessions: sessions),
        if (sessions.isEmpty)
          const EmptyState(
            icon: Icons.event_note,
            text:
                'No sessions yet.\n'
                'Tap "Start today" when you get to the gym.',
          )
        else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    inMonth.isEmpty
                        ? 'No sessions in $monthName'
                        : '${plural(inMonth.length, 'session')} in $monthName',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                if (volume > 0)
                  Text(
                    '${formatVolume(volume)} kg',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          for (final s in inMonth) _SessionTile(session: s, today: today),
        ],
      ],
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.session, required this.today});

  final SessionSummary session;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isToday = session.day == today;
    final summary = session.machineCount == 0
        ? 'No machines yet'
        : '${plural(session.machineCount, 'machine')} · '
              '${plural(session.setCount, 'set')}';
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: isToday
            ? theme.colorScheme.primary
            : theme.colorScheme.surfaceContainerHighest,
        foregroundColor: isToday
            ? theme.colorScheme.onPrimary
            : theme.colorScheme.onSurfaceVariant,
        child: Text('${session.day.day}'),
      ),
      title: Text(isToday ? 'Today' : formatDay(session.day)),
      subtitle: Text(summary),
      trailing: session.volumeKg > 0
          ? Text(
              '${formatVolume(session.volumeKg)} kg',
              style: theme.textTheme.titleSmall,
            )
          : null,
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => SessionScreen(sessionId: session.id),
        ),
      ),
    );
  }
}

/// "687 kJ lifted": all the energy lifted so far. Opens the energy page.
class _EnergyTile extends StatelessWidget {
  const _EnergyTile({required this.sessions});

  final List<SessionSummary> sessions;

  @override
  Widget build(BuildContext context) {
    final volume = sessions.fold<double>(0, (sum, s) => sum + s.volumeKg);
    if (volume <= 0) return const SizedBox.shrink();
    final count = sessions.where((s) => s.setCount > 0).length;
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: colors.primaryContainer,
          foregroundColor: colors.onPrimaryContainer,
          child: const Icon(Icons.bolt),
        ),
        title: Text('${formatEnergy(joulesFromVolume(volume))} lifted'),
        subtitle: Text('In ${plural(count, 'session')} · what does that mean?'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const EnergyScreen()),
        ),
      ),
    );
  }
}
