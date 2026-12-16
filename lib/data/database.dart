import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'category.dart';

export 'category.dart';

part 'database.g.dart';

/// A gym machine (or free-weight exercise). Every machine has a category.
class Machines extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  TextColumn get category => textEnum<MachineCategory>()();
}

/// One gym session = one calendar day. [day] is stored as `YYYY-MM-DD`.
class Sessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get day => text().map(const DayConverter()).unique()();
}

/// A machine trained in a session. Holds that machine's sets for the day.
@DataClassName('Entry')
class Entries extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sessionId =>
      integer().references(Sessions, #id, onDelete: KeyAction.cascade)();
  IntColumn get machineId =>
      integer().references(Machines, #id, onDelete: KeyAction.cascade)();
  IntColumn get position => integer()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {sessionId, machineId},
  ];
}

/// One set: a number of reps at a weight in kg.
@DataClassName('WorkoutSet')
// Drift's way to write a CHECK on a column refers to the column itself.
// ignore_for_file: recursive_getters
class WorkoutSets extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get entryId =>
      integer().references(Entries, #id, onDelete: KeyAction.cascade)();
  IntColumn get reps => integer().check(reps.isBiggerThanValue(0))();
  RealColumn get weightKg => real().check(weightKg.isBiggerOrEqualValue(0))();
  IntColumn get position => integer()();
}

/// The user's body weight on a day: at most one weigh-in per day.
@DataClassName('BodyWeight')
class BodyWeights extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get day => text().map(const DayConverter()).unique()();
  RealColumn get weightKg => real().check(weightKg.isBiggerThanValue(0))();
}

/// Something deleted, kept for 30 days so it can be restored ("Recently
/// deleted"). [payload] holds the deleted rows and what they belonged to
/// (see trash.dart); [title] and [detail] describe it for the list.
@DataClassName('TrashItem')
class TrashItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get deletedAt => dateTime()();
  TextColumn get title => text()();
  TextColumn get detail => text()();
  TextColumn get payload => text()();
}

/// A copy of all data (the backup file's JSON) made by the app itself:
/// once a day, and before an import or restore replaces everything.
@DataClassName('SavedBackup')
class SavedBackups extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get kind => textEnum<SavedBackupKind>()();

  /// "7 machines, 34 sessions, 352 sets and 40 body weights".
  TextColumn get summary => text()();
  TextColumn get json => text()();
}

enum SavedBackupKind {
  daily('Daily backup'),
  beforeImport('Before import'),
  beforeRestore('Before restore');

  const SavedBackupKind(this.label);
  final String label;
}

/// Stores a calendar day (no time, no time zone) as `YYYY-MM-DD`.
class DayConverter extends TypeConverter<DateTime, String> {
  const DayConverter();

  @override
  DateTime fromSql(String fromDb) {
    final parts = fromDb.split('-').map(int.parse).toList();
    return DateTime(parts[0], parts[1], parts[2]);
  }

  @override
  String toSql(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}

/// A session with totals, for the sessions list.
class SessionSummary {
  const SessionSummary({
    required this.id,
    required this.day,
    required this.machineCount,
    required this.setCount,
    required this.volumeKg,
  });

  final int id;
  final DateTime day;
  final int machineCount;
  final int setCount;
  final double volumeKg;
}

/// A machine in a session together with its sets, in order.
class EntryWithSets {
  const EntryWithSets({
    required this.entry,
    required this.machine,
    required this.sets,
  });

  final Entry entry;
  final Machine machine;
  final List<WorkoutSet> sets;

  double get volumeKg => sets.fold(0, (sum, s) => sum + s.reps * s.weightKg);
}

/// One set of a machine with the day it was done, for the stats screen.
class SetRecord {
  const SetRecord({
    required this.sessionId,
    required this.day,
    required this.reps,
    required this.weightKg,
  });

  final int sessionId;
  final DateTime day;
  final int reps;
  final double weightKg;
}

/// Thrown when moving a session to a day that already has a session.
class DayTakenException implements Exception {
  const DayTakenException(this.day);
  final DateTime day;
}

@DriftDatabase(
  tables: [
    Machines,
    Sessions,
    Entries,
    WorkoutSets,
    BodyWeights,
    TrashItems,
    SavedBackups,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'liftbook'));

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      // 2: body weight tracking.
      if (from < 2) await m.createTable(bodyWeights);
      // 3: recently deleted, automatic backups.
      if (from < 3) {
        await m.createTable(trashItems);
        await m.createTable(savedBackups);
      }
    },
    beforeOpen: (details) async {
      // SQLite ignores foreign keys (and so the cascading deletes)
      // unless they are turned on for every connection.
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  static DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

  // ---------------------------------------------------------------- machines

  Stream<List<Machine>> watchMachines() =>
      (select(machines)..orderBy([
            (m) => OrderingTerm(expression: m.name.collate(Collate.noCase)),
          ]))
          .watch();

  Stream<Machine?> watchMachine(int id) =>
      (select(machines)..where((m) => m.id.equals(id))).watchSingleOrNull();

  Future<int> addMachine(String name, MachineCategory category) => into(
    machines,
  ).insert(MachinesCompanion.insert(name: name.trim(), category: category));

  Future<void> updateMachine(int id, String name, MachineCategory category) =>
      (update(machines)..where((m) => m.id.equals(id))).write(
        MachinesCompanion(name: Value(name.trim()), category: Value(category)),
      );

  /// How many sets were logged on a machine (shown before deleting it).
  Future<int> countSetsOfMachine(int machineId) async {
    final count = workoutSets.id.count();
    final query = selectOnly(workoutSets)
      ..join([
        innerJoin(
          entries,
          entries.id.equalsExp(workoutSets.entryId),
          useColumns: false,
        ),
      ])
      ..where(entries.machineId.equals(machineId))
      ..addColumns([count]);
    return (await query.getSingle()).read(count) ?? 0;
  }

  /// Every set ever logged on a machine, oldest day first.
  Stream<List<SetRecord>> watchSetsOfMachine(int machineId) {
    final query =
        select(workoutSets).join([
            innerJoin(entries, entries.id.equalsExp(workoutSets.entryId)),
            innerJoin(sessions, sessions.id.equalsExp(entries.sessionId)),
          ])
          ..where(entries.machineId.equals(machineId))
          ..orderBy([
            OrderingTerm.asc(sessions.day),
            OrderingTerm.asc(workoutSets.position),
          ]);
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          SetRecord(
            sessionId: row.readTable(sessions).id,
            day: row.readTable(sessions).day,
            reps: row.readTable(workoutSets).reps,
            weightKg: row.readTable(workoutSets).weightKg,
          ),
      ],
    );
  }

  /// The most recent set logged on a machine, used to prefill a new set.
  Future<WorkoutSet?> lastSetOfMachine(int machineId) {
    final query =
        select(workoutSets).join([
            innerJoin(entries, entries.id.equalsExp(workoutSets.entryId)),
            innerJoin(sessions, sessions.id.equalsExp(entries.sessionId)),
          ])
          ..where(entries.machineId.equals(machineId))
          ..orderBy([
            OrderingTerm.desc(sessions.day),
            OrderingTerm.desc(workoutSets.position),
          ])
          ..limit(1);
    return query.map((row) => row.readTable(workoutSets)).getSingleOrNull();
  }

  // ---------------------------------------------------------------- sessions

  Stream<List<SessionSummary>> watchSessionSummaries() {
    return customSelect(
      'SELECT s.id AS id, s.day AS day, '
      'COUNT(DISTINCT e.id) AS machine_count, '
      'COUNT(w.id) AS set_count, '
      'COALESCE(SUM(w.reps * w.weight_kg), 0) AS volume '
      'FROM sessions s '
      'LEFT JOIN entries e ON e.session_id = s.id '
      'LEFT JOIN workout_sets w ON w.entry_id = e.id '
      'GROUP BY s.id ORDER BY s.day DESC',
      readsFrom: {sessions, entries, workoutSets},
    ).watch().map(
      (rows) => [
        for (final row in rows)
          SessionSummary(
            id: row.read<int>('id'),
            day: const DayConverter().fromSql(row.read<String>('day')),
            machineCount: row.read<int>('machine_count'),
            setCount: row.read<int>('set_count'),
            volumeKg: row.read<double>('volume'),
          ),
      ],
    );
  }

  Stream<Session?> watchSession(int id) =>
      (select(sessions)..where((s) => s.id.equals(id))).watchSingleOrNull();

  Future<Session?> sessionOnDay(DateTime day) => (select(
    sessions,
  )..where((s) => s.day.equalsValue(dayOf(day)))).getSingleOrNull();

  /// Returns the session of [day], creating it if there is none.
  Future<int> openSession(DateTime day) => transaction(() async {
    final existing = await sessionOnDay(day);
    if (existing != null) return existing.id;
    return into(sessions).insert(SessionsCompanion.insert(day: dayOf(day)));
  });

  /// Moves a session to another day. Throws [DayTakenException] if that day
  /// already has a session.
  Future<void> changeSessionDay(int id, DateTime day) => transaction(() async {
    final existing = await sessionOnDay(day);
    if (existing != null && existing.id != id) {
      throw DayTakenException(dayOf(day));
    }
    await (update(sessions)..where((s) => s.id.equals(id))).write(
      SessionsCompanion(day: Value(dayOf(day))),
    );
  });

  /// The machines of a session with their sets, in the order they were added.
  Stream<List<EntryWithSets>> watchEntries(int sessionId) {
    final query =
        select(entries).join([
            innerJoin(machines, machines.id.equalsExp(entries.machineId)),
            leftOuterJoin(
              workoutSets,
              workoutSets.entryId.equalsExp(entries.id),
            ),
          ])
          ..where(entries.sessionId.equals(sessionId))
          ..orderBy([
            OrderingTerm.asc(entries.position),
            OrderingTerm.asc(workoutSets.position),
          ]);
    return query.watch().map((rows) {
      final result = <EntryWithSets>[];
      for (final row in rows) {
        final entry = row.readTable(entries);
        if (result.isEmpty || result.last.entry.id != entry.id) {
          result.add(
            EntryWithSets(
              entry: entry,
              machine: row.readTable(machines),
              sets: [],
            ),
          );
        }
        final set = row.readTableOrNull(workoutSets);
        if (set != null) result.last.sets.add(set);
      }
      return result;
    });
  }

  /// Adds a machine to a session (or returns its entry if already there).
  Future<int> addMachineToSession(int sessionId, int machineId) =>
      transaction(() async {
        final existing =
            await (select(entries)..where(
                  (e) =>
                      e.sessionId.equals(sessionId) &
                      e.machineId.equals(machineId),
                ))
                .getSingleOrNull();
        if (existing != null) return existing.id;
        final maxPos = entries.position.max();
        final row =
            await (selectOnly(entries)
                  ..where(entries.sessionId.equals(sessionId))
                  ..addColumns([maxPos]))
                .getSingle();
        return into(entries).insert(
          EntriesCompanion.insert(
            sessionId: sessionId,
            machineId: machineId,
            position: (row.read(maxPos) ?? -1) + 1,
          ),
        );
      });

  // -------------------------------------------------------------------- sets

  Future<int> addSet(int entryId, int reps, double weightKg) =>
      transaction(() async {
        final maxPos = workoutSets.position.max();
        final row =
            await (selectOnly(workoutSets)
                  ..where(workoutSets.entryId.equals(entryId))
                  ..addColumns([maxPos]))
                .getSingle();
        return into(workoutSets).insert(
          WorkoutSetsCompanion.insert(
            entryId: entryId,
            reps: reps,
            weightKg: weightKg,
            position: (row.read(maxPos) ?? -1) + 1,
          ),
        );
      });

  Future<void> updateSet(int id, int reps, double weightKg) =>
      (update(workoutSets)..where((w) => w.id.equals(id))).write(
        WorkoutSetsCompanion(reps: Value(reps), weightKg: Value(weightKg)),
      );

  // ------------------------------------------------------------- body weight

  /// Every weigh-in, oldest day first.
  Stream<List<BodyWeight>> watchBodyWeights() =>
      (select(bodyWeights)..orderBy([(w) => OrderingTerm.asc(w.day)])).watch();

  /// The most recent weigh-in, used to prefill a new one.
  Future<BodyWeight?> lastBodyWeight() =>
      (select(bodyWeights)
            ..orderBy([(w) => OrderingTerm.desc(w.day)])
            ..limit(1))
          .getSingleOrNull();

  Future<BodyWeight?> bodyWeightOnDay(DateTime day) => (select(
    bodyWeights,
  )..where((w) => w.day.equalsValue(dayOf(day)))).getSingleOrNull();

  /// Saves the weight of [day], replacing that day's weigh-in if any.
  Future<void> setBodyWeight(DateTime day, double weightKg) =>
      into(bodyWeights).insert(
        BodyWeightsCompanion.insert(day: dayOf(day), weightKg: weightKg),
        onConflict: DoUpdate(
          (_) => BodyWeightsCompanion(weightKg: Value(weightKg)),
          target: [bodyWeights.day],
        ),
      );

  Future<void> deleteBodyWeight(DateTime day) =>
      (delete(bodyWeights)..where((w) => w.day.equalsValue(dayOf(day)))).go();
}
