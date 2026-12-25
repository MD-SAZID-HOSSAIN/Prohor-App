import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../data/dates.dart';
import '../data/due.dart';
import '../data/models.dart';
import '../services/overview.dart';
import '../task_list.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/confirm_delete.dart';
import '../widgets/every_second.dart';
import '../widgets/task_card.dart';
import '../widgets/task_sheet.dart';

/// Which tasks are listed, and the sections each choice covers.
enum _Filter {
  all(TaskSection.values),
  today([TaskSection.overdue, TaskSection.today]),
  upcoming([
    TaskSection.tomorrow,
    TaskSection.thisWeek,
    TaskSection.thisMonth,
    TaskSection.later,
  ]),
  done([]);

  const _Filter(this.sections);

  final List<TaskSection> sections;
}

const _headings = {
  TaskSection.overdue: 'Overdue',
  TaskSection.today: 'Today',
  TaskSection.tomorrow: 'Tomorrow',
  TaskSection.thisWeek: 'This week',
  TaskSection.thisMonth: 'This month',
  TaskSection.later: 'Later',
  TaskSection.noDate: 'No date',
};

/// How today is going, then the to-dos by when they are due, and a bar to add
/// one quickly.
class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  var _filter = _Filter.all;

  DateTime get _today => DateTime.parse(dateKey(context.read<Clock>()()));

  Future<TaskDetails?> _openSheet(TaskSheet sheet) =>
      showModalBottomSheet<TaskDetails>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => sheet,
      );

  /// The full form, starting with [typed]. True if a task was added.
  Future<bool> _add(String typed) async {
    final tasks = context.read<TaskList>();
    final today = _today;
    final details = await _openSheet(
      TaskSheet(today: today, due: Due.today(today), title: typed),
    );
    if (details == null || details.title.trim().isEmpty) return false;
    await tasks.add(details.title, due: details.due, note: details.note);
    _reveal(sectionFor(details.due?.date, today));
    return true;
  }

  /// A task just added must not be hidden by the filter that is on.
  void _reveal(TaskSection section) {
    if (mounted && !_filter.sections.contains(section)) {
      setState(() => _filter = _Filter.all);
    }
  }

  Future<void> _quickAdd(String title) async {
    await context.read<TaskList>().add(title, due: Due.today(_today));
    _reveal(TaskSection.today);
  }

  Future<void> _edit(Todo todo) async {
    final tasks = context.read<TaskList>();
    final details = await _openSheet(
      TaskSheet(
        today: _today,
        due: todo.due,
        title: todo.title,
        note: todo.note ?? '',
        existing: true,
      ),
    );
    if (details == null) return;
    if (details.delete) {
      if (!mounted) return;
      final sure = await confirmDelete(
        context,
        heading: 'Delete task?',
        name: todo.title,
      );
      if (sure) await tasks.delete(todo.id);
      return;
    }
    await tasks.setNote(todo.id, details.note);
    await tasks.rename(todo.id, details.title);
    if (details.due != todo.due) await tasks.setDue(todo.id, details.due);
  }

  @override
  // The date, and with it the sections, can change while the screen is open.
  Widget build(BuildContext context) => EverySecond(
    builder: (context) {
      final today = _today;
      return Scaffold(
        appBar: datedAppBar(context, 'Tasks', today),
        body: Column(
          children: [
            Expanded(child: _list(context, today)),
            _QuickAdd(onAdd: _quickAdd, onMore: _add),
          ],
        ),
      );
    },
  );

  Widget _list(BuildContext context, DateTime today) {
    final tasks = context.watch<TaskList>();
    final todos = tasks.todos;
    if (todos == null) return const SizedBox.shrink();
    if (todos.isEmpty) {
      return const EmptyState(
        icon: Icons.checklist,
        title: 'No tasks yet',
        hint: 'Type one below, or tap the sliders for more choices.',
      );
    }

    // Earliest due first; tasks without a date keep the order they were added.
    final open = todos.where((t) => !t.completed).toList()
      ..sort((a, b) {
        final (x, y) = (a.due?.date, b.due?.date);
        final byDate = x == null || y == null ? 0 : x.compareTo(y);
        return byDate != 0 ? byDate : a.id.compareTo(b.id);
      });
    final done = todos.where((t) => t.completed).toList();
    final progress = taskProgress(todos, today);
    TaskSection section(Todo todo) => sectionFor(todo.due?.date, today);
    int count(_Filter filter) =>
        open.where((t) => filter.sections.contains(section(t))).length;

    final colors = Theme.of(context).colorScheme;
    final amber = Theme.of(context).brightness == Brightness.dark
        ? AppColors.marigold
        : const Color(0xFFB9770A);
    Color ring(TaskSection where) => switch (where) {
      TaskSection.overdue => colors.error,
      TaskSection.today => amber,
      TaskSection.noDate => colors.outline,
      _ => colors.primary,
    };

    Widget heading(String label, {Color? color}) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 4),
      child: Text(
        label,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(fontWeight: FontWeight.w700, color: color),
      ),
    );

    Widget card(Todo todo, TaskSection where) => TaskCard(
      key: ValueKey(todo.id),
      todo: todo,
      ring: todo.completed ? colors.primary : ring(where),
      // Under "Today" the date would only repeat the heading.
      dueLabel: todo.completed || where == TaskSection.today
          ? null
          : todo.due?.label(today),
      onMoveToToday: !todo.completed && where == TaskSection.overdue
          ? () => unawaited(tasks.setDue(todo.id, Due.today(today)))
          : null,
      onDone: (value) => unawaited(tasks.setCompleted(todo.id, value)),
      onTap: () => unawaited(_edit(todo)),
    );

    final listed = <Widget>[];
    for (final where in _filter.sections) {
      final inSection = open.where((t) => section(t) == where).toList();
      if (inSection.isEmpty) continue;
      listed
        ..add(
          heading(
            _headings[where]!,
            color: where == TaskSection.overdue ? colors.error : null,
          ),
        )
        ..addAll([for (final todo in inSection) card(todo, where)]);
    }
    final showDone = _filter == _Filter.all || _filter == _Filter.done;
    if (showDone && done.isNotEmpty) {
      listed
        ..add(heading('Done'))
        ..addAll([for (final todo in done) card(todo, section(todo))])
        ..add(
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'Finished tasks are deleted after 3 days.',
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          ),
        );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      children: [
        _ProgressCard(progress: progress),
        const SizedBox(height: 4),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (filter, label) in [
                (_Filter.all, 'All'),
                (_Filter.today, 'Today ${count(_Filter.today)}'),
                (_Filter.upcoming, 'Upcoming ${count(_Filter.upcoming)}'),
                (_Filter.done, 'Done ${done.length}'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(label),
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: _filter == filter
                          ? colors.onPrimary
                          : colors.onSurfaceVariant,
                    ),
                    selectedColor: colors.primary,
                    shape: const StadiumBorder(),
                    side: BorderSide(
                      color: _filter == filter
                          ? colors.primary
                          : colors.outlineVariant,
                    ),
                    showCheckmark: false,
                    selected: _filter == filter,
                    onSelected: (_) => setState(() => _filter = filter),
                  ),
                ),
            ],
          ),
        ),
        if (listed.isEmpty)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Text('Nothing here.', textAlign: TextAlign.center),
          ),
        ...listed,
      ],
    );
  }
}

/// A ring of today's finished tasks, and what is left.
class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.progress});

  final ({int left, int done, int overdue}) progress;

  @override
  Widget build(BuildContext context) {
    final (:left, :done, :overdue) = progress;
    final total = left + done;
    final soft = Colors.white.withValues(alpha: 0.85);
    return GradientCard(
      colors: const [Color(0xFF0E5C4A), Color(0xFF17667A)],
      child: Row(
        children: [
          SizedBox(
            width: 72,
            height: 72,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: total == 0 ? 0 : done / total,
                  strokeWidth: 8,
                  strokeCap: StrokeCap.round,
                  color: AppColors.marigold,
                  backgroundColor: Colors.white24,
                ),
                Center(
                  child: Text(
                    total == 0 ? '0' : '$done/$total',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  left > 0
                      ? '$left left for today'
                      : done > 0
                      ? 'All done for today'
                      : 'Nothing due today',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '$done done${overdue > 0 ? '  ·  $overdue overdue' : ''}',
                  style: TextStyle(color: soft),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Type a title and it is a task for today. The sliders open the full form.
class _QuickAdd extends StatefulWidget {
  const _QuickAdd({required this.onAdd, required this.onMore});

  final Future<void> Function(String title) onAdd;

  /// True if the form added a task, so what was typed can go.
  final Future<bool> Function(String typed) onMore;

  @override
  State<_QuickAdd> createState() => _QuickAddState();
}

class _QuickAddState extends State<_QuickAdd> {
  final _title = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _title.text;
    if (title.trim().isEmpty) return;
    _title.clear();
    await widget.onAdd(title);
  }

  Future<void> _more() async {
    if (await widget.onMore(_title.text) && mounted) _title.clear();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    OutlineInputBorder outline(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide(color: color, width: width),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: const Key('quick-add'),
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              // The keyboard stays for the next one; on an empty field, "done"
              // closes it.
              onEditingComplete: () => _title.text.trim().isEmpty
                  ? FocusScope.of(context).unfocus()
                  : unawaited(_submit()),
              decoration: InputDecoration(
                hintText: 'Add a task for today',
                fillColor: colors.surfaceContainerLow,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                border: outline(colors.outlineVariant),
                enabledBorder: outline(colors.outlineVariant),
                focusedBorder: outline(colors.primary, 2),
                suffixIcon: IconButton(
                  tooltip: 'More options',
                  icon: const Icon(Icons.tune),
                  onPressed: () => unawaited(_more()),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          IconButton.filled(
            tooltip: 'Add',
            style: IconButton.styleFrom(minimumSize: const Size(52, 52)),
            icon: const Icon(Icons.arrow_upward),
            onPressed: () => unawaited(_submit()),
          ),
        ],
      ),
    );
  }
}
