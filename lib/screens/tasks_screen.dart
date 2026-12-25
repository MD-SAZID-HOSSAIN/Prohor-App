import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../task_list.dart';
import '../widgets/confirm_delete.dart';

/// Add, edit, delete, finish and reopen to-dos.
class TasksScreen extends StatelessWidget {
  const TasksScreen({super.key});

  Future<void> _add(BuildContext context) async {
    final tasks = context.read<TaskList>();
    final title = await _askTitle(context, 'New task', '');
    if (title != null) await tasks.add(title);
  }

  Future<void> _edit(BuildContext context, Todo todo) async {
    final tasks = context.read<TaskList>();
    final title = await _askTitle(context, 'Edit task', todo.title);
    if (title != null) await tasks.rename(todo.id, title);
  }

  Future<String?> _askTitle(
    BuildContext context,
    String heading,
    String title,
  ) => showDialog<String>(
    context: context,
    builder: (_) => _TitleDialog(heading: heading, title: title),
  );

  Future<void> _delete(BuildContext context, Todo todo) async {
    final tasks = context.read<TaskList>();
    final sure = await confirmDelete(
      context,
      heading: 'Delete task?',
      name: todo.title,
    );
    if (sure) await tasks.delete(todo.id);
  }

  @override
  Widget build(BuildContext context) {
    final tasks = context.watch<TaskList>();
    final todos = tasks.todos;

    Widget row(Todo todo) => ListTile(
      leading: Checkbox(
        value: todo.completed,
        onChanged: (done) => unawaited(tasks.setCompleted(todo.id, done!)),
      ),
      title: Text(
        todo.title,
        style: todo.completed
            ? const TextStyle(decoration: TextDecoration.lineThrough)
            : null,
      ),
      onTap: () => unawaited(_edit(context, todo)),
      trailing: IconButton(
        tooltip: 'Delete ${todo.title}',
        icon: const Icon(Icons.delete_outline),
        onPressed: () => unawaited(_delete(context, todo)),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Tasks')),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add task',
        onPressed: () => unawaited(_add(context)),
        child: const Icon(Icons.add),
      ),
      body: switch (todos) {
        null => const SizedBox.shrink(),
        [] => const Center(child: Text('No tasks yet')),
        _ => ListView(
          // Room for the add button under the last row.
          padding: const EdgeInsets.only(bottom: 88),
          children: [
            for (final todo in todos) row(todo),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Finished tasks are deleted after 3 days.'),
            ),
          ],
        ),
      },
    );
  }
}

/// Returns the typed title, or nothing when cancelled.
class _TitleDialog extends StatefulWidget {
  const _TitleDialog({required this.heading, required this.title});

  final String heading;
  final String title;

  @override
  State<_TitleDialog> createState() => _TitleDialogState();
}

class _TitleDialogState extends State<_TitleDialog> {
  late final _title = TextEditingController(text: widget.title);

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _save() => Navigator.pop(context, _title.text);

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.heading),
    content: TextField(
      controller: _title,
      autofocus: true,
      textCapitalization: TextCapitalization.sentences,
      onSubmitted: (_) => _save(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}
