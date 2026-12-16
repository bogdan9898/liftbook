import 'package:flutter_test/flutter_test.dart';
import 'package:liftbook/data/database.dart';
import 'package:liftbook/logic/calendar.dart';
import 'package:liftbook/logic/energy.dart';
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

  test('groupByPeriod keeps the best set of each period', () {
    final sets = [
      set(DateTime(2026, 11, 30), 10, 40, 1), // Mon
      set(DateTime(2026, 11, 30), 6, 45, 1),
      set(DateTime(2026, 11, 30), 8, 45, 1), // more reps at the same top
      set(DateTime(2026, 11, 30), 5, 45, 1),
      set(DateTime(2026, 12, 2), 6, 50, 2), // Wed, same week
      set(DateTime(2026, 12, 8), 12, 42.5, 3), // next week
    ];

    final days = groupByPeriod(sets, StatsPeriod.day);
    expect(days.map((p) => p.start), [
      DateTime(2026, 11, 30),
      DateTime(2026, 12, 2),
      DateTime(2026, 12, 8),
    ]);
    expect((days[0].heaviestKg, days[0].repsAtHeaviest), (45.0, 8));
    expect(days[1].sessionId, 2);

    final weeks = groupByPeriod(sets, StatsPeriod.week);
    expect(weeks, hasLength(2));
    expect((weeks[0].heaviestKg, weeks[0].repsAtHeaviest), (50.0, 6));
    expect(weeks[0].sessionId, isNull);
    expect((weeks[1].heaviestKg, weeks[1].repsAtHeaviest), (42.5, 12));

    final months = groupByPeriod(sets, StatsPeriod.month);
    expect(months.map((p) => p.start), [
      DateTime(2026, 11),
      DateTime(2026, 12),
    ]);
    expect((months[1].heaviestKg, months[1].repsAtHeaviest), (50.0, 6));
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

    test('formatBestSet', () {
      expect(formatBestSet(55, 8), '55 kg × 8');
      expect(formatBestSet(52.5, 10), '52.5 kg × 10');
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

  group('energy', () {
    test('one rep of 40 kg lifted 0.5 m', () {
      expect(joulesPerRep(40), closeTo(196.133, 0.001));
      expect(joulesFromVolume(10 * 40), closeTo(1961.33, 0.01));
    });

    test('formatEnergy picks the unit', () {
      expect(formatEnergy(850), '850 J');
      expect(formatEnergy(4250), '4.3 kJ');
      expect(formatEnergy(686700), '687 kJ');
      expect(formatEnergy(1234567), '1.2 MJ');
    });

    test('formatAmount and formatDuration', () {
      expect(formatAmount(0.256), '0.26');
      expect(formatAmount(2.0), '2');
      expect(formatAmount(45.4), '45');
      expect(formatAmount(1234.4), '1,234');
      expect(formatDuration(30), '30 seconds');
      expect(formatDuration(600), '10 minutes');
      expect(formatDuration(3.5 * 3600), '3.5 hours');
      expect(formatDuration(4 * 86400), '4 days');
    });

    test('examples are worked out from the total', () {
      final banana = everydayExamples(4184 * 105).last; // exactly one
      expect(banana.headline, 'Match the food energy of 1 banana');
      final car = everydayExamples(1500 * standardGravity * 2).first;
      expect(car.headline, 'Lift a car 2 m into the air');
      final water = everydayExamples(4184 * 80 * 3)[2];
      expect(water.headline, 'Bring 3 liters of water to the boil');
    });

    test('body energy range uses 18-23 % efficiency', () {
      expect(bodyEfficiencyText(), '18–23 %');
      // 4184 J = 1 kcal: 1 / 0.23 = 4.3 and 1 / 0.18 = 5.6
      expect(bodyKcalRangeText(4184), '4.3–5.6 kcal');
    });
  });

  group('body weight', () {
    BodyWeight w(DateTime day, double kg) =>
        BodyWeight(id: 0, day: day, weightKg: kg);
    final weights = [
      w(DateTime(2026, 11, 30), 82), // Monday
      w(DateTime(2026, 12, 2), 81),
      w(DateTime(2026, 12, 6), 80.5), // Sunday: same week
      w(DateTime(2026, 12, 7), 80), // next week
      w(DateTime(2027, 1, 4), 79),
    ];

    test('days are the weights themselves', () {
      final days = groupBodyWeights(weights, StatsPeriod.day);
      expect(days.map((p) => p.averageKg), [82, 81, 80.5, 80, 79]);
      expect(days.every((p) => p.days == 1), isTrue);
    });

    test('weeks, months and years average the days weighed', () {
      final weeks = groupBodyWeights(weights, StatsPeriod.week);
      expect(weeks.map((p) => p.start), [
        DateTime(2026, 11, 30),
        DateTime(2026, 12, 7),
        DateTime(2027, 1, 4),
      ]);
      expect(weeks.first.averageKg, closeTo((82 + 81 + 80.5) / 3, 1e-9));
      expect(weeks.first.days, 3);
      expect(weeks.first.lowestKg, 80.5);
      expect(weeks.first.highestKg, 82);

      final months = groupBodyWeights(weights, StatsPeriod.month);
      expect(months.map((p) => p.start), [
        DateTime(2026, 11),
        DateTime(2026, 12),
        DateTime(2027, 1),
      ]);
      expect(months[1].averageKg, closeTo((81 + 80.5 + 80) / 3, 1e-9));

      final years = groupBodyWeights(weights, StatsPeriod.year);
      expect(years.map((p) => p.start), [DateTime(2026), DateTime(2027)]);
      expect(years.first.averageKg, closeTo((82 + 81 + 80.5 + 80) / 4, 1e-9));
      expect(years.first.days, 4);
    });

    test('nothing logged gives no periods', () {
      expect(groupBodyWeights([], StatsPeriod.year), isEmpty);
    });

    test('formatting', () {
      expect(formatBodyKg(81.4333), '81.4');
      expect(formatBodyKg(80.04), '80.0');
      expect(formatPeriod(DateTime(2026), StatsPeriod.year), '2026');
      expect(
        periodStart(DateTime(2026, 12, 16), StatsPeriod.year),
        DateTime(2026),
      );
    });
  });
}
