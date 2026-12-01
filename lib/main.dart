import 'package:material_ui/material_ui.dart';

import 'data/database.dart';
import 'ui/app.dart';

void main() {
  runApp(LiftbookApp(database: AppDatabase()));
}
