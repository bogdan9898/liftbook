import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/format.dart';

/// Asks for reps and weight. Returns null if cancelled.
Future<(int, double)?> showSetForm(
  BuildContext context, {
  required String title,
  int? reps,
  double? weightKg,
}) {
  return showDialog<(int, double)>(
    context: context,
    builder: (_) => _SetForm(title: title, reps: reps, weightKg: weightKg),
  );
}

class _SetForm extends StatefulWidget {
  const _SetForm({required this.title, this.reps, this.weightKg});

  final String title;
  final int? reps;
  final double? weightKg;

  @override
  State<_SetForm> createState() => _SetFormState();
}

class _SetFormState extends State<_SetForm> {
  late final _reps = TextEditingController(text: widget.reps?.toString());
  late final _weight = TextEditingController(
    text: widget.weightKg == null
        ? null
        : formatKg(widget.weightKg!).replaceAll(',', ''),
  );

  int? get _repsValue => parseReps(_reps.text);
  double? get _weightValue => parseKg(_weight.text);
  bool get _valid => _repsValue != null && _weightValue != null;

  void _save() {
    if (_valid) Navigator.pop(context, (_repsValue!, _weightValue!));
  }

  @override
  void initState() {
    super.initState();
    // Select the prefilled text so typing replaces it.
    _reps.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _reps.text.length,
    );
  }

  @override
  void dispose() {
    _reps.dispose();
    _weight.dispose();
    super.dispose();
  }

  Widget _stepper(TextEditingController c, num step, bool decimal) {
    void change(int sign) {
      final current = decimal
          ? (parseKg(c.text) ?? 0)
          : (parseReps(c.text) ?? 0);
      final next = current + sign * step;
      if (next < (decimal ? 0 : 1)) return;
      setState(
        () => c.text = decimal
            ? formatKg(next.toDouble()).replaceAll(',', '')
            : '$next',
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Less',
          icon: const Icon(Icons.remove),
          onPressed: () => change(-1),
        ),
        IconButton(
          tooltip: 'More',
          icon: const Icon(Icons.add),
          onPressed: () => change(1),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _reps,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: 'Reps',
              suffixIcon: _stepper(_reps, 1, false),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _weight,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
            decoration: InputDecoration(
              labelText: 'Weight',
              suffixText: 'kg',
              suffixIcon: _stepper(_weight, 2.5, true),
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _save(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _valid ? _save : null,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
