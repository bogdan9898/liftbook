import 'dart:convert';

import 'package:drift/drift.dart';

import 'database.dart';

/// Liftbook's backup file: all machines, sessions, sets and body weights
/// as readable JSON.
///
/// ```json
/// {
///   "app": "Liftbook",
///   "format": 2,
///   "exported": "2026-12-16T21:30:00.000",
///   "machines": [
///     {"id": 1, "name": "Leg press", "category": "weight"}
///   ],
///   "sessions": [
///     {
///       "day": "2026-12-01",
///       "machines": [
///         {"machine": 1, "sets": [{"reps": 10, "kg": 80}]}
///       ]
///     }
///   ],
///   "bodyWeight": [
///     {"day": "2026-12-01", "kg": 81.4}
///   ]
/// }
/// ```
///
/// A session's machines and a machine's sets are listed in the order they
/// were added. "machine" refers to a machine's "id" in the same file.
/// Format 1 (before body weight) has no "bodyWeight" and can still be read.
class Backup {
  const Backup({
    required this.machines,
    required this.sessions,
    this.bodyWeights = const [],
  });

  static const formatVersion = 2;

  final List<BackupMachine> machines;
  final List<BackupSession> sessions;

  /// One weigh-in per day, oldest first.
  final List<BackupBodyWeight> bodyWeights;

  /// "7 machines, 34 sessions, 352 sets and 40 body weights".
  String get summary {
    String count(int n, String one) => '$n ${n == 1 ? one : '${one}s'}';
    return '${count(machines.length, 'machine')}, '
        '${count(sessions.length, 'session')}, '
        '${count(setCount, 'set')} and '
        '${count(bodyWeights.length, 'body weight')}';
  }

  bool get isEmpty =>
      machines.isEmpty && sessions.isEmpty && bodyWeights.isEmpty;

  int get setCount => sessions.fold(
    0,
    (sum, s) => sum + s.entries.fold(0, (sum, e) => sum + e.sets.length),
  );

  /// Reads a backup file. Throws a [FormatException] that says what is wrong
  /// if [text] isn't a valid Liftbook backup.
  factory Backup.parse(String text) {
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      throw const FormatException('This is not a JSON file.');
    }
    final root = _map(json, 'The file');
    if (root['app'] != 'Liftbook') {
      throw const FormatException('This is not a Liftbook backup.');
    }
    final format = root['format'];
    if (format is! int || format > formatVersion) {
      throw const FormatException(
        'This backup is from a newer Liftbook. Update the app first.',
      );
    }

    final machines = <BackupMachine>[];
    final ids = <int>{};
    for (final (i, item) in _list(root['machines'], 'machines').indexed) {
      final where = 'Machine ${i + 1}';
      final m = _map(item, where);
      final id = _int(m['id'], '$where: id');
      if (id < 1) throw FormatException('$where: id must be 1 or more.');
      if (!ids.add(id)) throw FormatException('$where: id $id is used twice.');
      final name = m['name'];
      if (name is! String || name.trim().isEmpty || name.trim().length > 100) {
        throw FormatException('$where: name must be 1 to 100 characters.');
      }
      final category = MachineCategory.values.asNameMap()[m['category']];
      if (category == null) {
        throw FormatException(
          '$where ("$name"): category must be one of '
          '${MachineCategory.values.map((c) => c.name).join(', ')}.',
        );
      }
      machines.add(
        BackupMachine(id: id, name: name.trim(), category: category),
      );
    }

    final sessions = <BackupSession>[];
    final days = <DateTime>{};
    for (final (i, item) in _list(root['sessions'], 'sessions').indexed) {
      final s = _map(item, 'Session ${i + 1}');
      final day = _day(s['day'], 'Session ${i + 1}');
      final where = 'Session ${const DayConverter().toSql(day)}';
      if (!days.add(day)) throw FormatException('$where is listed twice.');
      final entries = <BackupEntry>[];
      final used = <int>{};
      for (final (j, entryItem) in _list(s['machines'], where).indexed) {
        final e = _map(entryItem, '$where, machine ${j + 1}');
        final machineId = _int(e['machine'], '$where, machine ${j + 1}');
        if (!ids.contains(machineId)) {
          throw FormatException('$where: there is no machine $machineId.');
        }
        if (!used.add(machineId)) {
          throw FormatException('$where: machine $machineId is listed twice.');
        }
        final sets = <BackupSet>[];
        for (final (k, setItem) in _list(e['sets'], where).indexed) {
          final at = '$where, machine $machineId, set ${k + 1}';
          final set = _map(setItem, at);
          final reps = _int(set['reps'], '$at: reps');
          final kg = set['kg'];
          if (reps <= 0) throw FormatException('$at: reps must be above 0.');
          if (kg is! num || kg < 0 || !kg.isFinite) {
            throw FormatException('$at: kg must be a number, 0 or more.');
          }
          sets.add(BackupSet(reps: reps, weightKg: kg.toDouble()));
        }
        entries.add(BackupEntry(machineId: machineId, sets: sets));
      }
      sessions.add(BackupSession(day: day, entries: entries));
    }

    final bodyWeights = <BackupBodyWeight>[];
    final weighed = <DateTime>{};
    final bodyWeightList = format < 2
        ? const <Object?>[]
        : _list(root['bodyWeight'], 'bodyWeight');
    for (final (i, item) in bodyWeightList.indexed) {
      final w = _map(item, 'Body weight ${i + 1}');
      final day = _day(w['day'], 'Body weight ${i + 1}');
      final where = 'Body weight of ${const DayConverter().toSql(day)}';
      if (!weighed.add(day)) throw FormatException('$where is listed twice.');
      final kg = w['kg'];
      if (kg is! num || kg <= 0 || !kg.isFinite) {
        throw FormatException('$where: kg must be a number above 0.');
      }
      bodyWeights.add(BackupBodyWeight(day: day, weightKg: kg.toDouble()));
    }
    return Backup(
      machines: machines,
      sessions: sessions,
      bodyWeights: bodyWeights,
    );
  }

  /// The backup as JSON laid out to be read: one machine per line, and in
  /// a session one line per machine with all its sets.
  String toJson({DateTime? exported}) {
    num kg(double w) => w == w.roundToDouble() ? w.toInt() : w;
    String lines(List<String> items, String indent) => items.isEmpty
        ? '[]'
        : '[\n${items.map((i) => '$indent  $i').join(',\n')}\n$indent]';

    final machineLines = [
      for (final m in machines)
        _inline({'id': m.id, 'name': m.name, 'category': m.category.name}),
    ];
    final sessionBlocks = [
      for (final s in sessions)
        '{\n'
            '      "day": ${_inline(const DayConverter().toSql(s.day))},\n'
            '      "machines": ${lines([
              for (final e in s.entries) _inline({
                  'machine': e.machineId,
                  'sets': [
                    for (final set in e.sets) {'reps': set.reps, 'kg': kg(set.weightKg)},
                  ],
                }),
            ], '      ')}\n'
            '    }',
    ];
    final weightLines = [
      for (final w in bodyWeights)
        _inline({
          'day': const DayConverter().toSql(w.day),
          'kg': kg(w.weightKg),
        }),
    ];
    final exportedAt = (exported ?? DateTime.now()).toIso8601String();
    return '{\n'
        '  "app": "Liftbook",\n'
        '  "format": $formatVersion,\n'
        '  "exported": ${_inline(exportedAt)},\n'
        '  "machines": ${lines(machineLines, '  ')},\n'
        '  "sessions": ${lines(sessionBlocks, '  ')},\n'
        '  "bodyWeight": ${lines(weightLines, '  ')}\n'
        '}\n';
  }

  /// JSON on one line, with a space after each ":" and ",".
  static String _inline(Object? value) => switch (value) {
    Map<String, Object?>() =>
      '{${value.entries.map((e) => '${jsonEncode(e.key)}: ${_inline(e.value)}').join(', ')}}',
    List<Object?>() => '[${value.map(_inline).join(', ')}]',
    _ => jsonEncode(value),
  };

  static Map<String, Object?> _map(Object? value, String what) {
    if (value is Map<String, Object?>) return value;
    throw FormatException('$what is not in the expected form.');
  }

  static List<Object?> _list(Object? value, String what) {
    if (value is List<Object?>) return value;
    throw FormatException('$what: a list is missing.');
  }

  static int _int(Object? value, String what) {
    if (value is int) return value;
    throw FormatException('$what must be a whole number.');
  }

  static DateTime _day(Object? value, String what) {
    final match = value is String
        ? RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value)
        : null;
    if (match != null) {
      final [y, m, d] = [for (var g = 1; g <= 3; g++) int.parse(match[g]!)];
      final day = DateTime(y, m, d);
      // DateTime(2026, 2, 30) quietly becomes March 2nd.
      if (day.year == y && day.month == m && day.day == d) return day;
    }
    throw FormatException('$what: day must be a date like 2026-12-01.');
  }
}

class BackupMachine {
  const BackupMachine({
    required this.id,
    required this.name,
    required this.category,
  });

  final int id;
  final String name;
  final MachineCategory category;
}

class BackupSession {
  const BackupSession({required this.day, required this.entries});

  final DateTime day;
  final List<BackupEntry> entries;
}

class BackupEntry {
  const BackupEntry({required this.machineId, required this.sets});

  final int machineId;
  final List<BackupSet> sets;
}

class BackupBodyWeight {
  const BackupBodyWeight({required this.day, required this.weightKg});

  final DateTime day;
  final double weightKg;
}

class BackupSet {
  const BackupSet({required this.reps, required this.weightKg});

  final int reps;
  final double weightKg;
}

extension BackupDatabase on AppDatabase {
  /// Everything in the database, sessions and body weights oldest first.
  Future<Backup> exportBackup() => transaction(() async {
    final allMachines = await (select(
      machines,
    )..orderBy([(m) => OrderingTerm.asc(m.id)])).get();
    final allSessions = await (select(
      sessions,
    )..orderBy([(s) => OrderingTerm.asc(s.day)])).get();
    final allEntries = await (select(
      entries,
    )..orderBy([(e) => OrderingTerm.asc(e.position)])).get();
    final allSets = await (select(
      workoutSets,
    )..orderBy([(w) => OrderingTerm.asc(w.position)])).get();
    final allBodyWeights = await (select(
      bodyWeights,
    )..orderBy([(w) => OrderingTerm.asc(w.day)])).get();

    final setsOf = <int, List<BackupSet>>{};
    for (final w in allSets) {
      (setsOf[w.entryId] ??= []).add(
        BackupSet(reps: w.reps, weightKg: w.weightKg),
      );
    }
    final entriesOf = <int, List<BackupEntry>>{};
    for (final e in allEntries) {
      (entriesOf[e.sessionId] ??= []).add(
        BackupEntry(machineId: e.machineId, sets: setsOf[e.id] ?? []),
      );
    }
    return Backup(
      machines: [
        for (final m in allMachines)
          BackupMachine(id: m.id, name: m.name, category: m.category),
      ],
      sessions: [
        for (final s in allSessions)
          BackupSession(day: s.day, entries: entriesOf[s.id] ?? []),
      ],
      bodyWeights: [
        for (final w in allBodyWeights)
          BackupBodyWeight(day: w.day, weightKg: w.weightKg),
      ],
    );
  });

  /// Deletes everything and loads [backup] instead, all or nothing.
  Future<void> replaceWithBackup(Backup backup) => transaction(() async {
    await delete(workoutSets).go();
    await delete(entries).go();
    await delete(sessions).go();
    await delete(machines).go();
    await delete(bodyWeights).go();

    // Machines keep their ids, so exporting again gives the same file.
    for (final m in backup.machines) {
      await into(machines).insert(
        MachinesCompanion.insert(
          id: Value(m.id),
          name: m.name,
          category: m.category,
        ),
      );
    }
    for (final s in backup.sessions) {
      final sessionId = await into(sessions)
          .insert(SessionsCompanion.insert(day: s.day));
      for (final (i, e) in s.entries.indexed) {
        final entryId = await into(entries).insert(
          EntriesCompanion.insert(
            sessionId: sessionId,
            machineId: e.machineId,
            position: i,
          ),
        );
        await batch((b) {
          b.insertAll(workoutSets, [
            for (final (j, set) in e.sets.indexed)
              WorkoutSetsCompanion.insert(
                entryId: entryId,
                reps: set.reps,
                weightKg: set.weightKg,
                position: j,
              ),
          ]);
        });
      }
    }
    await batch((b) {
      b.insertAll(bodyWeights, [
        for (final w in backup.bodyWeights)
          BodyWeightsCompanion.insert(day: w.day, weightKg: w.weightKg),
      ]);
    });
  });
}
