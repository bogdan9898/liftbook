import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../logic/search.dart';
import 'app.dart';
import 'machine_form.dart';
import 'widgets.dart';

/// Bottom sheet to pick a machine for a session, with fuzzy search and a
/// shortcut to create a new machine. Returns the machine id, or null.
Future<int?> pickMachine(BuildContext context, {Set<int> exclude = const {}}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _MachinePicker(exclude: exclude),
  );
}

class _MachinePicker extends StatefulWidget {
  const _MachinePicker({required this.exclude});

  final Set<int> exclude;

  @override
  State<_MachinePicker> createState() => _MachinePickerState();
}

class _MachinePickerState extends State<_MachinePicker> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _createNew() async {
    final id = await showMachineForm(context);
    if (id != null && mounted) Navigator.pop(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final db = DatabaseScope.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 1,
      builder: (context, scroll) => StreamBuilder<List<Machine>>(
        stream: db.watchMachines(),
        builder: (context, snapshot) {
          final available = (snapshot.data ?? const <Machine>[])
              .where((m) => !widget.exclude.contains(m.id))
              .toList();
          final found = searchMachines(available, _search.text);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: SearchBar(
                  controller: _search,
                  hintText: 'Search machines',
                  leading: const Icon(Icons.search),
                  elevation: const WidgetStatePropertyAll(0),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.add)),
                title: const Text('New machine'),
                onTap: _createNew,
              ),
              const Divider(height: 1),
              Expanded(
                child: snapshot.data == null
                    ? const SizedBox.shrink()
                    : found.isEmpty
                    ? EmptyState(
                        icon: Icons.search_off,
                        text: available.isEmpty
                            ? 'All your machines are already in this session.'
                            : 'No machines match "${_search.text.trim()}".',
                      )
                    : ListView.builder(
                        controller: scroll,
                        itemCount: found.length,
                        itemBuilder: (context, i) => ListTile(
                          leading: CategoryAvatar(found[i].category),
                          title: Text(found[i].name),
                          subtitle: Text(found[i].category.label),
                          onTap: () => Navigator.pop(context, found[i].id),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
