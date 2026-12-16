import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liftbook/data/backup.dart';
import 'package:liftbook/data/database.dart';
import 'package:liftbook/data/saved_backups.dart';
import 'package:liftbook/data/trash.dart';

void main() {
  late AppDatabase db;
  late int press, row, s1, s2, e1, e2, e3;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    press = await db.addMachine('Leg press', MachineCategory.weight);
    row = await db.addMachine('Cable row', MachineCategory.cables);
    s1 = await db.openSession(DateTime(2026, 12, 1));
    s2 = await db.openSession(DateTime(2026, 12, 3));
    e1 = await db.addMachineToSession(s1, press);
    e2 = await db.addMachineToSession(s1, row);
    e3 = await db.addMachineToSession(s2, press);
    await db.addSet(e1, 10, 100);
    await db.addSet(e1, 8, 110);
    await db.addSet(e1, 6, 120);
    await db.addSet(e2, 12, 40);
    await db.addSet(e3, 9, 105);
    await db.setBodyWeight(DateTime(2026, 12, 1), 81.4);
  });
  tearDown(() => db.close());

  /// All data as the backup file would hold it (ids left out).
  Future<String> snapshot() async =>
      (await db.exportBackup()).toJson(exported: DateTime(2026));

  /// All data with machines named instead of numbered, in a fixed order.
  Future<String> byName() async {
    final b = await db.exportBackup();
    final names = {
      for (final m in b.machines) m.id: '${m.name}/${m.category.name}',
    };
    return [
      ...names.values.toList()..sort(),
      for (final s in b.sessions)
        '${s.day}: ${[
          for (final e in s.entries) '${names[e.machineId]} '
                '${[for (final set in e.sets) '${set.reps}x${set.weightKg}']}',
        ]}',
      for (final w in b.bodyWeights) '${w.day} ${w.weightKg}',
    ].join('\n');
  }

  Future<String> trashAndRestore(Future<int> Function() trash) async {
    final trashId = await trash();
    expect(await db.watchTrash().first, hasLength(1));
    await db.restoreTrash(trashId);
    expect(await db.watchTrash().first, isEmpty);
    return snapshot();
  }

  test('every kind of delete is restored exactly', () async {
    final before = await snapshot();
    final setId = (await db.watchEntries(s1).first).first.sets[1].id;
    expect(await trashAndRestore(() => db.trashSet(setId)), before);
    expect(await trashAndRestore(() => db.trashEntry(e1)), before);
    expect(await trashAndRestore(() => db.trashSession(s1)), before);
    expect(
      await trashAndRestore(() => db.trashBodyWeight(DateTime(2026, 12, 1))),
      before,
    );
    // A restored machine gets a new id (so another place in the file);
    // compared by name, everything is the same.
    final beforeByName = await byName();
    await trashAndRestore(() => db.trashMachine(press));
    expect(await byName(), beforeByName);
  });

  test('deleting really deletes, and says what went', () async {
    await db.trashMachine(press);
    expect((await db.watchMachines().first).map((m) => m.name), ['Cable row']);
    expect((await db.watchEntries(s2).first), isEmpty);
    final item = (await db.watchTrash().first).single;
    expect(item.title, 'Machine Leg press');
    expect(item.detail, '4 sets in 2 sessions');
  });

  test(
    'a machine comes back with its sessions, even ones deleted since',
    () async {
      final machineTrash = await db.trashMachine(press);
      final sessionTrash = await db.trashSession(s2);
      expect(await db.sessionOnDay(DateTime(2026, 12, 3)), isNull);

      await db.restoreTrash(machineTrash);
      final again = await db.sessionOnDay(DateTime(2026, 12, 3));
      final entries = await db.watchEntries(again!.id).first;
      expect(entries.single.machine.name, 'Leg press');
      expect(entries.single.sets.single.weightKg, 105);

      // The session's own trash item merges into the re-created session.
      await db.restoreTrash(sessionTrash);
      expect(await db.watchEntries(again.id).first, hasLength(1));
    },
  );

  test('restoring finds machines by name, e.g. after an import', () async {
    final trashId = await db.trashEntry(e2);
    // An import gives "Cable row" another id.
    final backup = await db.exportBackup();
    await db.replaceWithBackup(
      Backup(
        machines: [
          for (final m in backup.machines)
            BackupMachine(id: m.id + 10, name: m.name, category: m.category),
        ],
        sessions: [
          for (final s in backup.sessions)
            BackupSession(
              day: s.day,
              entries: [
                for (final e in s.entries)
                  BackupEntry(machineId: e.machineId + 10, sets: e.sets),
              ],
            ),
        ],
      ),
    );
    await db.restoreTrash(trashId);
    final machines = await db.watchMachines().first;
    expect(machines, hasLength(2));
    final session = await db.sessionOnDay(DateTime(2026, 12, 1));
    final entries = await db.watchEntries(session!.id).first;
    expect(entries.map((e) => e.machine.name), ['Leg press', 'Cable row']);
  });

  test('a weight is not restored over a weight logged since', () async {
    final day = DateTime(2026, 12, 1);
    final trashId = await db.trashBodyWeight(day);
    await db.setBodyWeight(day, 80);
    expect(() => db.restoreTrash(trashId), throwsA(isA<RestoreConflict>()));
    expect((await db.bodyWeightOnDay(day))!.weightKg, 80);
    expect(await db.watchTrash().first, hasLength(1));
  });

  test('deleted items are kept for 30 days', () async {
    await db.trashSet((await db.watchEntries(s1).first).first.sets[0].id);
    final deletedAt = (await db.watchTrash().first).single.deletedAt;
    await db.purgeOldTrash(deletedAt.add(const Duration(days: 29)));
    expect(await db.watchTrash().first, hasLength(1));
    await db.purgeOldTrash(deletedAt.add(const Duration(days: 31)));
    expect(await db.watchTrash().first, isEmpty);
  });

  group('automatic backups', () {
    test('one daily backup per day, the last 7 kept', () async {
      for (var day = 1; day <= 10; day++) {
        await db.makeDailyBackup(DateTime(2026, 12, day, 8));
        await db.makeDailyBackup(DateTime(2026, 12, day, 20));
      }
      final saved = await db.watchSavedBackups().first;
      expect(saved, hasLength(dailyBackupsKept));
      expect(saved.first.createdAt, DateTime(2026, 12, 10, 8));
      expect(saved.last.createdAt, DateTime(2026, 12, 4, 8));
      expect(
        saved.first.summary,
        '2 machines, 2 sessions, 5 sets and 1 body weight',
      );
    });

    test('no daily backup of an empty app', () async {
      final empty = AppDatabase(NativeDatabase.memory());
      addTearDown(empty.close);
      await empty.makeDailyBackup(DateTime(2026, 12, 16));
      expect(await empty.watchSavedBackups().first, isEmpty);
    });

    test('a safety copy brings everything back', () async {
      final before = await snapshot();
      final copyId = await db.saveSafetyCopy(SavedBackupKind.beforeImport);
      await db.replaceWithBackup(const Backup(machines: [], sessions: []));
      expect(await db.watchMachines().first, isEmpty);
      await db.replaceWithBackup(await db.savedBackup(copyId));
      expect(await snapshot(), before);
    });

    test('the last 5 safety copies of each kind are kept', () async {
      for (var i = 0; i < 7; i++) {
        await db.saveSafetyCopy(SavedBackupKind.beforeImport);
      }
      await db.saveSafetyCopy(SavedBackupKind.beforeRestore);
      final saved = await db.watchSavedBackups().first;
      expect(
        saved.where((b) => b.kind == SavedBackupKind.beforeImport),
        hasLength(safetyCopiesKept),
      );
      expect(
        saved.where((b) => b.kind == SavedBackupKind.beforeRestore),
        hasLength(1),
      );
    });
  });
}
