import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/trash.dart';

IconData categoryIcon(MachineCategory category) {
  switch (category) {
    case MachineCategory.cables:
      return Icons.cable;
    case MachineCategory.weight:
      return Icons.layers;
    case MachineCategory.dumbbells:
      return Icons.fitness_center;
  }
}

class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar(this.category, {super.key});

  final MachineCategory category;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CircleAvatar(
      backgroundColor: colors.secondaryContainer,
      foregroundColor: colors.onSecondaryContainer,
      child: Icon(categoryIcon(category), size: 20),
    );
  }
}

/// A centered hint shown when a list is empty.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: theme.colorScheme.outline),
            const SizedBox(height: 16),
            Text(
              text,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks "are you sure?" and returns true if the user confirmed. Not for
/// deleting or replacing data: that's [confirmTyped].
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return result ?? false;
}

void showMessage(BuildContext context, String text, {SnackBarAction? action}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), action: action));
}

/// Asks before deleting or replacing data. The action button only works
/// after typing [word] (any case), so nothing goes by a stray tap.
/// Returns true if confirmed.
Future<bool> confirmTyped(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  String word = 'delete',
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => _TypedConfirm(
      title: title,
      message: message,
      action: action,
      word: word,
    ),
  );
  return result ?? false;
}

class _TypedConfirm extends StatefulWidget {
  const _TypedConfirm({
    required this.title,
    required this.message,
    required this.action,
    required this.word,
  });

  final String title;
  final String message;
  final String action;
  final String word;

  @override
  State<_TypedConfirm> createState() => _TypedConfirmState();
}

class _TypedConfirmState extends State<_TypedConfirm> {
  final _typed = TextEditingController();

  bool get _ok => _typed.text.trim().toLowerCase() == widget.word;

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.message),
          const SizedBox(height: 16),
          TextField(
            controller: _typed,
            autofocus: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: 'Type "${widget.word}" to confirm',
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) {
              if (_ok) Navigator.pop(context, true);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: colors.error,
            foregroundColor: colors.onError,
          ),
          onPressed: _ok ? () => Navigator.pop(context, true) : null,
          child: Text(widget.action),
        ),
      ],
    );
  }
}

/// "… deleted" with Undo, which puts the trash item back.
/// [messenger] is taken before a screen closes, so the message survives it.
void showDeleted(
  ScaffoldMessengerState messenger,
  AppDatabase db,
  String text,
  int trashId,
) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          '$text. It\'s in Recently deleted for '
          '$trashKeepDays days.',
        ),
        duration: const Duration(seconds: 8),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            try {
              await db.restoreTrash(trashId);
            } on RestoreConflict catch (e) {
              messenger.showSnackBar(SnackBar(content: Text(e.message)));
            }
          },
        ),
      ),
    );
}
