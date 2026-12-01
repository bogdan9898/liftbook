import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../logic/energy.dart';
import '../logic/format.dart';
import 'app.dart';

/// The total energy lifted in all sessions, what a joule is, how the app
/// estimates it, and everyday examples of the same amount of energy.
class EnergyScreen extends StatelessWidget {
  const EnergyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final db = DatabaseScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Energy lifted')),
      body: StreamBuilder<List<SessionSummary>>(
        stream: db.watchSessionSummaries(),
        builder: (context, snapshot) {
          final sessions = snapshot.data;
          if (sessions == null) return const SizedBox.shrink();
          final volume = sessions.fold<double>(0, (sum, s) => sum + s.volumeKg);
          final count = sessions.where((s) => s.setCount > 0).length;
          return _Body(joules: joulesFromVolume(volume), sessions: count);
        },
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.joules, required this.sessions});

  final double joules;
  final int sessions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final kcal = joules / joulesPerKcal;
    final examples = everydayExamples(joules);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        // The number.
        Card(
          color: colors.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            child: Column(
              children: [
                Icon(Icons.bolt, size: 40, color: colors.onPrimaryContainer),
                const SizedBox(height: 8),
                Text(
                  formatEnergy(joules),
                  style: theme.textTheme.displayMedium?.copyWith(
                    color: colors.onPrimaryContainer,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_joulesInFull(joules)} lifted in '
                  '${plural(sessions, 'session')}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: colors.onPrimaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        _Section(
          title: 'What is a joule?',
          children: [
            const Text(
              'The joule (J) is the unit of energy. One joule is the energy '
              'needed to lift something of about 100 grams, like a small '
              'apple, by 1 meter.',
            ),
            const SizedBox(height: 8),
            Text(
              'A kilojoule (kJ) is 1,000 joules and a megajoule (MJ) is '
              '1,000,000 joules. Food labels use kilocalories: '
              '1 kcal = ${formatKg(joulesPerKcal)} J, so your '
              '${formatEnergy(joules)} is about ${formatAmount(kcal)} kcal.',
            ),
          ],
        ),
        _Section(
          title: 'How Liftbook counts it',
          children: [
            Text(
              'Lifting a weight takes energy: mass × gravity × height. '
              'Liftbook doesn\'t know how far each machine moves its weight, '
              'so it assumes ${formatKg(liftPerRepM)} m per rep:',
            ),
            const SizedBox(height: 8),
            Text(
              'energy = kg × ${formatKg(standardGravity)} m/s² × '
              '${formatKg(liftPerRepM)} m',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontFamily: 'monospace',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'One rep with 40 kg is about '
              '${joulesPerRep(40).round()} J. Every rep of every set adds up '
              'to the number above.',
            ),
            const SizedBox(height: 8),
            Text(
              'It only counts lifting the weight, not lowering it, and not '
              'what your body burned. The body turns only about '
              '${bodyEfficiencyText()} of the energy it burns into '
              'mechanical work (measured in cycling), so your body used '
              'roughly ${bodyKcalRangeText(joules)} for these lifts. '
              'Treat it as a fun estimate.',
            ),
          ],
        ),
        _Section(
          title: 'The same energy could…',
          children: [
            for (final e in examples)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: colors.secondaryContainer,
                  foregroundColor: colors.onSecondaryContainer,
                  child: Icon(_icons[e.kind], size: 20),
                ),
                title: Text(e.headline),
                subtitle: Text(e.detail),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            exampleSources,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

/// "686,700 joules"
String _joulesInFull(double joules) =>
    '${formatAmount(joules.roundToDouble())} joules';

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              DefaultTextStyle.merge(
                style: theme.textTheme.bodyMedium,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: children,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _icons = {
  ExampleKind.car: Icons.directions_car,
  ExampleKind.stairs: Icons.stairs,
  ExampleKind.water: Icons.local_drink,
  ExampleKind.bulb: Icons.lightbulb_outline,
  ExampleKind.kettle: Icons.coffee_maker,
  ExampleKind.food: Icons.restaurant,
};
