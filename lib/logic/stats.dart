import '../data/database.dart';

enum StatsPeriod {
  day('Day'),
  week('Week'),
  month('Month');

  const StatsPeriod(this.label);
  final String label;
}

/// Totals of one machine over one day, week or month.
class PeriodStats {
  PeriodStats(this.start);

  /// First day of the period (weeks start on Monday).
  final DateTime start;

  /// Sum of reps × kg over all sets.
  double volumeKg = 0;

  /// Heaviest weight of any set.
  double heaviestKg = 0;

  int setCount = 0;
  int repCount = 0;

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

/// Groups a machine's sets into periods, oldest first. Only periods with at
/// least one set are returned.
List<PeriodStats> groupByPeriod(List<SetRecord> sets, StatsPeriod period) {
  final byStart = <DateTime, PeriodStats>{};
  for (final set in sets) {
    final start = periodStart(set.day, period);
    final stats = byStart.putIfAbsent(start, () => PeriodStats(start));
    stats.volumeKg += set.reps * set.weightKg;
    if (set.weightKg > stats.heaviestKg) stats.heaviestKg = set.weightKg;
    stats.setCount += 1;
    stats.repCount += set.reps;
    if (period == StatsPeriod.day) stats.sessionId = set.sessionId;
  }
  return byStart.values.toList()..sort((a, b) => a.start.compareTo(b.start));
}
