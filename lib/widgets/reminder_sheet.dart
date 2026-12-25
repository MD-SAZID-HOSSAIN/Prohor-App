import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/dates.dart';
import '../data/models.dart';
import '../data/settings.dart';
import '../reminder_list.dart';
import '../services/overview.dart';
import 'weekdays.dart';

/// What the form was closed with. With [delete], only that matters.
typedef ReminderDetails = ({
  String title,
  DateTime remindAt,
  ReminderRepeat repeat,
  bool delete,
});

/// The panel for a new or existing reminder. Returns nothing when swiped away.
class ReminderSheet extends StatefulWidget {
  const ReminderSheet({
    super.key,
    required this.clock,
    required this.settings,
    this.existing,
  });

  final Clock clock;
  final AppSettings settings;
  final Reminder? existing;

  @override
  State<ReminderSheet> createState() => _ReminderSheetState();
}

class _ReminderSheetState extends State<ReminderSheet> {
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

  /// When it would ring first, with what is chosen now.
  DateTime _first(DateTime now) => remindAtFor(
    repeat: _repeat,
    date: _date,
    hour: _time.hour,
    minute: _time.minute,
    weekday: _weekday,
    now: now,
  );

  void _use(DateTime at) => setState(() {
    _date = at;
    _time = TimeOfDay.fromDateTime(at);
    // A weekly one moves to that day too.
    _weekday = at.weekday;
    _timeError = null;
  });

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
    final remindAt = _first(now);
    final blank = _title.text.trim().isEmpty;
    final past = _repeat == ReminderRepeat.none && !remindAt.isAfter(now);
    setState(() {
      _titleError = blank ? 'Enter a title' : null;
      _timeError = past ? 'Pick a time in the future' : null;
    });
    if (blank || past) return;
    Navigator.pop<ReminderDetails>(context, (
      title: _title.text,
      remindAt: remindAt,
      repeat: _repeat,
      delete: false,
    ));
  }

  void _delete() => Navigator.pop<ReminderDetails>(context, (
    title: _title.text,
    remindAt: _date,
    repeat: _repeat,
    delete: true,
  ));

  String _dayName(DateTime date, DateTime now) {
    if (dateKey(date) == dateKey(now)) return 'Today';
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    return dateKey(date) == dateKey(tomorrow) ? 'Tomorrow' : '';
  }

  Widget _dateLine(DateTime now) {
    final first = _first(now);
    switch (_repeat) {
      case ReminderRepeat.none:
        final name = _dayName(_date, now);
        final full = DateFormat(name.isEmpty ? 'EEEE d MMMM y' : 'EEEE d MMMM')
            .format(_date);
        return TextButton.icon(
          key: const Key('date'),
          icon: const Icon(Icons.calendar_today, size: 16),
          label: Text(name.isEmpty ? full : '$name, $full'),
          onPressed: () => unawaited(_pickDate()),
        );
      case ReminderRepeat.daily:
        return Text('Every day, first ${_dayName(first, now).toLowerCase()}');
      case ReminderRepeat.weekly:
        return Text(
          'Every ${DateFormat('EEEE').format(first)}, '
          'first on ${DateFormat('d MMMM').format(first)}',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = _now;
    final colors = Theme.of(context).colorScheme;
    final heading = Theme.of(context).textTheme.titleSmall
        ?.copyWith(fontWeight: FontWeight.w700);
    final clockTime = DateTime(2000, 1, 1, _time.hour, _time.minute);

    Widget quick(String label, DateTime at) {
      final sameTime = at.hour == _time.hour && at.minute == _time.minute;
      final selected =
          sameTime &&
          switch (_repeat) {
            ReminderRepeat.none => dateKey(at) == dateKey(_date),
            ReminderRepeat.daily => true,
            ReminderRepeat.weekly => at.weekday == _weekday,
          };
      final color = selected ? colors.onPrimary : colors.onSurface;
      final later = label != 'Tomorrow' && _dayName(at, now) == 'Tomorrow';
      return ChoiceChip(
        label: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(fontWeight: FontWeight.w700, color: color),
            ),
            Text(
              '${later ? 'Tomorrow ' : ''}${DateFormat('h:mm a').format(at)}',
              style: TextStyle(fontSize: 12, color: color),
            ),
          ],
        ),
        selectedColor: colors.primary,
        side: BorderSide(
          color: selected ? colors.primary : colors.outlineVariant,
        ),
        showCheckmark: false,
        selected: selected,
        onSelected: (_) => _use(at),
      );
    }

    return Padding(
      // Stays above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existing == null ? 'New reminder' : 'Edit reminder',
              style: heading?.copyWith(color: colors.primary),
            ),
            TextField(
              key: const Key('reminder-title'),
              controller: _title,
              autofocus: widget.existing == null,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              decoration: InputDecoration(
                hintText: 'Remind me to…',
                errorText: _titleError,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
              ),
            ),
            const Divider(height: 1),
            InkWell(
              key: const Key('time'),
              borderRadius: BorderRadius.circular(16),
              onTap: () => unawaited(_pickTime()),
              child: Text(
                DateFormat('h:mm a').format(clockTime),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 52,
                  fontWeight: FontWeight.w300,
                  color: colors.primary,
                ),
              ),
            ),
            Center(child: _dateLine(now)),
            if (_timeError != null)
              Text(
                _timeError!,
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.error),
              ),
            const SizedBox(height: 14),
            Text('Quick times', style: heading),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final (:label, :at) in quickTimes(now, widget.settings))
                  quick(label, at),
              ],
            ),
            const SizedBox(height: 14),
            Text('Repeat', style: heading),
            const SizedBox(height: 8),
            SegmentedButton<ReminderRepeat>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: ReminderRepeat.none, label: Text('Once')),
                ButtonSegment(
                  value: ReminderRepeat.daily,
                  label: Text('Every day'),
                ),
                ButtonSegment(
                  value: ReminderRepeat.weekly,
                  label: Text('Weekly'),
                ),
              ],
              selected: {_repeat},
              onSelectionChanged: (choice) => setState(() {
                final now = _now;
                final at = DateTime(
                  _date.year,
                  _date.month,
                  _date.day,
                  _time.hour,
                  _time.minute,
                );
                // A repeating one may have started long ago; once means its
                // next time.
                if (choice.single == ReminderRepeat.none && !at.isAfter(now)) {
                  _date = _first(now);
                }
                _repeat = choice.single;
                _timeError = null;
              }),
            ),
            if (_repeat == ReminderRepeat.weekly) ...[
              const SizedBox(height: 10),
              Weekdays(
                day: _weekday,
                onSelect: (day) => setState(() => _weekday = day),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(onPressed: _save, child: const Text('Save reminder')),
            if (widget.existing != null)
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: colors.error),
                onPressed: _delete,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete reminder'),
              ),
          ],
        ),
      ),
    );
  }
}
