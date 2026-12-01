// Energy lifted, estimated from reps × kg, and comparisons that make the
// number easier to picture.

/// Standard gravity, m/s² (exact, by definition).
const standardGravity = 9.80665;

/// Assumed vertical distance the weight moves in one rep, in meters. The app
/// doesn't know each machine's range of motion; 0.5 m is a typical value.
const liftPerRepM = 0.5;

/// 1 kcal (food Calorie, thermochemical) = 4184 J (exact, by definition).
const joulesPerKcal = 4184.0;

/// 1 Wh = 3600 J (exact).
const joulesPerWh = 3600.0;

/// Specific heat of liquid water, J/(kg·K), at 25 °C (NIST Chemistry WebBook).
const waterSpecificHeat = 4184.0;

/// Food energy of one medium raw banana (118 g), kcal (USDA SR28, 09040).
const bananaKcal = 105.0;

/// Gross efficiency of the human body doing mechanical work: 18–23 %
/// (cycling; Hopker et al., Int J Sports Med 2009).
const bodyEfficiencyLow = 0.18;
const bodyEfficiencyHigh = 0.23;

// Round example values (not measurements).
const carKg = 1500.0;
const personKg = 75.0;
const floorHeightM = 3.0;
const ledBulbW = 10.0;
const kettleW = 2000.0;

const exampleSources =
    'Sources: 1 kcal = 4,184 J and g = 9.80665 m/s² are '
    'exact (NIST). Banana: USDA, one medium raw banana (118 g) = 105 kcal. '
    'Body efficiency: Hopker et al., Int J Sports Med 2009, 18–23 % in '
    'cycling. Water: about 4.18 kJ per kg per °C (NIST). The car, person, '
    'bulb and kettle are round example values.';

enum ExampleKind { car, stairs, water, bulb, kettle, food }

/// One everyday way to spend the same energy.
class EnergyExample {
  const EnergyExample(this.kind, this.headline, this.detail);

  final ExampleKind kind;
  final String headline;
  final String detail;
}

/// Everyday examples of [joules] of energy.
List<EnergyExample> everydayExamples(double joules) {
  final carHeight = joules / (carKg * standardGravity);
  final climb = joules / (personKg * standardGravity);
  const joulesPerLiter = waterSpecificHeat * 80; // 1 kg, 20 → 100 °C
  final kcal = joules / joulesPerKcal;
  return [
    EnergyExample(
      ExampleKind.car,
      'Lift a car ${formatAmount(carHeight)} m into the air',
      'A ${_thousands(carKg.round())} kg car, lifted straight up.',
    ),
    EnergyExample(
      ExampleKind.stairs,
      'Carry a person up ${_count(climb / floorHeightM, 'floor')}',
      'A ${personKg.round()} kg person, ${formatAmount(climb)} m up, '
          'at ${floorHeightM.round()} m per floor.',
    ),
    EnergyExample(
      ExampleKind.water,
      'Bring ${_count(joules / joulesPerLiter, 'liter')} of water '
          'to the boil',
      'From 20 °C to 100 °C, about ${(joulesPerLiter / 1000).round()} kJ '
          'per liter, if no heat is lost.',
    ),
    EnergyExample(
      ExampleKind.bulb,
      'Light an LED bulb for ${formatDuration(joules / ledBulbW)}',
      'A ${ledBulbW.round()} W bulb uses ${ledBulbW.round()} joules every '
          'second.',
    ),
    EnergyExample(
      ExampleKind.kettle,
      'Run a kettle for ${formatDuration(joules / kettleW)}',
      'A ${_thousands(kettleW.round())} W kettle uses '
          '${_thousands(kettleW.round())} joules every second.',
    ),
    EnergyExample(
      ExampleKind.food,
      'Match the food energy of ${_count(kcal / bananaKcal, 'banana')}',
      '${formatAmount(kcal)} kcal, and a medium banana has '
          '${bananaKcal.round()} kcal.',
    ),
  ];
}

/// "18–23 %"
String bodyEfficiencyText() =>
    '${(bodyEfficiencyLow * 100).round()}–'
    '${(bodyEfficiencyHigh * 100).round()} %';

/// What the body burned for [joules] of lifting: "3,000–3,800 kcal".
String bodyKcalRangeText(double joules) {
  final kcal = joules / joulesPerKcal;
  return '${formatAmount(kcal / bodyEfficiencyHigh)}–'
      '${formatAmount(kcal / bodyEfficiencyLow)} kcal';
}

/// Energy to lift [kg] once by [liftPerRepM]: m·g·h, in joules.
double joulesPerRep(double kg) => kg * standardGravity * liftPerRepM;

/// Energy of all reps, given their total reps × kg ("volume"), in joules.
double joulesFromVolume(double volumeKg) =>
    volumeKg * standardGravity * liftPerRepM;

/// "850 J", "4.2 kJ", "687 kJ", "1.25 MJ".
String formatEnergy(double joules) {
  if (joules < 1000) return '${joules.round()} J';
  if (joules < 1e6) return '${formatAmount(joules / 1000)} kJ';
  if (joules < 1e9) return '${formatAmount(joules / 1e6)} MJ';
  return '${formatAmount(joules / 1e9)} GJ';
}

/// A count for the comparisons: "0.25", "2.3", "45", "1,234".
String formatAmount(double x) {
  if (x >= 100) return _thousands(x.round());
  if (x >= 10) return x.round().toString();
  if (x >= 1) return _trim(x.toStringAsFixed(1));
  return _trim(x.toStringAsFixed(2));
}

/// "45 seconds", "12 minutes", "3.5 hours", "4 days".
String formatDuration(double seconds) {
  if (seconds < 90) return '${formatAmount(seconds)} seconds';
  final minutes = seconds / 60;
  if (minutes < 90) return '${formatAmount(minutes)} minutes';
  final hours = minutes / 60;
  if (hours < 48) return '${formatAmount(hours)} hours';
  return '${formatAmount(hours / 24)} days';
}

/// "1 banana", "2.5 bananas".
String _count(double x, String unit) {
  final n = formatAmount(x);
  return '$n ${n == '1' ? unit : '${unit}s'}';
}

String _trim(String s) =>
    s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;

String _thousands(int n) {
  final digits = n.toString();
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  return out.toString();
}
