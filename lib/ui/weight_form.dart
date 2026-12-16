import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/trash.dart';
import '../logic/format.dart';
import 'app.dart';
import 'widgets.dart';

/// What the weight dialog was closed with.
sealed class _Result {
  const _Result();
}

class _Save extends _Result {
  const _Save(this.day, this.kg);
  final DateTime day;
  final double kg;
}

class _Delete extends _Result {
  const _Delete();
}

/// Opens the weight dialog and saves the result.
///
/// Without [day]: adds a weight, for today or any past day picked in the
/// dialog (e.g. weights noted on paper). It never changes another day;
/// a day that already has a weight gets it replaced, and the dialog says
/// so first.
///
/// With [day] (a day that has a weight): edits or deletes (with Undo) that
/// day's weight. Its date can't be changed there.
Future<void> showWeightForm(BuildContext context, {DateTime? day}) async {
  final db = DatabaseScope.of(context);
  final logged = {
    for (final w in await db.watchBodyWeights().first) w.day: w.weightKg,
  };
  final last = await db.lastBodyWeight();
  if (!context.mounted) return;
  final initialDay = AppDatabase.dayOf(day ?? DateTime.now());
  final existing = day == null ? null : logged[initialDay];
  final result = await showDialog<_Result>(
    context: context,
    builder: (_) => _WeightForm(
      day: initialDay,
      kg: existing ?? last?.weightKg,
      editing: existing != null,
      logged: logged,
    ),
  );
  switch (result) {
    case null:
      return;
    case _Save(:final day, :final kg):
      await db.setBodyWeight(day, kg);
    case _Delete():
      if (!context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final ok = await confirmTyped(
        context,
        title: 'Delete this weight?',
        message: '${formatBodyKg(existing!)} kg on ${formatDay(initialDay)}.',
        action: 'Delete',
      );
      if (!ok) return;
      final trashId = await db.trashBodyWeight(initialDay);
      showDeleted(
        messenger,
        db,
        'Weight of ${formatDay(initialDay)} deleted',
        trashId,
      );
  }
}

class _WeightForm extends StatefulWidget {
  const _WeightForm({
    required this.day,
    required this.kg,
    required this.editing,
    required this.logged,
  });

  final DateTime day;
  final double? kg;

  /// Editing [day]'s weight: its date is fixed and it can be deleted.
  /// Otherwise adding one, for any day picked.
  final bool editing;

  /// The weight of every day that has one.
  final Map<DateTime, double> logged;

  @override
  State<_WeightForm> createState() => _WeightFormState();
}

/// The exact weight for the text field (no thousands separator): "81.45".
String _fieldText(double kg) => formatKg(kg).replaceAll(',', '');

class _WeightFormState extends State<_WeightForm> {
  late DateTime _day = widget.day;
  late final _weight = TextEditingController(
    text: widget.kg == null ? null : _fieldText(widget.kg!),
  );

  double? get _value {
    final kg = parseKg(_weight.text);
    return kg == null || kg <= 0 ? null : kg;
  }

  /// Weight already logged on the picked day that saving would replace.
  double? get _replaces => widget.editing ? null : widget.logged[_day];

  @override
  void initState() {
    super.initState();
    // Select the prefilled text so typing replaces it.
    _weight.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _weight.text.length,
    );
  }

  @override
  void dispose() {
    _weight.dispose();
    super.dispose();
  }

  void _save() {
    if (_value != null) Navigator.pop(context, _Save(_day, _value!));
  }

  Future<void> _pickDay() async {
    final today = AppDatabase.dayOf(DateTime.now());
    final day = await showDatePicker(
      context: context,
      helpText: 'Weight of',
      initialDate: _day,
      firstDate: DateTime(2000),
      lastDate: today,
    );
    if (day != null) setState(() => _day = AppDatabase.dayOf(day));
  }

  void _step(int sign) {
    final next = ((_value ?? widget.kg ?? 0) * 10 + sign).round() / 10;
    if (next <= 0) return;
    setState(() => _weight.text = _fieldText(next));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final today = AppDatabase.dayOf(DateTime.now());
    final replaces = _replaces;
    return AlertDialog(
      title: Text(widget.editing ? 'Edit weight' : 'Log weight'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.editing)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.event, color: colors.onSurfaceVariant),
                  const SizedBox(width: 8),
                  Text(_day == today ? 'Today' : formatDay(_day)),
                ],
              ),
            )
          else
            TextButton.icon(
              onPressed: _pickDay,
              icon: const Icon(Icons.event),
              label: Text(_day == today ? 'Today' : formatDay(_day)),
            ),
          const SizedBox(height: 8),
          TextField(
            controller: _weight,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
            decoration: InputDecoration(
              labelText: 'Body weight',
              suffixText: 'kg',
              helperText: replaces == null
                  ? null
                  : 'Replaces ${formatBodyKg(replaces)} kg logged that day',
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: '0.1 kg less',
                    icon: const Icon(Icons.remove),
                    onPressed: () => _step(-1),
                  ),
                  IconButton(
                    tooltip: '0.1 kg more',
                    icon: const Icon(Icons.add),
                    onPressed: () => _step(1),
                  ),
                ],
              ),
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _save(),
          ),
        ],
      ),
      actions: [
        if (widget.editing)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: colors.error),
            onPressed: () => Navigator.pop(context, const _Delete()),
            child: const Text('Delete'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _value == null ? null : _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
