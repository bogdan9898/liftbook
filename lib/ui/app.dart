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

  static const _seed = Color(0xFFE8590C);

  ThemeData _theme(Brightness brightness) => ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: _seed, brightness: brightness),
    useMaterial3: true,
  );

  @override
  Widget build(BuildContext context) {
    return DatabaseScope(
      database: database,
      child: MaterialApp(
        title: 'Liftbook',
        debugShowCheckedModeBanner: false,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        home: const HomeScreen(),
      ),
    );
  }
}
