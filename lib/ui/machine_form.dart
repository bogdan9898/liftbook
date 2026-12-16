import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/trash.dart';
import 'app.dart';
import 'widgets.dart';

/// Opens the add/edit machine dialog and saves the result.
/// Returns the machine's id, or null if cancelled.
Future<int?> showMachineForm(BuildContext context, {Machine? machine}) async {
  final db = DatabaseScope.of(context);
  final others = (await db.watchMachines().first)
      .where((m) => m.id != machine?.id)
      .map((m) => m.name.toLowerCase())
      .toSet();
  if (!context.mounted) return null;
  final result = await showDialog<(String, MachineCategory)>(
    context: context,
    builder: (context) => _MachineForm(machine: machine, takenNames: others),
  );
  if (result == null) return null;
  final (name, category) = result;
  if (machine == null) return db.addMachine(name, category);
  await db.updateMachine(machine.id, name, category);
  return machine.id;
}

class _MachineForm extends StatefulWidget {
  const _MachineForm({this.machine, required this.takenNames});

  final Machine? machine;
  final Set<String> takenNames;

  @override
  State<_MachineForm> createState() => _MachineFormState();
}

class _MachineFormState extends State<_MachineForm> {
  late final _name = TextEditingController(text: widget.machine?.name);
  late MachineCategory? _category = widget.machine?.category;

  String? get _nameError {
    final name = _name.text.trim();
    if (widget.takenNames.contains(name.toLowerCase())) {
      return 'You already have a machine with this name';
    }
    return null;
  }

  bool get _canSave =>
      _name.text.trim().isNotEmpty && _category != null && _nameError == null;

  void _save() {
    if (_canSave) Navigator.pop(context, (_name.text.trim(), _category!));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.machine == null ? 'New machine' : 'Edit machine'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _name,
            autofocus: widget.machine == null,
            maxLength: 100,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Name',
              hintText: 'e.g. Lat pulldown',
              errorText: _nameError,
              counterText: '',
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 20),
          Text('Category', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in MachineCategory.values)
                ChoiceChip(
                  avatar: Icon(categoryIcon(c), size: 18),
                  showCheckmark: false,
                  label: Text(c.label),
                  selected: _category == c,
                  onSelected: (selected) =>
                      setState(() => _category = selected ? c : null),
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _canSave ? _save : null,
          child: const Text('Save'),
        ),
      ],
    );
  }
}

/// Asks for a typed confirmation, then deletes a machine with all its
/// sets (restorable from "Recently deleted"). Returns true if deleted.
Future<bool> deleteMachineWithConfirm(
  BuildContext context,
  Machine machine,
) async {
  final db = DatabaseScope.of(context);
  final sets = await db.countSetsOfMachine(machine.id);
  if (!context.mounted) return false;
  final messenger = ScaffoldMessenger.of(context);
  final ok = await confirmTyped(
    context,
    title: 'Delete "${machine.name}"?',
    message: sets == 0
        ? 'This machine has no sets logged.'
        : 'This also deletes its $sets ${sets == 1 ? 'set' : 'sets'} '
              'from all sessions.',
    action: 'Delete',
  );
  if (!ok) return false;
  final trashId = await db.trashMachine(machine.id);
  showDeleted(messenger, db, '"${machine.name}" deleted', trashId);
  return true;
}
