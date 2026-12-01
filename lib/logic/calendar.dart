/// The days of [month] laid out in weeks that start on Monday, 7 cells per
/// row. Cells before the 1st and after the last day are null.
List<DateTime?> monthGrid(DateTime month) {
  final first = DateTime(month.year, month.month);
  final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
  final cells = <DateTime?>[
    for (var i = 1; i < first.weekday; i++) null,
    for (var d = 1; d <= daysInMonth; d++) DateTime(month.year, month.month, d),
  ];
  while (cells.length % 7 != 0) {
    cells.add(null);
  }
  return cells;
}

/// First day of the month [delta] months after [month].
DateTime addMonths(DateTime month, int delta) =>
    DateTime(month.year, month.month + delta);
