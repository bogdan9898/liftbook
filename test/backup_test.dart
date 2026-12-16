import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liftbook/data/backup.dart';
import 'package:liftbook/data/database.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> fill(AppDatabase db) async {
    final press = await db.addMachine('Leg press', MachineCategory.weight);
    final row = await db.addMachine('Cable row', MachineCategory.cables);
    await db.addMachine('Unused', MachineCategory.dumbbells);
    final s1 = await db.openSession(DateTime(2026, 12, 2));
    final e1 = await db.addMachineToSession(s1, row);
    final e2 = await db.addMachineToSession(s1, press);
    await db.addSet(e1, 12, 40);
    await db.addSet(e1, 10, 42.5);
    await db.addSet(e2, 8, 100);
    await db.openSession(DateTime(2026, 11, 30)); // empty session
  }

  test(
    'export, then import into another database, gives the same data',
    () async {
      await fill(db);
      final text = (await db.exportBackup()).toJson();

      final other = AppDatabase(NativeDatabase.memory());
      addTearDown(other.close);
      await other.addMachine('Old stuff', MachineCategory.weight);
      await other.replaceWithBackup(Backup.parse(text));

      expect(
        (await other.exportBackup()).toJson(exported: DateTime(2026)),
        (await db.exportBackup()).toJson(exported: DateTime(2026)),
      );
      final names = (await other.watchMachines().first).map((m) => m.name);
      expect(names, ['Cable row', 'Leg press', 'Unused']);
      final summaries = await other.watchSessionSummaries().first;
      expect(summaries.map((s) => s.day), [
        DateTime(2026, 12, 2),
        DateTime(2026, 11, 30),
      ]);
      expect(summaries.first.setCount, 3);
      expect(summaries.first.volumeKg, 12 * 40 + 10 * 42.5 + 8 * 100);
    },
  );

  test('the file is readable JSON with sessions oldest first', () async {
    await fill(db);
    final json =
        jsonDecode((await db.exportBackup()).toJson()) as Map<String, Object?>;
    expect(json['app'], 'Liftbook');
    final sessions = json['sessions'] as List;
    expect(sessions.map((s) => s['day']), ['2026-11-30', '2026-12-02']);
    final row = (sessions[1]['machines'] as List).first;
    expect(row['sets'], [
      {'reps': 12, 'kg': 40},
      {'reps': 10, 'kg': 42.5},
    ]);
  });

  test('a bad file is refused with a reason and changes nothing', () async {
    await fill(db);
    final before = (await db.exportBackup()).toJson(exported: DateTime(2026));
    String backup(String sessions) =>
        '{"app": "Liftbook", "format": 1, '
        '"machines": [{"id": 1, "name": "Press", "category": "weight"}], '
        '"sessions": $sessions}';

    void refused(String text, String reason) => expect(
      () => Backup.parse(text),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains(reason),
        ),
      ),
    );

    refused('not json', 'not a JSON file');
    refused('{"app": "Other"}', 'not a Liftbook backup');
    refused('{"app": "Liftbook", "format": 99}', 'newer Liftbook');
    refused(backup('[{"day": "2026-02-30", "machines": []}]'), 'day');
    refused(
      backup(
        '[{"day": "2026-12-01", "machines": []}, '
        '{"day": "2026-12-01", "machines": []}]',
      ),
      'listed twice',
    );
    refused(
      backup(
        '[{"day": "2026-12-01", "machines": '
        '[{"machine": 7, "sets": []}]}]',
      ),
      'no machine 7',
    );
    refused(
      backup(
        '[{"day": "2026-12-01", "machines": '
        '[{"machine": 1, "sets": [{"reps": 0, "kg": 10}]}]}]',
      ),
      'reps must be above 0',
    );
    refused(
      backup(
        '[{"day": "2026-12-01", "machines": '
        '[{"machine": 1, "sets": [{"reps": 5, "kg": -1}]}]}]',
      ),
      'kg must be',
    );

    expect(Backup.parse(backup('[]')).machines.single.name, 'Press');
    expect((await db.exportBackup()).toJson(exported: DateTime(2026)), before);
  });
}
