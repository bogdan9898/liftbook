import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/backup.dart';
import '../data/database.dart';
import '../logic/format.dart';
import 'app.dart';
import 'widgets.dart';

/// Android's Save/Open document dialogs (see MainActivity.kt).
const _files = MethodChannel('liftbook/files');

String _contents(Backup b) =>
    '${plural(b.machines.length, 'machine')}, '
    '${plural(b.sessions.length, 'session')} and '
    '${plural(b.setCount, 'set')}';

/// Asks where to save, then writes all data there as a JSON backup.
Future<void> exportBackup(BuildContext context) async {
  final db = DatabaseScope.of(context);
  try {
    final backup = await db.exportBackup();
    final today = const DayConverter().toSql(AppDatabase.dayOf(DateTime.now()));
    final saved = await _files.invokeMethod<bool>('saveText', {
      'name': 'liftbook-$today.json',
      'text': backup.toJson(),
    });
    if (saved == true && context.mounted) {
      showMessage(context, 'Exported ${_contents(backup)}');
    }
  } on PlatformException catch (e) {
    if (context.mounted) showMessage(context, "Couldn't export: ${e.message}");
  }
}

/// Asks for a backup file and, after a confirmation, replaces all data
/// with it.
Future<void> importBackup(BuildContext context) async {
  final db = DatabaseScope.of(context);
  final String? text;
  try {
    text = await _files.invokeMethod<String>('openText');
  } on PlatformException catch (e) {
    if (context.mounted) showMessage(context, "Couldn't open: ${e.message}");
    return;
  }
  if (text == null || !context.mounted) return;

  final Backup backup;
  try {
    backup = Backup.parse(text);
  } on FormatException catch (e) {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Can't import this file"),
        content: Text(e.message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    return;
  }

  final current = await db.exportBackup();
  if (!context.mounted) return;
  final hasData = current.machines.isNotEmpty || current.sessions.isNotEmpty;
  final ok = await confirm(
    context,
    title: 'Replace all data?',
    message: hasData
        ? 'Your ${_contents(current)} will be deleted and replaced by the '
              "backup's ${_contents(backup)}.\n\n"
              'Export a backup first if you might want them back.'
        : 'Load ${_contents(backup)} from the backup?',
    action: 'Replace',
    destructive: hasData,
  );
  if (!ok || !context.mounted) return;
  await db.replaceWithBackup(backup);
  if (context.mounted) showMessage(context, 'Imported ${_contents(backup)}');
}
