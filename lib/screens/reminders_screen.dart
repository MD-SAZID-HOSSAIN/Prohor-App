import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../data/models.dart';
import '../reminder_list.dart';
import '../services/notification_plan.dart';
import '../widgets/confirm_delete.dart';
import '../widgets/every_second.dart';

/// Add, edit and delete one-time and repeating reminders.
class RemindersScreen extends StatelessWidget {
  const RemindersScreen({super.key});

  Future<void> _edit(BuildContext context, [Reminder? existing]) async {
    final reminders = context.read<ReminderList>();
    final clock = context.read<Clock>();
    final result = await showDialog<_Edited>(
      context: context,
      builder: (_) => _ReminderDialog(existing: existing, clock: clock),
    );
    if (result == null) return;
    final (:title, :remindAt, :repeat) = result;
    if (existing == null) {
      await reminders.add(title: title, remindAt: remindAt, repeat: repeat);
    } else {
      await reminders.update(
        existing.id,
        title: title,
        remindAt: remindAt,
        repeat: repeat,
      );
    }
  }

  Future<void> _delete(BuildContext context, Reminder reminder) async {
    final reminders = context.read<ReminderList>();
    final sure = await confirmDelete(
      context,
      heading: 'Delete reminder?',
      name: reminder.title,
    );
    if (sure) await reminders.delete(reminder.id);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Reminders')),
    floatingActionButton: FloatingActionButton(
      tooltip: 'Add reminder',
      onPressed: () => unawaited(_edit(context)),
      child: const Icon(Icons.add),
    ),
    // A reminder can pass while the screen is open.
    body: EverySecond(builder: _list),
  );

  Widget _list(BuildContext context) {
    final reminders = context.watch<ReminderList>().reminders;
    if (reminders == null) return const SizedBox.shrink();
    if (reminders.isEmpty) {
      return const Center(child: Text('No reminders yet'));
    }

    final now = context.read<Clock>()();
    // Upcoming ones first, soonest at the top; then the passed ones.
    final rows = [for (final r in reminders) (r, nextOccurrence(r, now))]
      ..sort((a, b) {
        final (x, y) = (a.$2, b.$2);
        if (x == null) return y == null ? 0 : 1;
        return y == null ? -1 : x.compareTo(y);
      });

    return ListView(
      // Room for the add button under the last row.
      padding: const EdgeInsets.only(bottom: 88),
      children: [
        for (final (reminder, next) in rows)
          ListTile(
            title: Text(reminder.title),
            subtitle: Text(_describe(reminder, next)),
            onTap: () => unawaited(_edit(context, reminder)),
            trailing: IconButton(
              tooltip: 'Delete ${reminder.title}',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => unawaited(_delete(context, reminder)),
            ),
          ),
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('Passed one-time reminders are deleted after 3 days.'),
        ),
      ],
    );
  }

  String _describe(Reminder reminder, DateTime? next) {
    final at = next ?? reminder.remindAt;
    final time = DateFormat('h:mm a').format(at);
    final date = DateFormat('EEE d MMM').format(at);
    if (next == null) return 'Passed, $date at $time';
    return switch (reminder.repeat) {
      ReminderRepeat.none => 'Once, $date at $time',
      ReminderRepeat.daily => 'Every day at $time',
      ReminderRepeat.weekly =>
        'Every ${DateFormat('EEEE').format(at)} at $time',
    };
  }
}

typedef _Edited = ({String title, DateTime remindAt, ReminderRepeat repeat});

/// The form for a new or existing reminder. Returns nothing when cancelled.
class _ReminderDialog extends StatefulWidget {
  const _ReminderDialog({required this.existing, required this.clock});

  final Reminder? existing;
  final Clock clock;

  @override
  State<_ReminderDialog> createState() => _ReminderDialogState();
}

class _ReminderDialogState extends State<_ReminderDialog> {
  /// The week as it runs in Bangladesh.
  static const _weekdays = [
    (DateTime.saturday, 'Sat'),
    (DateTime.sunday, 'Sun'),
    (DateTime.monday, 'Mon'),
    (DateTime.tuesday, 'Tue'),
    (DateTime.wednesday, 'Wed'),
    (DateTime.thursday, 'Thu'),
    (DateTime.friday, 'Fri'),
  ];

  late final _title = TextEditingController(text: widget.existing?.title);
  late ReminderRepeat _repeat = widget.existing?.repeat ?? ReminderRepeat.none;
  late DateTime _date;
  late TimeOfDay _time;
  late int _weekday;
  String? _titleError;
  String? _timeError;

  DateTime get _now => widget.clock().toLocal();

  @override
  void initState() {
    super.initState();
    final now = _now;
    // A new reminder is offered for the next full hour.
    final start =
        widget.existing?.remindAt ??
        DateTime(now.year, now.month, now.day, now.hour + 1);
    _date = start;
    _time = TimeOfDay.fromDateTime(start);
    _weekday = start.weekday;
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = _now;
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(today) ? today : _date,
      firstDate: today,
      lastDate: DateTime(today.year + 5, today.month, today.day),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null) setState(() => _time = picked);
  }

  void _save() {
    final now = _now;
    final remindAt = remindAtFor(
      repeat: _repeat,
      date: _date,
      hour: _time.hour,
      minute: _time.minute,
      weekday: _weekday,
      now: now,
    );
    final blank = _title.text.trim().isEmpty;
    final past = _repeat == ReminderRepeat.none && !remindAt.isAfter(now);
    setState(() {
      _titleError = blank ? 'Enter a title' : null;
      _timeError = past ? 'Pick a time in the future' : null;
    });
    if (blank || past) return;
    Navigator.pop<_Edited>(context, (
      title: _title.text,
      remindAt: remindAt,
      repeat: _repeat,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final clockTime = DateTime(2000, 1, 1, _time.hour, _time.minute);
    return AlertDialog(
      scrollable: true,
      title: Text(widget.existing == null ? 'New reminder' : 'Edit reminder'),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _title,
            autofocus: widget.existing == null,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Title',
              errorText: _titleError,
            ),
          ),
          const SizedBox(height: 16),
          SegmentedButton<ReminderRepeat>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: ReminderRepeat.none, label: Text('Once')),
              ButtonSegment(value: ReminderRepeat.daily, label: Text('Daily')),
              ButtonSegment(
                value: ReminderRepeat.weekly,
                label: Text('Weekly'),
              ),
            ],
            selected: {_repeat},
            onSelectionChanged: (choice) =>
                setState(() => _repeat = choice.single),
          ),
          const SizedBox(height: 8),
          if (_repeat == ReminderRepeat.weekly)
            Wrap(
              spacing: 4,
              children: [
                for (final (day, name) in _weekdays)
                  ChoiceChip(
                    label: Text(name),
                    showCheckmark: false,
                    selected: _weekday == day,
                    onSelected: (_) => setState(() => _weekday = day),
                  ),
              ],
            ),
          if (_repeat == ReminderRepeat.none)
            OutlinedButton.icon(
              key: const Key('date'),
              icon: const Icon(Icons.calendar_today),
              label: Text(DateFormat('EEE d MMM').format(_date)),
              onPressed: () => unawaited(_pickDate()),
            ),
          OutlinedButton.icon(
            key: const Key('time'),
            icon: const Icon(Icons.access_time),
            label: Text(DateFormat('h:mm a').format(clockTime)),
            onPressed: () => unawaited(_pickTime()),
          ),
          if (_timeError != null)
            Text(
              _timeError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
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
}
