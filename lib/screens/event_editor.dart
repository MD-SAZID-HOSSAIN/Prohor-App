import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../data/dates.dart';
import '../data/expense_summary.dart';
import '../data/models.dart';
import '../data/money.dart';
import '../expense_list.dart';
import '../widgets/confirm_delete.dart';

/// What to do with its expenses when an event is deleted.
enum EventRemoval { keepExpenses, deleteExpenses }

/// Opens the form for a new event, or for [existing]. A result means that the
/// user wants [existing] deleted.
Future<EventRemoval?> openEventEditor(
  BuildContext context, [
  ExpenseEvent? existing,
]) => Navigator.of(context).push(
  MaterialPageRoute<EventRemoval>(
    fullscreenDialog: true,
    builder: (_) => EventEditor(existing: existing),
  ),
);

class EventEditor extends StatefulWidget {
  const EventEditor({super.key, this.existing});

  final ExpenseEvent? existing;

  @override
  State<EventEditor> createState() => _EventEditorState();
}

class _EventEditorState extends State<EventEditor> {
  final _name = TextEditingController();
  final _budget = TextEditingController();

  late final DateTime _today = DateTime.parse(dateKey(context.read<Clock>()()));
  late bool _severalDays;
  late DateTime _start;
  late DateTime _end;
  late bool _counts;
  String? _nameError;
  String? _budgetError;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _name.text = existing?.name ?? '';
    final budget = existing?.budgetPaisa;
    _budget.text = budget == null ? '' : formatQuantity(budget);
    _start = existing?.start ?? _today;
    _end = existing?.end ?? _today;
    _severalDays = _start != _end;
    // Out of the month unless the user turns it on.
    _counts = existing?.countsInMonth ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _budget.dispose();
    super.dispose();
  }

  Future<void> _pick({required bool from}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: from ? _start : _end,
      firstDate: from ? DateTime(_today.year - 10) : _start,
      lastDate: DateTime(_today.year + 10),
    );
    if (picked == null) return;
    setState(() {
      if (from) {
        _start = picked;
        if (_end.isBefore(_start)) _end = _start;
      } else {
        _end = picked;
      }
    });
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final typed = _budget.text.trim();
    final budget = typed.isEmpty ? null : parseHundredths(typed);
    setState(() {
      _nameError = name.isEmpty ? 'Enter a name' : null;
      _budgetError = typed.isNotEmpty && budget == null
          ? 'Enter an amount above 0, or leave empty'
          : null;
    });
    if (_nameError != null || _budgetError != null || _saving) return;
    _saving = true;

    final list = context.read<ExpenseList>();
    final navigator = Navigator.of(context);
    final EventDetails details = (
      name: name,
      start: _start,
      end: _severalDays ? _end : _start,
      budgetPaisa: budget,
      countsInMonth: _counts,
    );
    final existing = widget.existing;
    if (existing != null) {
      await list.updateEvent(existing.id, details);
    } else {
      final id = await list.addEvent(details);
      await _offerEarlierExpenses(list, id, details);
    }
    if (mounted) navigator.pop();
  }

  /// Asks once whether what was already spent on those dates belongs to it.
  Future<void> _offerEarlierExpenses(
    ExpenseList list,
    int eventId,
    EventDetails details,
  ) async {
    final found = await list.looseExpenses(details.start, details.end);
    if (found.isEmpty || !mounted) return;
    final what = found.length == 1 ? '1 expense' : '${found.length} expenses';
    final when = details.start == details.end ? 'this date' : 'these dates';
    final add = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Already spent'),
        content: Text(
          details.countsInMonth
              ? 'Add $what from $when to ${details.name}?'
              : 'Add $what from $when to ${details.name}?\n\n'
                    'That also takes them out of the month.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Yes, add them'),
          ),
        ],
      ),
    );
    if (add ?? false) await list.addToEvent(found, eventId);
  }

  Future<void> _delete() async {
    final navigator = Navigator.of(context);
    final event = widget.existing!;
    // What deleting it would newly count in the month.
    final outside = event.countsInMonth
        ? 0
        : sumOf(
            (context.read<ExpenseList>().expenses ?? const <Expense>[]).where(
              (e) => e.eventId == event.id,
            ),
          );
    if (outside == 0) {
      final sure = await confirmDelete(
        context,
        heading: 'Delete event?',
        name: '${event.name}\nIts expenses are kept.',
      );
      if (sure) navigator.pop(EventRemoval.keepExpenses);
      return;
    }
    final removal = await showDialog<EventRemoval>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete event?'),
        content: Text(
          '${event.name} has ${formatTaka(outside)} of expenses that are not '
          'in the month.\n\nAdd to month keeps them and counts them there.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () =>
                Navigator.pop(context, EventRemoval.deleteExpenses),
            child: const Text('Delete expenses too'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, EventRemoval.keepExpenses),
            child: const Text('Add to month'),
          ),
        ],
      ),
    );
    if (removal != null) navigator.pop(removal);
  }

  Widget _date(String key, String label, DateTime value, VoidCallback onTap) =>
      OutlinedButton.icon(
        key: Key(key),
        icon: const Icon(Icons.calendar_today),
        label: Text('$label ${DateFormat('EEE d MMM y').format(value)}'),
        onPressed: onTap,
      );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.existing == null ? 'New event' : 'Edit event'),
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          key: const Key('name'),
          controller: _name,
          autofocus: widget.existing == null,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Name',
            hintText: 'Eid shopping, a trip, a wedding',
            errorText: _nameError,
          ),
        ),
        const SizedBox(height: 16),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('One day')),
            ButtonSegment(value: true, label: Text('Several days')),
          ],
          selected: {_severalDays},
          onSelectionChanged: (choice) =>
              setState(() => _severalDays = choice.single),
        ),
        const SizedBox(height: 8),
        _date(
          'from',
          _severalDays ? 'From' : 'On',
          _start,
          () => unawaited(_pick(from: true)),
        ),
        if (_severalDays)
          _date('to', 'To', _end, () => unawaited(_pick(from: false))),
        const SizedBox(height: 16),
        TextField(
          key: const Key('event-budget'),
          controller: _budget,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Budget (optional)',
            prefixText: '৳ ',
            errorText: _budgetError,
          ),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Add to the month'),
          subtitle: const Text('Off: these costs stay only in the event'),
          value: _counts,
          onChanged: (on) => setState(() => _counts = on),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => unawaited(_save()),
          child: const Text('Save'),
        ),
        if (widget.existing != null)
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => unawaited(_delete()),
            child: const Text('Delete event'),
          ),
      ],
    ),
  );
}
