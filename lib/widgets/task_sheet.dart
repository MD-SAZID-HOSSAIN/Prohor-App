import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/due.dart';

/// What the form was closed with. With [delete], only that matters.
typedef TaskDetails = ({String title, Due? due, String note, bool delete});

/// The panel for a new or existing task. Returns nothing when swiped away.
class TaskSheet extends StatefulWidget {
  const TaskSheet({
    super.key,
    required this.today,
    required this.due,
    this.title = '',
    this.note = '',
    this.existing = false,
  });

  final DateTime today;
  final Due? due;
  final String title;
  final String note;
  final bool existing;

  @override
  State<TaskSheet> createState() => _TaskSheetState();
}

class _TaskSheetState extends State<TaskSheet> {
  static const _monthsAhead = 24;

  /// Fields that look like the text they will become.
  static const _bare = InputDecoration(
    filled: false,
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    focusedBorder: InputBorder.none,
    errorBorder: InputBorder.none,
    focusedErrorBorder: InputBorder.none,
  );

  late final _title = TextEditingController(text: widget.title);
  late final _note = TextEditingController(text: widget.note);

  /// Stays as it was unless another choice is made.
  late Due? _due = widget.due;
  String? _titleError;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  void _close({bool delete = false}) {
    if (!delete && _title.text.trim().isEmpty) {
      setState(() => _titleError = 'Enter a title');
      return;
    }
    Navigator.pop<TaskDetails>(context, (
      title: _title.text,
      due: _due,
      note: _note.text,
      delete: delete,
    ));
  }

  Future<void> _chooseMonth() async {
    final today = widget.today;
    final month = await showDialog<DateTime>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Choose month'),
        children: [
          for (var i = 1; i <= _monthsAhead; i++)
            SimpleDialogOption(
              onPressed: () =>
                  Navigator.pop(context, DateTime(today.year, today.month + i)),
              child: Text(
                DateFormat('MMMM y')
                    .format(DateTime(today.year, today.month + i)),
              ),
            ),
        ],
      ),
    );
    if (month != null) setState(() => _due = Due.month(month));
  }

  Future<void> _pickDate() async {
    final today = widget.today;
    final current = _due?.date;
    final picked = await showDatePicker(
      context: context,
      initialDate: current == null || current.isBefore(today) ? today : current,
      firstDate: today,
      lastDate: DateTime(today.year + 5, today.month, today.day),
    );
    if (picked != null) setState(() => _due = Due(DuePeriod.day, picked));
  }

  String get _dueLine {
    final due = _due;
    if (due == null) return 'No date: do it whenever';
    final today = widget.today;
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    if (due.period != DuePeriod.month) {
      final full = DateFormat('EEEE d MMMM').format(due.date);
      if (due.date == today) return 'Due today, $full';
      if (due.date == tomorrow) return 'Due tomorrow, $full';
    }
    return due.describe(today);
  }

  @override
  Widget build(BuildContext context) {
    final today = widget.today;
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final now = Due.today(today);
    final tomorrow = Due.tomorrow(today);
    final thisMonth = Due.month(today);
    final due = _due;
    final heading = text.titleSmall?.copyWith(fontWeight: FontWeight.w700);

    Widget choice(
      String label,
      IconData icon,
      bool selected,
      VoidCallback choose,
    ) => ChoiceChip(
      avatar: Icon(
        icon,
        size: 18,
        color: selected ? colors.onPrimary : colors.primary,
      ),
      label: Text(label),
      labelStyle: TextStyle(
        fontWeight: FontWeight.w600,
        color: selected ? colors.onPrimary : colors.onSurface,
      ),
      selectedColor: colors.primary,
      side: BorderSide(
        color: selected ? colors.primary : colors.outlineVariant,
      ),
      showCheckmark: false,
      selected: selected,
      onSelected: (_) => choose(),
    );
    Widget fixed(String label, IconData icon, Due? value) =>
        choice(label, icon, due == value, () => setState(() => _due = value));

    return Padding(
      // Stays above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existing ? 'Edit task' : 'New task',
              style: heading?.copyWith(color: colors.primary),
            ),
            TextField(
              key: const Key('task-title'),
              controller: _title,
              autofocus: widget.title.isEmpty,
              textCapitalization: TextCapitalization.sentences,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              decoration: _bare.copyWith(
                hintText: 'What needs doing?',
                errorText: _titleError,
              ),
              onSubmitted: (_) => _close(),
            ),
            const Divider(height: 1),
            TextField(
              key: const Key('task-note'),
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
              minLines: 1,
              maxLines: 4,
              decoration: _bare.copyWith(
                hintText: 'Description (optional)',
                prefixIcon: const Icon(Icons.notes),
              ),
            ),
            const Divider(height: 1),
            const SizedBox(height: 14),
            Text('When', style: heading),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                fixed('Today', Icons.today, now),
                fixed('Tomorrow', Icons.wb_sunny_outlined, tomorrow),
                fixed('This week', Icons.date_range, Due.thisWeek(today)),
                fixed('This month', Icons.calendar_month, thisMonth),
                choice(
                  'Choose month',
                  Icons.event_note,
                  due?.period == DuePeriod.month && due != thisMonth,
                  () => unawaited(_chooseMonth()),
                ),
                choice(
                  'Pick a date',
                  Icons.edit_calendar,
                  due?.period == DuePeriod.day && due != now && due != tomorrow,
                  () => unawaited(_pickDate()),
                ),
                fixed('No date', Icons.all_inclusive, null),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.event_available, size: 18, color: colors.primary),
                const SizedBox(width: 6),
                Expanded(child: Text(_dueLine)),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _close,
              child: Text(widget.existing ? 'Save' : 'Add task'),
            ),
            if (widget.existing)
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: colors.error),
                onPressed: () => _close(delete: true),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete task'),
              ),
          ],
        ),
      ),
    );
  }
}
