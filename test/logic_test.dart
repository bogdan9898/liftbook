import 'package:flutter_test/flutter_test.dart';
import 'package:liftbook/data/database.dart';
import 'package:liftbook/logic/calendar.dart';
import 'package:liftbook/logic/format.dart';
import 'package:liftbook/logic/search.dart';
import 'package:liftbook/logic/stats.dart';

SetRecord set(DateTime day, int reps, double kg, [int session = 1]) =>
    SetRecord(sessionId: session, day: day, reps: reps, weightKg: kg);

void main() {
  group('periodStart', () {
    test('weeks start on Monday', () {
      // 1 Dec 2026 is a Tuesday.
      expect(
        periodStart(DateTime(2026, 12, 1), StatsPeriod.week),
        DateTime(2026, 11, 30),
      );
      expect(
        periodStart(DateTime(2026, 11, 30), StatsPeriod.week),
        DateTime(2026, 11, 30),
      );
      expect(
        periodStart(DateTime(2026, 12, 6), StatsPeriod.week),
        DateTime(2026, 11, 30),
      );
      expect(
        periodStart(DateTime(2026, 12, 7), StatsPeriod.week),
        DateTime(2026, 12, 7),
      );
    });

    test('a week across new year', () {
      // 1 Jan 2027 is a Friday.
      expect(
        periodStart(DateTime(2027, 1, 1), StatsPeriod.week),
        DateTime(2026, 12, 28),
      );
    });

    test('months start on the 1st', () {
      expect(
        periodStart(DateTime(2026, 12, 31), StatsPeriod.month),
        DateTime(2026, 12, 1),
      );
    });
  });

  test('groupByPeriod sums volume and keeps the heaviest weight', () {
    final sets = [
      set(DateTime(2026, 11, 30), 10, 40, 1), // Mon
      set(DateTime(2026, 11, 30), 8, 45, 1),
      set(DateTime(2026, 12, 2), 6, 50, 2), // Wed, same week
      set(DateTime(2026, 12, 8), 10, 42.5, 3), // next week
    ];

    final days = groupByPeriod(sets, StatsPeriod.day);
    expect(days.map((p) => p.start), [
      DateTime(2026, 11, 30),
      DateTime(2026, 12, 2),
      DateTime(2026, 12, 8),
    ]);
    expect(days[0].volumeKg, 10 * 40 + 8 * 45);
    expect(days[0].heaviestKg, 45);
    expect(days[0].setCount, 2);
    expect(days[0].repCount, 18);
    expect(days[1].sessionId, 2);

    final weeks = groupByPeriod(sets, StatsPeriod.week);
    expect(weeks, hasLength(2));
    expect(weeks[0].volumeKg, 10 * 40 + 8 * 45 + 6 * 50);
    expect(weeks[0].heaviestKg, 50);
    expect(weeks[0].sessionId, isNull);

    final months = groupByPeriod(sets, StatsPeriod.month);
    expect(months.map((p) => p.start), [
      DateTime(2026, 11),
      DateTime(2026, 12),
    ]);
    expect(months[1].volumeKg, 6 * 50 + 10 * 42.5);
  });

  test('groupByPeriod of nothing is empty', () {
    expect(groupByPeriod([], StatsPeriod.week), isEmpty);
  });

  group('format', () {
    test('formatKg', () {
      expect(formatKg(40), '40');
      expect(formatKg(42.5), '42.5');
      expect(formatKg(1.25), '1.25');
      expect(formatKg(12345), '12,345');
      expect(formatKg(1234567.5), '1,234,567.5');
      expect(formatKg(0), '0');
    });

    test('parseKg and parseReps', () {
      expect(parseKg('42,5'), 42.5);
      expect(parseKg(' 40 '), 40);
      expect(parseKg('-1'), isNull);
      expect(parseKg('abc'), isNull);
      expect(parseReps('10'), 10);
      expect(parseReps('0'), isNull);
      expect(parseReps('2.5'), isNull);
    });

    test('dates', () {
      expect(formatDay(DateTime(2026, 12, 1)), 'Tue, 1 Dec 2026');
      expect(
        formatPeriod(DateTime(2026, 11, 30), StatsPeriod.week),
        '30 Nov – 6 Dec 2026',
      );
      expect(
        formatPeriod(DateTime(2026, 12, 7), StatsPeriod.week),
        '7 – 13 Dec 2026',
      );
      expect(
        formatPeriod(DateTime(2026, 12, 1), StatsPeriod.month),
        'December 2026',
      );
      expect(
        formatPeriodShort(DateTime(2026, 12), StatsPeriod.month),
        "Dec '26",
      );
    });
  });

  group('searchMachines', () {
    var nextId = 1;
    Machine m(String name, MachineCategory c) =>
        Machine(id: nextId++, name: name, category: c);
    final machines = [
      m('Chest press', MachineCategory.weight),
      m('Lat pulldown', MachineCategory.cables),
      m('Cable crossover', MachineCategory.cables),
      m('Bicep curl', MachineCategory.dumbbells),
      m('Leg press', MachineCategory.weight),
      m('Shoulder press', MachineCategory.dumbbells),
    ];
    List<String> find(String q) =>
        searchMachines(machines, q).map((x) => x.name).toList();

    test('empty query returns everything', () {
      expect(find('  '), hasLength(machines.length));
    });

    test('finds by part of the name', () {
      expect(find('pulldown').first, 'Lat pulldown');
      expect(
        find('press'),
        containsAll(['Chest press', 'Leg press', 'Shoulder press']),
      );
    });

    test('tolerates typos', () {
      expect(find('pulldwn').first, 'Lat pulldown');
      expect(find('bicpe').first, 'Bicep curl');
    });

    test('finds by category', () {
      expect(find('dumbbells'), containsAll(['Bicep curl', 'Shoulder press']));
      expect(find('cables'), containsAll(['Lat pulldown', 'Cable crossover']));
    });

    test('words in any order', () {
      expect(find('press chest').first, 'Chest press');
    });

    test('nonsense finds nothing', () {
      expect(find('zzzzqq'), isEmpty);
    });
  });

  group('monthGrid', () {
    test('December 2026 starts on a Tuesday', () {
      final cells = monthGrid(DateTime(2026, 12));
      expect(cells.length % 7, 0);
      expect(cells[0], isNull); // Monday 30 Nov is not part of December
      expect(cells[1], DateTime(2026, 12, 1));
      expect(cells.whereType<DateTime>(), hasLength(31));
      expect(cells.whereType<DateTime>().last, DateTime(2026, 12, 31));
    });

    test('a month starting on Monday has no leading blanks', () {
      // 1 Feb 2027 is a Monday; 28 days fill exactly 4 weeks.
      final cells = monthGrid(DateTime(2027, 2));
      expect(cells.first, DateTime(2027, 2, 1));
      expect(cells, hasLength(28));
    });

    test('leap February', () {
      expect(monthGrid(DateTime(2028, 2)).whereType<DateTime>(), hasLength(29));
    });

    test('addMonths crosses years', () {
      expect(addMonths(DateTime(2026, 12), 1), DateTime(2027, 1));
      expect(addMonths(DateTime(2026, 1), -1), DateTime(2025, 12));
    });
  });
}
