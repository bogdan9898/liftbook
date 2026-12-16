import '../logic/stats.dart';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
const _monthsLong = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "Mon, 1 Dec 2026"
String formatDay(DateTime d) =>
    '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]} ${d.year}';

/// "Wed, 16 Dec 2026, 21:43"
String formatDayTime(DateTime t) =>
    '${formatDay(t)}, ${t.hour.toString().padLeft(2, '0')}:'
    '${t.minute.toString().padLeft(2, '0')}';

/// "1 Dec"
String formatShortDay(DateTime d) => '${d.day} ${_months[d.month - 1]}';

/// Label of a period in the stats list.
String formatPeriod(DateTime start, StatsPeriod period) {
  switch (period) {
    case StatsPeriod.day:
      return formatDay(start);
    case StatsPeriod.week:
      final end = DateTime(start.year, start.month, start.day + 6);
      final startText = start.month == end.month
          ? '${start.day}'
          : formatShortDay(start);
      return '$startText – ${formatShortDay(end)} ${end.year}';
    case StatsPeriod.month:
      return '${_monthsLong[start.month - 1]} ${start.year}';
    case StatsPeriod.year:
      return '${start.year}';
  }
}

/// Short label of a period under a chart bar.
String formatPeriodShort(DateTime start, StatsPeriod period) {
  switch (period) {
    case StatsPeriod.day:
    case StatsPeriod.week:
      return formatShortDay(start);
    case StatsPeriod.month:
      return "${_months[start.month - 1]} '${(start.year % 100).toString().padLeft(2, '0')}";
    case StatsPeriod.year:
      return '${start.year}';
  }
}

/// A weight or volume in kg without the unit: "40", "42.5", "12,345".
String formatKg(double kg) {
  final rounded = (kg * 100).round() / 100;
  final whole = rounded.truncate();
  final fraction = ((rounded - whole).abs() * 100).round();
  final wholeText = _thousands(whole);
  if (fraction == 0) return wholeText;
  var fractionText = fraction.toString().padLeft(2, '0');
  if (fractionText.endsWith('0')) fractionText = fractionText.substring(0, 1);
  return '$wholeText.$fractionText';
}

String _thousands(int n) {
  final digits = n.abs().toString();
  final out = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  return out.toString();
}

/// A body weight or an average of them, always to 0.1 kg: "81.4", "80.0",
/// so a list of them lines up.
String formatBodyKg(double kg) => ((kg * 10).round() / 10).toStringAsFixed(1);

/// A volume total in whole kg without the unit: "12,346".
String formatVolume(double kg) => formatKg(kg.roundToDouble());

/// A set's weight and reps: "55 kg × 8".
String formatBestSet(double kg, int reps) => '${formatKg(kg)} kg × $reps';

/// Parses a weight typed by the user; accepts "42.5" and "42,5".
double? parseKg(String text) {
  final value = double.tryParse(text.trim().replaceAll(',', '.'));
  if (value == null || value < 0 || value.isNaN || value.isInfinite) {
    return null;
  }
  return value;
}

/// Parses a rep count typed by the user (a whole number of at least 1).
int? parseReps(String text) {
  final value = int.tryParse(text.trim());
  if (value == null || value < 1) return null;
  return value;
}

String plural(int n, String one, [String? many]) =>
    '$n ${n == 1 ? one : (many ?? '${one}s')}';
