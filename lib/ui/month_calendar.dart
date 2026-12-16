import 'package:material_ui/material_ui.dart';

import '../logic/calendar.dart';
import '../logic/format.dart';
import '../logic/stats.dart';

const _weekdayLetters = ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];

/// Height of one week row of the grid.
const _rowHeight = 44.0;

/// Months are numbered from year 0, so neighbouring months are neighbouring
/// pages.
int _indexOf(DateTime month) => month.year * 12 + month.month - 1;
DateTime _monthAt(int index) => DateTime(index ~/ 12, index % 12 + 1);
int _weeksIn(int index) => monthGrid(_monthAt(index)).length ~/ 7;

/// A month grid (weeks start on Monday) with training days highlighted.
/// The grid follows the finger when swiped left/right and snaps to the
/// previous or next month; the arrows slide it the same way. Months after
/// [today]'s can't be shown and days after [today] can't be tapped.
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
  static const _slide = Duration(milliseconds: 300);

  late final PageController _pages = PageController(
    initialPage: _indexOf(widget.month),
  );

  /// The page the grid is on (or closest to, while it moves).
  late int _page = _indexOf(widget.month);

  /// True while the grid slides because of an arrow or [MonthCalendar.month]
  /// changing, so the pages passed on the way aren't reported back.
  bool _sliding = false;

  /// Counts slides, so a slide cut short by the next one (fast arrow taps)
  /// doesn't end [_sliding] while the next one still runs.
  int _slides = 0;

  int get _lastPage => _indexOf(widget.today);

  @override
  void didUpdateWidget(MonthCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = _indexOf(widget.month);
    if (target != _page) _slideTo(target);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// Slides to [target]. A far month (e.g. "This month") is first jumped
  /// next to, so it always looks like one month sliding in.
  Future<void> _slideTo(int target) async {
    if (!_pages.hasClients) return;
    final slide = ++_slides;
    _sliding = true;
    final distance = target - _page;
    if (distance.abs() > 1) _pages.jumpToPage(target - distance.sign);
    _page = target;
    await _pages.animateToPage(
      target,
      duration: _slide,
      curve: Curves.easeOutCubic,
    );
    if (slide == _slides) _sliding = false;
  }

  void _step(int delta) =>
      widget.onMonthChanged(_monthAt(_indexOf(widget.month) + delta));

  void _onPageChanged(int page) {
    if (_sliding) return;
    _page = page;
    widget.onMonthChanged(_monthAt(page));
  }

  /// Where the pages are, e.g. 5.3 while moving from page 5 to page 6.
  double get _position => _pages.hasClients && _pages.position.haveDimensions
      ? _pages.page!
      : _page.toDouble();

  /// The grid's height, blended between two months with a different
  /// number of weeks while swiping from one to the other.
  double _gridHeight() {
    final page = _position;
    final from = page.floor().clamp(0, _lastPage);
    final to = (from + 1).clamp(0, _lastPage);
    final t = (page - from).clamp(0.0, 1.0);
    return _rowHeight * (_weeksIn(from) * (1 - t) + _weeksIn(to) * t);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isCurrentMonth = _indexOf(widget.month) >= _lastPage;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Previous month',
                icon: const Icon(Icons.chevron_left),
                onPressed: () => _step(-1),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Text(
                    formatPeriod(widget.month, StatsPeriod.month),
                    key: ValueKey(widget.month),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Next month',
                icon: const Icon(Icons.chevron_right),
                onPressed: isCurrentMonth ? null : () => _step(1),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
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
        ),
        const SizedBox(height: 4),
        AnimatedBuilder(
          animation: _pages,
          builder: (context, child) =>
              SizedBox(height: _gridHeight(), child: child),
          child: NotificationListener<ScrollEndNotification>(
            // A finger that caught a slide before its halfway point can
            // bring it back without a page change being reported.
            onNotification: (_) {
              final page = _pages.page?.round();
              if (!_sliding && page != null && page != _page) {
                _onPageChanged(page);
              }
              return false;
            },
            child: PageView.builder(
              controller: _pages,
              itemCount: _lastPage + 1,
              onPageChanged: _onPageChanged,
              // A month fades as it slides away from the middle, so the
              // leaving and the arriving month are easy to tell apart.
              itemBuilder: (context, page) => AnimatedBuilder(
                animation: _pages,
                builder: (context, child) {
                  final away = (_position - page).abs().clamp(0.0, 1.0);
                  return Opacity(opacity: 1 - 0.75 * away, child: child);
                },
                child: _MonthGrid(
                  cells: monthGrid(_monthAt(page)),
                  calendar: widget,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The weeks of one month. Top-aligned and allowed to overflow, because
/// while swiping the grid's height is between two months' heights.
class _MonthGrid extends StatelessWidget {
  const _MonthGrid({required this.cells, required this.calendar});

  final List<DateTime?> cells;
  final MonthCalendar calendar;

  @override
  Widget build(BuildContext context) {
    return OverflowBox(
      alignment: Alignment.topCenter,
      minHeight: 0,
      maxHeight: double.infinity,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var row = 0; row < cells.length; row += 7)
              Row(
                children: [
                  for (final day in cells.sublist(row, row + 7))
                    Expanded(
                      child: _DayCell(day: day, calendar: calendar),
                    ),
                ],
              ),
          ],
        ),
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
    if (day == null) return const SizedBox(height: _rowHeight);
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
      height: _rowHeight,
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
