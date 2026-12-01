import '../data/database.dart';

enum StatsPeriod {
  day('Day'),
  week('Week'),
  month('Month');

  const StatsPeriod(this.label);
  final String label;
}

/// The best set of one machine in one day, week or month.
class PeriodStats {
  PeriodStats(this.start);

  /// First day of the period (weeks start on Monday).
  final DateTime start;

  /// Heaviest weight of any set.
  double heaviestKg = 0;

  /// Most reps done at [heaviestKg] (so 55 kg × 5 and 55 kg × 10 differ).
  int repsAtHeaviest = 0;

  /// The session of a day period (used to open it from the stats screen).
  int? sessionId;
}

/// First day of the period that [day] falls in.
DateTime periodStart(DateTime day, StatsPeriod period) {
  switch (period) {
    case StatsPeriod.day:
      return DateTime(day.year, day.month, day.day);
    case StatsPeriod.week:
      // DateTime.weekday: Monday = 1 … Sunday = 7. Building the date from
      // parts (not subtracting a Duration) keeps it right across DST changes.
      return DateTime(day.year, day.month, day.day - (day.weekday - 1));
    case StatsPeriod.month:
      return DateTime(day.year, day.month);
  }
}

/// Groups a machine's sets into periods with their best set, oldest first.
/// Only periods with at least one set are returned.
List<PeriodStats> groupByPeriod(List<SetRecord> sets, StatsPeriod period) {
  final byStart = <DateTime, PeriodStats>{};
  for (final set in sets) {
    final start = periodStart(set.day, period);
    final stats = byStart.putIfAbsent(start, () => PeriodStats(start));
    if (set.weightKg > stats.heaviestKg) {
      stats.heaviestKg = set.weightKg;
      stats.repsAtHeaviest = set.reps;
    } else if (set.weightKg == stats.heaviestKg &&
        set.reps > stats.repsAtHeaviest) {
      stats.repsAtHeaviest = set.reps;
    }
    if (period == StatsPeriod.day) stats.sessionId = set.sessionId;
  }
  return byStart.values.toList()..sort((a, b) => a.start.compareTo(b.start));
}
