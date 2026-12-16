import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import 'home_screen.dart';

/// Gives every screen access to the database.
class DatabaseScope extends InheritedWidget {
  const DatabaseScope({
    super.key,
    required this.database,
    required super.child,
  });

  final AppDatabase database;

  static AppDatabase of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DatabaseScope>()!.database;

  @override
  bool updateShouldNotify(DatabaseScope oldWidget) =>
      database != oldWidget.database;
}

class LiftbookApp extends StatelessWidget {
  const LiftbookApp({super.key, required this.database});

  final AppDatabase database;

  /// Used when the phone has no Material You colors (Android 11 and older).
  static const _fallbackSeed = Color(0xFFE8590C);

  ThemeData _theme(ColorScheme? system, Brightness brightness) => ThemeData(
    colorScheme:
        system ??
        ColorScheme.fromSeed(seedColor: _fallbackSeed, brightness: brightness),
    useMaterial3: true,
  );

  @override
  Widget build(BuildContext context) {
    return DatabaseScope(
      database: database,
      // Material You: the phone's own colors (from the wallpaper or the
      // colors picked in Android's settings).
      child: DynamicColorBuilder(
        builder: (lightSystem, darkSystem) => MaterialApp(
          title: 'Liftbook',
          debugShowCheckedModeBanner: false,
          theme: _theme(lightSystem, Brightness.light),
          darkTheme: _theme(darkSystem, Brightness.dark),
          // Date pickers start weeks on Monday, like the rest of the app.
          localizationsDelegates: const [mondayFirstLocalizations],
          home: const HomeScreen(),
        ),
      ),
    );
  }
}

/// Flutter's built-in English texts, with weeks starting on Monday (the
/// built-in ones start on Sunday, US style).
const LocalizationsDelegate<MaterialLocalizations> mondayFirstLocalizations =
    _MondayFirstDelegate();

class _MondayFirstLocalizations extends DefaultMaterialLocalizations {
  const _MondayFirstLocalizations();

  /// 0 = Sunday, 1 = Monday.
  @override
  int get firstDayOfWeekIndex => 1;
}

class _MondayFirstDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _MondayFirstDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'en';

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture(const _MondayFirstLocalizations());

  @override
  bool shouldReload(_MondayFirstDelegate old) => false;
}
