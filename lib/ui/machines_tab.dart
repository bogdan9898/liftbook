import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../logic/search.dart';
import 'app.dart';
import 'machine_form.dart';
import 'machine_stats_screen.dart';
import 'widgets.dart';

class MachinesTab extends StatefulWidget {
  const MachinesTab({super.key});

  @override
  State<MachinesTab> createState() => _MachinesTabState();
}

class _MachinesTabState extends State<MachinesTab> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = DatabaseScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Machines')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showMachineForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Machine'),
      ),
      body: StreamBuilder<List<Machine>>(
        stream: db.watchMachines(),
        builder: (context, snapshot) {
          final all = snapshot.data;
          if (all == null) return const SizedBox.shrink();
          if (all.isEmpty) {
            return const EmptyState(
              icon: Icons.fitness_center,
              text: 'No machines yet.\nTap "Machine" to add your first one.',
            );
          }
          final found = searchMachines(all, _search.text);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: SearchBar(
                  controller: _search,
                  hintText: 'Search name or category',
                  leading: const Icon(Icons.search),
                  elevation: const WidgetStatePropertyAll(0),
                  trailing: [
                    if (_search.text.isNotEmpty)
                      IconButton(
                        tooltip: 'Clear',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(_search.clear),
                      ),
                  ],
                  onChanged: (_) => setState(() {}),
                ),
              ),
              Expanded(
                child: found.isEmpty
                    ? EmptyState(
                        icon: Icons.search_off,
                        text: 'No machines match "${_search.text.trim()}".',
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 88),
                        itemCount: found.length,
                        itemBuilder: (context, i) =>
                            _MachineTile(machine: found[i]),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MachineTile extends StatelessWidget {
  const _MachineTile({required this.machine});

  final Machine machine;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: CategoryAvatar(machine.category),
      title: Text(machine.name),
      subtitle: Text(machine.category.label),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => MachineStatsScreen(machineId: machine.id),
        ),
      ),
      trailing: PopupMenuButton<String>(
        tooltip: 'More',
        onSelected: (action) {
          if (action == 'edit') showMachineForm(context, machine: machine);
          if (action == 'delete') deleteMachineWithConfirm(context, machine);
        },
        itemBuilder: (_) => const [
          PopupMenuItem(
            value: 'edit',
            child: ListTile(
              leading: Icon(Icons.edit_outlined),
              title: Text('Edit'),
            ),
          ),
          PopupMenuItem(
            value: 'delete',
            child: ListTile(
              leading: Icon(Icons.delete_outline),
              title: Text('Delete'),
            ),
          ),
        ],
      ),
    );
  }
}
