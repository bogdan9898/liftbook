import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/saved_backups.dart';
import '../logic/format.dart';
import 'app.dart';
import 'backup_actions.dart';

/// The copies of all data the app made by itself: daily, and before each
/// import or restore. Each can be restored or exported to a file.
class SavedBackupsScreen extends StatelessWidget {
  const SavedBackupsScreen({super.key});

  Future<void> _restore(BuildContext context, SavedBackup row) async {
    final backup = await DatabaseScope.of(context).savedBackup(row.id);
    if (!context.mounted) return;
    await replaceAllData(
      context,
      backup,
      what: "this backup's",
      safetyKind: SavedBackupKind.beforeRestore,
      done: 'Restored',
    );
  }

  Future<void> _export(BuildContext context, SavedBackup row) async {
    final backup = await DatabaseScope.of(context).savedBackup(row.id);
    if (context.mounted) await exportBackup(context, backup: backup);
  }

  @override
  Widget build(BuildContext context) {
    final db = DatabaseScope.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Automatic backups')),
      body: StreamBuilder<List<SavedBackup>>(
        stream: db.watchSavedBackups(),
        builder: (context, snapshot) {
          final rows = snapshot.data;
          if (rows == null) return const SizedBox.shrink();
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(
                  'Liftbook copies all your data once a day (the last '
                  '$dailyBackupsKept are kept) and before every import or '
                  'restore (the last $safetyCopiesKept of each).\n\n'
                  'These copies live inside the app: uninstalling it or '
                  'clearing its data removes them too. Export a backup '
                  'file now and then to keep one outside.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (rows.isEmpty)
                const ListTile(title: Text('No automatic backups yet.')),
              for (final row in rows)
                ListTile(
                  title: Text(row.kind.label),
                  subtitle: Text(
                    '${formatDayTime(row.createdAt)}\n${row.summary}',
                  ),
                  isThreeLine: true,
                  trailing: PopupMenuButton<String>(
                    tooltip: 'More',
                    onSelected: (action) {
                      if (action == 'restore') _restore(context, row);
                      if (action == 'export') _export(context, row);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'restore',
                        child: ListTile(
                          leading: Icon(Icons.settings_backup_restore),
                          title: Text('Restore'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'export',
                        child: ListTile(
                          leading: Icon(Icons.upload_file),
                          title: Text('Export to a file'),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
