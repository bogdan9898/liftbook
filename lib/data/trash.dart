import 'dart:convert';

import 'package:drift/drift.dart';

import '../logic/format.dart';
import 'database.dart';

/// How long deleted things stay in "Recently deleted".
const trashKeepDays = 30;

/// Deleted rows together with the session and machine they belonged to,
/// so they can be put back even if that session or machine was deleted
/// or re-created meanwhile (or replaced by an import). Machines are found
/// again by name and sessions by day; the `key`s only link the rows of
/// one payload together.
class TrashPayload {
  const TrashPayload({
    this.machines = const [],
    this.sessions = const [],
    this.entries = const [],
    this.bodyWeights = const [],
  });

  final List<({int key, String name, MachineCategory category})> machines;
  final List<({int key, DateTime day})> sessions;
  final List<TrashEntry> entries;
  final List<({DateTime day, double kg})> bodyWeights;

  int get setCount => entries.fold(0, (sum, e) => sum + e.sets.length);

  String toJson() => jsonEncode({
    'machines': [
      for (final m in machines)
        {'key': m.key, 'name': m.name, 'category': m.category.name},
    ],
    'sessions': [
      for (final s in sessions)
        {'key': s.key, 'day': const DayConverter().toSql(s.day)},
    ],
    'entries': [
      for (final e in entries)
        {
          'session': e.sessionKey,
          'machine': e.machineKey,
          'position': e.position,
          'sets': [
            for (final s in e.sets)
              {'reps': s.reps, 'kg': s.kg, 'position': s.position},
          ],
        },
    ],
    'bodyWeights': [
      for (final w in bodyWeights)
        {'day': const DayConverter().toSql(w.day), 'kg': w.kg},
    ],
  });

  factory TrashPayload.fromJson(String text) {
    final json = jsonDecode(text) as Map<String, Object?>;
    List<Map<String, Object?>> list(String key) =>
        (json[key] as List).cast<Map<String, Object?>>();
    DateTime day(Object? v) => const DayConverter().fromSql(v as String);
    return TrashPayload(
      machines: [
        for (final m in list('machines'))
          (
            key: m['key'] as int,
            name: m['name'] as String,
            category: MachineCategory.values.byName(m['category'] as String),
          ),
      ],
      sessions: [
        for (final s in list('sessions'))
          (key: s['key'] as int, day: day(s['day'])),
      ],
      entries: [
        for (final e in list('entries'))
          TrashEntry(
            sessionKey: e['session'] as int,
            machineKey: e['machine'] as int,
            position: e['position'] as int,
            sets: [
              for (final s in (e['sets'] as List).cast<Map<String, Object?>>())
                (
                  reps: s['reps'] as int,
                  kg: (s['kg'] as num).toDouble(),
                  position: s['position'] as int,
                ),
            ],
          ),
      ],
      bodyWeights: [
        for (final w in list('bodyWeights'))
          (day: day(w['day']), kg: (w['kg'] as num).toDouble()),
      ],
    );
  }
}

/// A machine in a session, with (some of) its sets.
class TrashEntry {
  const TrashEntry({
    required this.sessionKey,
    required this.machineKey,
    required this.position,
    required this.sets,
  });

  final int sessionKey;
  final int machineKey;
  final int position;
  final List<({int reps, double kg, int position})> sets;
}

/// Restoring would overwrite something that exists now.
class RestoreConflict implements Exception {
  const RestoreConflict(this.message);
  final String message;

  @override
  String toString() => message;
}

extension TrashDatabase on AppDatabase {
  Stream<List<TrashItem>> watchTrash() => (select(
    trashItems,
  )..orderBy([(t) => OrderingTerm.desc(t.deletedAt)])).watch();

  /// Deletes a set; it can be restored from "Recently deleted".
  /// Returns the id of its trash item (for Undo).
  Future<int> trashSet(int setId) => transaction(() async {
    final set = await (select(
      workoutSets,
    )..where((w) => w.id.equals(setId))).getSingle();
    final entry = await _entry(set.entryId);
    final session = await _session(entry.sessionId);
    final machine = await _machine(entry.machineId);
    final id = await _addTrash(
      title: 'Set ${formatBestSet(set.weightKg, set.reps)}',
      detail: '${machine.name} · ${formatDay(session.day)}',
      payload: _payload([entry], [set], [session], [machine]),
    );
    await (delete(workoutSets)..where((w) => w.id.equals(setId))).go();
    return id;
  });

  /// Removes a machine and its sets from a session, restorably.
  Future<int> trashEntry(int entryId) => transaction(() async {
    final entry = await _entry(entryId);
    final sets = await _setsOf([entryId]);
    final session = await _session(entry.sessionId);
    final machine = await _machine(entry.machineId);
    final id = await _addTrash(
      title: machine.name,
      detail:
          'Removed from ${formatDay(session.day)} · '
          '${plural(sets.length, 'set')}',
      payload: _payload([entry], sets, [session], [machine]),
    );
    await (delete(entries)..where((e) => e.id.equals(entryId))).go();
    return id;
  });

  /// Deletes a session with its machines and sets, restorably.
  Future<int> trashSession(int sessionId) => transaction(() async {
    final session = await _session(sessionId);
    final sessionEntries = await (select(
      entries,
    )..where((e) => e.sessionId.equals(sessionId))).get();
    final sets = await _setsOf([for (final e in sessionEntries) e.id]);
    final machineList =
        await (select(machines)..where(
              (m) => m.id.isIn([for (final e in sessionEntries) e.machineId]),
            ))
            .get();
    final id = await _addTrash(
      title: 'Session of ${formatDay(session.day)}',
      detail:
          '${plural(sessionEntries.length, 'machine')} · '
          '${plural(sets.length, 'set')}',
      payload: _payload(sessionEntries, sets, [session], machineList),
    );
    await (delete(sessions)..where((s) => s.id.equals(sessionId))).go();
    return id;
  });

  /// Deletes a machine and its sets in every session, restorably.
  Future<int> trashMachine(int machineId) => transaction(() async {
    final machine = await _machine(machineId);
    final machineEntries = await (select(
      entries,
    )..where((e) => e.machineId.equals(machineId))).get();
    final sets = await _setsOf([for (final e in machineEntries) e.id]);
    final sessionList =
        await (select(sessions)..where(
              (s) => s.id.isIn([for (final e in machineEntries) e.sessionId]),
            ))
            .get();
    final id = await _addTrash(
      title: 'Machine ${machine.name}',
      detail:
          '${plural(sets.length, 'set')} in '
          '${plural(sessionList.length, 'session')}',
      payload: _payload(machineEntries, sets, sessionList, [machine]),
    );
    await (delete(machines)..where((m) => m.id.equals(machineId))).go();
    return id;
  });

  /// Deletes the body weight of [day], restorably.
  Future<int> trashBodyWeight(DateTime day) => transaction(() async {
    final weight = (await bodyWeightOnDay(day))!;
    final id = await _addTrash(
      title: 'Weight of ${formatDay(weight.day)}',
      detail: '${formatBodyKg(weight.weightKg)} kg',
      payload: TrashPayload(
        bodyWeights: [(day: weight.day, kg: weight.weightKg)],
      ),
    );
    await deleteBodyWeight(day);
    return id;
  });

  /// Puts a deleted item back and removes it from "Recently deleted".
  /// A machine is matched by name and a session by day: a machine or
  /// session that exists again gets the restored data added to it, one
  /// that doesn't is created again. Throws [RestoreConflict] (restoring
  /// nothing) if a restored body weight's day has a weight now.
  Future<void> restoreTrash(int trashId) => transaction(() async {
    final item = await (select(
      trashItems,
    )..where((t) => t.id.equals(trashId))).getSingle();
    final payload = TrashPayload.fromJson(item.payload);

    for (final w in payload.bodyWeights) {
      final now = await bodyWeightOnDay(w.day);
      if (now != null) {
        throw RestoreConflict(
          '${formatDay(w.day)} has a weight now '
          '(${formatBodyKg(now.weightKg)} kg). Delete it first to restore '
          'this one.',
        );
      }
    }

    final machineIds = <int, int>{};
    for (final m in payload.machines) {
      final existing = await (select(
        machines,
      )..where((row) => row.name.lower().equals(m.name.toLowerCase()))).get();
      machineIds[m.key] = existing.isNotEmpty
          ? existing.first.id
          : await into(machines).insert(
              MachinesCompanion.insert(name: m.name, category: m.category),
            );
    }
    final sessionIds = <int, int>{};
    for (final s in payload.sessions) {
      final existing = await sessionOnDay(s.day);
      sessionIds[s.key] =
          existing?.id ??
          await into(sessions).insert(SessionsCompanion.insert(day: s.day));
    }
    for (final e in payload.entries) {
      final sessionId = sessionIds[e.sessionKey]!;
      final machineId = machineIds[e.machineKey]!;
      final existing =
          await (select(entries)..where(
                (row) =>
                    row.sessionId.equals(sessionId) &
                    row.machineId.equals(machineId),
              ))
              .getSingleOrNull();
      final entryId =
          existing?.id ??
          await into(entries).insert(
            EntriesCompanion.insert(
              sessionId: sessionId,
              machineId: machineId,
              position: e.position,
            ),
          );
      for (final s in e.sets) {
        await into(workoutSets).insert(
          WorkoutSetsCompanion.insert(
            entryId: entryId,
            reps: s.reps,
            weightKg: s.kg,
            position: s.position,
          ),
        );
      }
    }
    for (final w in payload.bodyWeights) {
      await setBodyWeight(w.day, w.kg);
    }
    await (delete(trashItems)..where((t) => t.id.equals(trashId))).go();
  });

  /// Removes an item from "Recently deleted" for good.
  Future<void> deleteTrashForever(int trashId) =>
      (delete(trashItems)..where((t) => t.id.equals(trashId))).go();

  Future<void> emptyTrash() => delete(trashItems).go();

  /// Removes items deleted more than [trashKeepDays] days before [now].
  Future<void> purgeOldTrash(DateTime now) =>
      (delete(trashItems)..where(
            (t) => t.deletedAt.isSmallerThanValue(
              now.subtract(const Duration(days: trashKeepDays)),
            ),
          ))
          .go();

  // ----------------------------------------------------------------- helpers

  Future<Entry> _entry(int id) =>
      (select(entries)..where((e) => e.id.equals(id))).getSingle();

  Future<Session> _session(int id) =>
      (select(sessions)..where((s) => s.id.equals(id))).getSingle();

  Future<Machine> _machine(int id) =>
      (select(machines)..where((m) => m.id.equals(id))).getSingle();

  Future<List<WorkoutSet>> _setsOf(List<int> entryIds) =>
      (select(workoutSets)..where((w) => w.entryId.isIn(entryIds))).get();

  Future<int> _addTrash({
    required String title,
    required String detail,
    required TrashPayload payload,
  }) => into(trashItems).insert(
    TrashItemsCompanion.insert(
      deletedAt: DateTime.now(),
      title: title,
      detail: detail,
      payload: payload.toJson(),
    ),
  );

  TrashPayload _payload(
    List<Entry> entryRows,
    List<WorkoutSet> setRows,
    List<Session> sessionRows,
    List<Machine> machineRows,
  ) => TrashPayload(
    machines: [
      for (final m in machineRows)
        (key: m.id, name: m.name, category: m.category),
    ],
    sessions: [for (final s in sessionRows) (key: s.id, day: s.day)],
    entries: [
      for (final e in entryRows)
        TrashEntry(
          sessionKey: e.sessionId,
          machineKey: e.machineId,
          position: e.position,
          sets: [
            for (final s in setRows)
              if (s.entryId == e.id)
                (reps: s.reps, kg: s.weightKg, position: s.position),
          ],
        ),
    ],
  );
}
