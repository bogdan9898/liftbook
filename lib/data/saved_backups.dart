import 'package:drift/drift.dart';

import 'backup.dart';
import 'database.dart';

/// How many daily backups the app keeps (the newest ones).
const dailyBackupsKept = 7;

/// How many copies made before an import or a restore are kept, per kind.
const safetyCopiesKept = 5;

/// Copies of all data that the app makes by itself and keeps in its own
/// database. They protect against mistakes in the app (a wrong import, a
/// delete); they don't survive uninstalling the app or clearing its data,
/// so exporting a backup file now and then still matters.
extension SavedBackupsDatabase on AppDatabase {
  Stream<List<SavedBackup>> watchSavedBackups() => (select(
    savedBackups,
  )..orderBy([(b) => OrderingTerm.desc(b.createdAt)])).watch();

  /// Makes today's daily backup unless there already is one (or there is
  /// no data yet), then keeps only the newest [dailyBackupsKept].
  Future<void> makeDailyBackup(DateTime now) => transaction(() async {
    final startOfDay = DateTime(now.year, now.month, now.day);
    final today =
        await (select(savedBackups)..where(
              (b) =>
                  b.kind.equalsValue(SavedBackupKind.daily) &
                  b.createdAt.isBiggerOrEqualValue(startOfDay),
            ))
            .get();
    if (today.isNotEmpty) return;
    final backup = await exportBackup();
    if (backup.isEmpty) return;
    await _save(SavedBackupKind.daily, backup, now);
    await _keepNewest(SavedBackupKind.daily, dailyBackupsKept);
  });

  /// Saves a copy of all data before it gets replaced. Returns its id.
  Future<int> saveSafetyCopy(SavedBackupKind kind) => transaction(() async {
    final id = await _save(kind, await exportBackup(), DateTime.now());
    await _keepNewest(kind, safetyCopiesKept);
    return id;
  });

  Future<Backup> savedBackup(int id) async {
    final row = await (select(
      savedBackups,
    )..where((b) => b.id.equals(id))).getSingle();
    return Backup.parse(row.json);
  }

  Future<int> _save(SavedBackupKind kind, Backup backup, DateTime at) =>
      into(savedBackups).insert(
        SavedBackupsCompanion.insert(
          createdAt: at,
          kind: kind,
          summary: backup.summary,
          json: backup.toJson(exported: at),
        ),
      );

  Future<void> _keepNewest(SavedBackupKind kind, int count) async {
    final all =
        await (select(savedBackups)
              ..where((b) => b.kind.equalsValue(kind))
              ..orderBy([(b) => OrderingTerm.desc(b.createdAt)]))
            .get();
    final old = [for (final b in all.skip(count)) b.id];
    if (old.isEmpty) return;
    await (delete(savedBackups)..where((b) => b.id.isIn(old))).go();
  }
}
