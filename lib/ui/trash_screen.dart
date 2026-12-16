import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/trash.dart';
import '../logic/format.dart';
import 'app.dart';
import 'widgets.dart';

/// Everything deleted in the last [trashKeepDays] days, to restore or to
/// delete for good.
class TrashScreen extends StatelessWidget {
  const TrashScreen({super.key});

  Future<void> _restore(BuildContext context, TrashItem item) async {
    final db = DatabaseScope.of(context);
    try {
      await db.restoreTrash(item.id);
      if (context.mounted) showMessage(context, 'Restored ${item.title}');
    } on RestoreConflict catch (e) {
      if (context.mounted) showMessage(context, e.message);
    }
  }

  Future<void> _deleteForever(BuildContext context, TrashItem item) async {
    final db = DatabaseScope.of(context);
    final ok = await confirmTyped(
      context,
      title: 'Delete for good?',
      message:
          '${item.title} (${item.detail}) can\'t be restored after '
          'this.',
      action: 'Delete',
    );
    if (ok) await db.deleteTrashForever(item.id);
  }

  Future<void> _empty(BuildContext context, int count) async {
    final db = DatabaseScope.of(context);
    final ok = await confirmTyped(
      context,
      title: 'Empty Recently deleted?',
      message: 'All ${plural(count, 'item')} will be gone for good.',
      action: 'Empty',
    );
    if (ok) await db.emptyTrash();
  }

  @override
  Widget build(BuildContext context) {
    final db = DatabaseScope.of(context);
    final theme = Theme.of(context);
    return StreamBuilder<List<TrashItem>>(
      stream: db.watchTrash(),
      builder: (context, snapshot) {
        final items = snapshot.data;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Recently deleted'),
            actions: [
              if (items != null && items.isNotEmpty)
                TextButton(
                  onPressed: () => _empty(context, items.length),
                  child: const Text('Empty'),
                ),
            ],
          ),
          body: switch (items) {
            null => const SizedBox.shrink(),
            [] => const EmptyState(
              icon: Icons.delete_outline,
              text:
                  'Nothing deleted in the last $trashKeepDays days.\n'
                  'Deleted sessions, machines, sets and weights stay here '
                  'for $trashKeepDays days.',
            ),
            _ => ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Text(
                    'Deleted things stay here for $trashKeepDays days, '
                    'then they are gone for good.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                for (final item in items)
                  ListTile(
                    title: Text(item.title),
                    subtitle: Text(
                      '${item.detail}\n'
                      'Deleted ${formatDayTime(item.deletedAt)} · '
                      '${_daysLeft(item)}',
                    ),
                    isThreeLine: true,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: () => _restore(context, item),
                          child: const Text('Restore'),
                        ),
                        IconButton(
                          tooltip: 'Delete for good',
                          icon: const Icon(Icons.delete_forever_outlined),
                          onPressed: () => _deleteForever(context, item),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          },
        );
      },
    );
  }

  /// "gone in 30 days" right after deleting, "gone in 1 day" on the last.
  static String _daysLeft(TrashItem item) {
    final gone = item.deletedAt.add(const Duration(days: trashKeepDays));
    final days = (gone.difference(DateTime.now()).inMinutes / (24 * 60))
        .ceil()
        .clamp(1, trashKeepDays);
    return 'gone in ${plural(days, 'day')}';
  }
}
