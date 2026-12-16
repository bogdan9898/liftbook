import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liftbook/data/database.dart';
import 'package:liftbook/data/saved_backups.dart';
import 'package:liftbook/data/trash.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('machines are listed by name, case-insensitive', () async {
    await db.addMachine('leg press', MachineCategory.weight);
    await db.addMachine('Cable row', MachineCategory.cables);
    await db.addMachine(' Bicep curl ', MachineCategory.dumbbells);
    final names = (await db.watchMachines().first).map((m) => m.name);
    expect(names, ['Bicep curl', 'Cable row', 'leg press']);
  });

  test('openSession returns the same session for the same day', () async {
    final a = await db.openSession(DateTime(2026, 12, 1, 9, 30));
    final b = await db.openSession(DateTime(2026, 12, 1, 18));
    final c = await db.openSession(DateTime(2026, 12, 2));
    expect(a, b);
    expect(c, isNot(a));
  });

  test('changeSessionDay refuses a day that already has a session', () async {
    final a = await db.openSession(DateTime(2026, 12, 1));
    await db.openSession(DateTime(2026, 12, 2));
    expect(
      () => db.changeSessionDay(a, DateTime(2026, 12, 2)),
      throwsA(isA<DayTakenException>()),
    );
    await db.changeSessionDay(a, DateTime(2026, 11, 30));
    final s = await db.watchSession(a).first;
    expect(s!.day, DateTime(2026, 11, 30));
  });

  test('entries and sets keep their order; summaries add up', () async {
    final press = await db.addMachine('Chest press', MachineCategory.weight);
    final row = await db.addMachine('Cable row', MachineCategory.cables);
    final s = await db.openSession(DateTime(2026, 12, 1));
    final e1 = await db.addMachineToSession(s, press);
    final e2 = await db.addMachineToSession(s, row);
    expect(await db.addMachineToSession(s, press), e1);
    await db.addSet(e1, 10, 40);
    await db.addSet(e1, 8, 45);
    await db.addSet(e2, 12, 30.5);

    final entries = await db.watchEntries(s).first;
    expect(entries.map((e) => e.machine.name), ['Chest press', 'Cable row']);
    expect(entries[0].sets.map((w) => w.reps), [10, 8]);
    expect(entries[0].volumeKg, 10 * 40 + 8 * 45);

    final summary = (await db.watchSessionSummaries().first).single;
    expect(summary.machineCount, 2);
    expect(summary.setCount, 3);
    expect(summary.volumeKg, 10 * 40 + 8 * 45 + 12 * 30.5);
  });

  test('an empty session shows zero totals', () async {
    await db.openSession(DateTime(2026, 12, 1));
    final summary = (await db.watchSessionSummaries().first).single;
    expect(summary.machineCount, 0);
    expect(summary.setCount, 0);
    expect(summary.volumeKg, 0);
  });

  test('deleting a machine deletes its entries and sets', () async {
    final press = await db.addMachine('Chest press', MachineCategory.weight);
    final row = await db.addMachine('Cable row', MachineCategory.cables);
    final s = await db.openSession(DateTime(2026, 12, 1));
    final e1 = await db.addMachineToSession(s, press);
    final e2 = await db.addMachineToSession(s, row);
    await db.addSet(e1, 10, 40);
    await db.addSet(e1, 10, 40);
    await db.addSet(e2, 10, 20);
    expect(await db.countSetsOfMachine(press), 2);

    await db.trashMachine(press);
    final entries = await db.watchEntries(s).first;
    expect(entries.map((e) => e.machine.name), ['Cable row']);
    expect(await db.countSetsOfMachine(press), 0);
    expect(await db.countSetsOfMachine(row), 1);
  });

  test('deleting a session deletes its sets but keeps machines', () async {
    final press = await db.addMachine('Chest press', MachineCategory.weight);
    final s = await db.openSession(DateTime(2026, 12, 1));
    await db.addSet(await db.addMachineToSession(s, press), 10, 40);
    await db.trashSession(s);
    expect(await db.countSetsOfMachine(press), 0);
    expect(await db.watchMachines().first, hasLength(1));
  });

  test(
    'sets of a machine come with their day; last set is the newest',
    () async {
      final press = await db.addMachine('Chest press', MachineCategory.weight);
      final s1 = await db.openSession(DateTime(2026, 11, 28));
      final s2 = await db.openSession(DateTime(2026, 12, 1));
      // Logged out of order on purpose.
      await db.addSet(await db.addMachineToSession(s2, press), 6, 50);
      final e1 = await db.addMachineToSession(s1, press);
      await db.addSet(e1, 10, 40);
      await db.addSet(e1, 8, 42.5);

      final sets = await db.watchSetsOfMachine(press).first;
      expect(sets.map((r) => r.day), [
        DateTime(2026, 11, 28),
        DateTime(2026, 11, 28),
        DateTime(2026, 12, 1),
      ]);
      final last = await db.lastSetOfMachine(press);
      expect((last!.reps, last.weightKg), (6, 50.0));
    },
  );

  test('update, delete and restore a set', () async {
    final press = await db.addMachine('Chest press', MachineCategory.weight);
    final s = await db.openSession(DateTime(2026, 12, 1));
    final e = await db.addMachineToSession(s, press);
    final id = await db.addSet(e, 10, 40);
    await db.addSet(e, 8, 40);
    await db.updateSet(id, 12, 37.5);
    var sets = (await db.watchEntries(s).first).single.sets;
    expect((sets.first.reps, sets.first.weightKg), (12, 37.5));

    final removed = sets.first;
    final trashId = await db.trashSet(removed.id);
    expect((await db.watchEntries(s).first).single.sets, hasLength(1));
    await db.restoreTrash(trashId);
    sets = (await db.watchEntries(s).first).single.sets;
    expect(sets.map((w) => w.reps), [12, 8]);
  });

  test('the database rejects zero reps and negative weight', () async {
    final press = await db.addMachine('Chest press', MachineCategory.weight);
    final s = await db.openSession(DateTime(2026, 12, 1));
    final e = await db.addMachineToSession(s, press);
    expect(() => db.addSet(e, 0, 40), throwsA(anything));
    expect(() => db.addSet(e, 5, -1), throwsA(anything));
  });

  test('one body weight per day: saving again replaces it', () async {
    await db.setBodyWeight(DateTime(2026, 12, 16, 7, 30), 81.4);
    await db.setBodyWeight(DateTime(2026, 12, 16, 21), 81.9);
    await db.setBodyWeight(DateTime(2026, 12, 14), 82.2);
    final all = await db.watchBodyWeights().first;
    expect(all.map((w) => (w.day, w.weightKg)), [
      (DateTime(2026, 12, 14), 82.2),
      (DateTime(2026, 12, 16), 81.9),
    ]);
    expect((await db.lastBodyWeight())!.weightKg, 81.9);
    expect(() => db.setBodyWeight(DateTime(2026, 12, 1), 0), throwsA(anything));

    await db.deleteBodyWeight(DateTime(2026, 12, 16));
    expect((await db.watchBodyWeights().first).single.weightKg, 82.2);
  });

  test('a version 1 database gets the newer tables, data kept', () async {
    final old = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) {
          // The tables as Liftbook 1 (schema version 1) created them.
          raw.execute(
            'CREATE TABLE machines (id INTEGER NOT NULL PRIMARY KEY '
            'AUTOINCREMENT, name TEXT NOT NULL, category TEXT NOT NULL)',
          );
          raw.execute(
            'CREATE TABLE sessions (id INTEGER NOT NULL PRIMARY KEY '
            'AUTOINCREMENT, day TEXT NOT NULL UNIQUE)',
          );
          raw.execute(
            'CREATE TABLE entries (id INTEGER NOT NULL PRIMARY KEY '
            'AUTOINCREMENT, session_id INTEGER NOT NULL REFERENCES sessions '
            '(id) ON DELETE CASCADE, machine_id INTEGER NOT NULL REFERENCES '
            'machines (id) ON DELETE CASCADE, position INTEGER NOT NULL, '
            'UNIQUE (session_id, machine_id))',
          );
          raw.execute(
            'CREATE TABLE workout_sets (id INTEGER NOT NULL PRIMARY KEY '
            'AUTOINCREMENT, entry_id INTEGER NOT NULL REFERENCES entries (id) '
            'ON DELETE CASCADE, reps INTEGER NOT NULL CHECK (reps > 0), '
            'weight_kg REAL NOT NULL CHECK (weight_kg >= 0), '
            'position INTEGER NOT NULL)',
          );
          raw.execute(
            "INSERT INTO machines (name, category) VALUES ('Press', 'weight')",
          );
          raw.execute("INSERT INTO sessions (day) VALUES ('2026-12-01')");
          raw.execute('PRAGMA user_version = 1');
        },
      ),
    );
    addTearDown(old.close);
    expect((await old.watchMachines().first).single.name, 'Press');
    await old.setBodyWeight(DateTime(2026, 12, 1), 80);
    expect((await old.watchBodyWeights().first).single.weightKg, 80);
    expect(
      await old
          .customSelect('PRAGMA user_version')
          .getSingle()
          .then((r) => r.data.values.single),
      old.schemaVersion,
    );
    // Version 3 tables: recently deleted and automatic backups work.
    final trashId = await old.trashBodyWeight(DateTime(2026, 12, 1));
    await old.restoreTrash(trashId);
    await old.makeDailyBackup(DateTime(2026, 12, 16));
    expect(await old.watchSavedBackups().first, hasLength(1));
  });
}
