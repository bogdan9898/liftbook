import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../logic/format.dart';
import 'app.dart';
import 'session_screen.dart';
import 'widgets.dart';

class SessionsTab extends StatelessWidget {
  const SessionsTab({super.key});

  Future<void> _open(BuildContext context, DateTime day) async {
    final id = await DatabaseScope.of(context).openSession(day);
    if (!context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => SessionScreen(sessionId: id)),
    );
  }

  Future<void> _pickDay(BuildContext context) async {
    final today = AppDatabase.dayOf(DateTime.now());
    final day = await showDatePicker(
      context: context,
      helpText: 'Session date',
      initialDate: today,
      firstDate: DateTime(2000),
      lastDate: today,
    );
    if (day != null && context.mounted) await _open(context, day);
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
        return Scaffold(
          appBar: AppBar(
            title: const Text('Liftbook'),
            actions: [
              IconButton(
                tooltip: 'Session on another day',
                icon: const Icon(Icons.calendar_month),
                onPressed: () => _pickDay(context),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _open(context, today),
            icon: Icon(hasToday ? Icons.today : Icons.add),
            label: Text(hasToday ? "Today's session" : 'Start today'),
          ),
          body: sessions == null
              ? const SizedBox.shrink()
              : sessions.isEmpty
              ? const EmptyState(
                  icon: Icons.event_note,
                  text:
                      'No sessions yet.\n'
                      'Tap "Start today" when you get to the gym.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 88),
                  itemCount: sessions.length,
                  itemBuilder: (context, i) =>
                      _SessionTile(session: sessions[i], today: today),
                ),
        );
      },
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
