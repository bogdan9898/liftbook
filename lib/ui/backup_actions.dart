import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/backup.dart';
import '../data/database.dart';
import '../data/saved_backups.dart';
import 'app.dart';
import 'widgets.dart';

/// Android's Save/Open document dialogs (see MainActivity.kt).
const _files = MethodChannel('liftbook/files');

/// Asks where to save, then writes [backup] (all data if null) there.
Future<void> exportBackup(BuildContext context, {Backup? backup}) async {
  final db = DatabaseScope.of(context);
  try {
    final data = backup ?? await db.exportBackup();
    final today = const DayConverter().toSql(AppDatabase.dayOf(DateTime.now()));
    final saved = await _files.invokeMethod<bool>('saveText', {
      'name': 'liftbook-$today.json',
      'text': data.toJson(),
    });
    if (saved == true && context.mounted) {
      showMessage(context, 'Exported ${data.summary}');
    }
  } on PlatformException catch (e) {
    if (context.mounted) showMessage(context, "Couldn't export: ${e.message}");
  }
}

/// Asks for a backup file and replaces all data with it (see
/// [replaceAllData]).
Future<void> importBackup(BuildContext context) async {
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
  if (!context.mounted) return;
  await replaceAllData(
    context,
    backup,
    what: "the backup's",
    safetyKind: SavedBackupKind.beforeImport,
    done: 'Imported',
  );
}

/// After a typed confirmation, saves a copy of the current data (kept in
/// Automatic backups), replaces all data with [backup] and offers Undo,
/// which puts that copy back.
Future<void> replaceAllData(
  BuildContext context,
  Backup backup, {
  required String what,
  required SavedBackupKind safetyKind,
  required String done,
}) async {
  final db = DatabaseScope.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final current = await db.exportBackup();
  if (!context.mounted) return;
  final ok = await confirmTyped(
    context,
    title: 'Replace all data?',
    message: current.isEmpty
        ? 'Load $what ${backup.summary}?'
        : 'Your ${current.summary} will be replaced by $what '
              '${backup.summary}.\n\n'
              'A copy of your current data is kept in Automatic backups, '
              'and you can undo this right after.',
    action: 'Replace',
    word: 'replace',
  );
  if (!ok) return;
  final copyId = await db.saveSafetyCopy(safetyKind);
  await db.replaceWithBackup(backup);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('$done ${backup.summary}'),
        duration: const Duration(seconds: 10),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async =>
              db.replaceWithBackup(await db.savedBackup(copyId)),
        ),
      ),
    );
}
