import 'package:fuzzy/fuzzy.dart';

import '../data/database.dart';

/// Fuzzy search over machine name and category, best match first.
/// An empty query returns all machines unchanged.
List<Machine> searchMachines(List<Machine> machines, String query) {
  final q = query.trim();
  if (q.isEmpty) return machines;
  final fuzzy = Fuzzy<Machine>(
    machines,
    options: FuzzyOptions<Machine>(
      keys: [
        WeightedKey(name: 'name', getter: (m) => m.name, weight: 2),
        WeightedKey(
          name: 'category',
          getter: (m) => m.category.label,
          weight: 1,
        ),
      ],
      threshold: 0.4,
      // Match each word on its own, so "press chest" finds "Chest press".
      tokenize: true,
      // Don't punish matches far from the start of the name.
      distance: 1000,
    ),
  );
  return [for (final r in fuzzy.search(q)) r.item];
}
