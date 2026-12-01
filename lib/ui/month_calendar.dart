import 'package:material_ui/material_ui.dart';

import '../logic/calendar.dart';
import '../logic/format.dart';
import '../logic/stats.dart';

const _weekdayLetters = ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];

/// A month grid (weeks start on Monday) with training days highlighted.
/// Swipe left/right or use the arrows to change month. Days after [today]
/// can't be tapped.
class MonthCalendar extends StatefulWidget {
  const MonthCalendar({
    super.key,
    required this.month,
    required this.today,
    required this.trainingDays,
    required this.onMonthChanged,
    required this.onDayTap,
  });

  /// First day of the month shown.
  final DateTime month;
  final DateTime today;
  final Set<DateTime> trainingDays;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<DateTime> onDayTap;

  @override
  State<MonthCalendar> createState() => _MonthCalendarState();
}

class _MonthCalendarState extends State<MonthCalendar> {
  /// Horizontal distance of the current swipe, in logical pixels.
  double _dragDx = 0;

  DateTime get month => widget.month;

  bool get _isCurrentMonth =>
      month.year == widget.today.year && month.month == widget.today.month;

  void _next() {
    if (!_isCurrentMonth) widget.onMonthChanged(addMonths(month, 1));
  }

  void _previous() => widget.onMonthChanged(addMonths(month, -1));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cells = monthGrid(month);
    return GestureDetector(
      // A swipe counts if it was fast or long enough: a slow, long drag has
      // almost no speed when the finger lifts.
      onHorizontalDragStart: (_) => _dragDx = 0,
      onHorizontalDragUpdate: (details) => _dragDx += details.delta.dx,
      onHorizontalDragEnd: (details) {
        final v = details.primaryVelocity ?? 0;
        if (v < -200 || _dragDx < -60) {
          _next();
        } else if (v > 200 || _dragDx > 60) {
          _previous();
        }
      },
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous month',
                icon: const Icon(Icons.chevron_left),
                onPressed: _previous,
              ),
              Expanded(
                child: Text(
                  formatPeriod(month, StatsPeriod.month),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'Next month',
                icon: const Icon(Icons.chevron_right),
                onPressed: _isCurrentMonth ? null : _next,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              for (final letter in _weekdayLetters)
                Expanded(
                  child: Text(
                    letter,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          for (var row = 0; row < cells.length; row += 7)
            Row(
              children: [
                for (final day in cells.sublist(row, row + 7))
                  Expanded(
                    child: _DayCell(day: day, calendar: widget),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.day, required this.calendar});

  final DateTime? day;
  final MonthCalendar calendar;

  @override
  Widget build(BuildContext context) {
    final day = this.day;
    if (day == null) return const SizedBox(height: 44);
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final trained = calendar.trainingDays.contains(day);
    final isToday = day == calendar.today;
    final future = day.isAfter(calendar.today);

    final Color textColor;
    if (trained) {
      textColor = colors.onPrimary;
    } else if (future) {
      textColor = colors.onSurface.withValues(alpha: 0.3);
    } else {
      textColor = colors.onSurface;
    }

    return SizedBox(
      height: 44,
      child: Center(
        child: Material(
          color: trained ? colors.primary : Colors.transparent,
          shape: CircleBorder(
            side: isToday
                ? BorderSide(
                    color: trained ? colors.onSurface : colors.primary,
                    width: 2,
                  )
                : BorderSide.none,
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: future ? null : () => calendar.onDayTap(day),
            child: SizedBox(
              width: 38,
              height: 38,
              child: Center(
                child: Text(
                  '${day.day}',
                  style: textTheme.bodyMedium?.copyWith(
                    color: textColor,
                    fontWeight: trained || isToday ? FontWeight.bold : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
