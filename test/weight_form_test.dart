import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liftbook/data/database.dart';
import 'package:liftbook/ui/app.dart';
import 'package:liftbook/ui/weight_form.dart';
import 'package:material_ui/material_ui.dart';

/// A page with one button that opens the weight dialog like the Weight
/// tab's "+ Weight" button does (no day given: today).
Widget _app(AppDatabase db, {DateTime? day}) => DatabaseScope(
  database: db,
  child: MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () => showWeightForm(context, day: day),
          child: const Text('open'),
        ),
      ),
    ),
  ),
);

/// Lets the database's real async work finish (widget tests run on fake
/// time, where it would never complete), then lets the UI settle.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pumpAndSettle();
  }
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.text('open'));
  await _settle(tester);
}

/// Picks [day] in the dialog's date picker by typing it (en_US: M/D/YYYY),
/// which works whatever month today is.
Future<void> _pickDay(WidgetTester tester, DateTime day) async {
  await tester.tap(find.byIcon(Icons.event));
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.edit_outlined));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.byType(TextField).last,
    '${day.month}/${day.day}/${day.year}',
  );
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

Future<void> _enterKgAndSave(WidgetTester tester, String kg) async {
  await tester.enterText(find.byType(TextField), kg);
  // Let Save become enabled (the field may have started empty).
  await tester.pump();
  await tester.tap(find.text('Save'));
  await _settle(tester);
}

Future<Map<DateTime, double>> _weights(
  WidgetTester tester,
  AppDatabase db,
) async {
  final all = await tester.runAsync(() => db.watchBodyWeights().first);
  return {for (final w in all!) w.day: w.weightKg};
}

void main() {
  late AppDatabase db;
  final today = AppDatabase.dayOf(DateTime.now());
  final yesterday = DateTime(today.year, today.month, today.day - 1);

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  testWidgets('adding a weight for yesterday keeps today\'s weight', (
    tester,
  ) async {
    await tester.runAsync(() => db.setBodyWeight(today, 81.6));
    await tester.pumpWidget(_app(db));
    await _open(tester);

    await _pickDay(tester, yesterday);
    await _enterKgAndSave(tester, '80.9');

    expect(await _weights(tester, db), {today: 81.6, yesterday: 80.9});
    await tester.pumpWidget(const SizedBox());
    await _settle(tester);
  });

  testWidgets('several past days can be typed in one after another', (
    tester,
  ) async {
    await tester.pumpWidget(_app(db));
    for (final (back, kg) in [(3, '82.0'), (2, '81.7'), (1, '81.5')]) {
      await _open(tester);
      await _pickDay(
        tester,
        DateTime(today.year, today.month, today.day - back),
      );
      await _enterKgAndSave(tester, kg);
    }
    expect(await _weights(tester, db), {
      DateTime(today.year, today.month, today.day - 3): 82.0,
      DateTime(today.year, today.month, today.day - 2): 81.7,
      yesterday: 81.5,
    });
    await tester.pumpWidget(const SizedBox());
    await _settle(tester);
  });

  testWidgets('editing a logged day keeps its date fixed', (tester) async {
    await tester.runAsync(() => db.setBodyWeight(yesterday, 81.2));
    await tester.pumpWidget(_app(db, day: yesterday));
    await _open(tester);

    expect(find.text('Edit weight'), findsOneWidget);
    expect(find.widgetWithIcon(TextButton, Icons.event), findsNothing);
    await _enterKgAndSave(tester, '81.4');
    expect(await _weights(tester, db), {yesterday: 81.4});
    await tester.pumpWidget(const SizedBox());
    await _settle(tester);
  });

  testWidgets('adding on a day that has a weight says it replaces it', (
    tester,
  ) async {
    await tester.runAsync(() => db.setBodyWeight(today, 81.6));
    await tester.pumpWidget(_app(db));
    await _open(tester);

    expect(find.text('Log weight'), findsOneWidget);
    expect(find.text('Replaces 81.6 kg logged that day'), findsOneWidget);
    await _pickDay(tester, yesterday);
    expect(find.textContaining('Replaces'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await _settle(tester);
  });
}
