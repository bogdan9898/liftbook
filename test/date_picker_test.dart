import 'package:flutter_test/flutter_test.dart';
import 'package:liftbook/ui/app.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the date picker starts weeks on Monday', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [mondayFirstLocalizations],
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDatePicker(
              context: context,
              initialDate: DateTime(2026, 12, 16),
              firstDate: DateTime(2000),
              lastDate: DateTime(2026, 12, 31),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    final context = tester.element(find.text('open'));
    expect(MaterialLocalizations.of(context).firstDayOfWeekIndex, 1);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    // 1 Dec 2026 is a Tuesday: second column, right of 7 Dec (Monday)
    // which is the first column of the next row.
    final first = tester.getCenter(find.text('1'));
    final monday = tester.getCenter(find.text('7'));
    final sunday = tester.getCenter(find.text('6'));
    expect(first.dx, greaterThan(monday.dx));
    expect(sunday.dx, greaterThan(first.dx));
    expect(sunday.dy, first.dy);
  });
}
