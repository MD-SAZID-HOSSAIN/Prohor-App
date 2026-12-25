import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../data/dates.dart';
import '../data/event_rules.dart';
import '../data/expense_summary.dart';
import '../data/models.dart';
import '../data/money.dart';
import '../expense_list.dart';
import '../widgets/amount_keypad.dart';
import '../widgets/category_style.dart';
import '../widgets/confirm_delete.dart';
import '../widgets/expense_sheets.dart';

/// Opens the form for a new expense, or for [existing]. A new one can start on
/// a [date], and in the event [eventId].
Future<void> openExpenseEditor(
  BuildContext context, {
  Expense? existing,
  DateTime? date,
  int? eventId,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) =>
        ExpenseEditor(existing: existing, date: date, eventId: eventId),
  ),
);

class ExpenseEditor extends StatefulWidget {
  const ExpenseEditor({super.key, this.existing, this.date, this.eventId});

  final Expense? existing;
  final DateTime? date;
  final int? eventId;

  @override
  State<ExpenseEditor> createState() => _ExpenseEditorState();
}

class _ExpenseEditorState extends State<ExpenseEditor> {
  /// As typed on the keypad.
  var _amount = '';

  /// The amount was filled in, so the next digit starts a new one.
  var _replace = false;
  var _quantity = 100;
  var _note = '';

  late final DateTime _today = DateTime.parse(dateKey(context.read<Clock>()()));
  late ExpenseCategory _category;
  late DateTime _date;
  String? _priceError;
  var _saving = false;

  /// Until an event is chosen, it follows the date.
  var _eventChosen = false;
  int? _eventId;

  /// What "Save and add next" has added since the screen opened.
  var _added = 0;
  var _addedPaisa = 0;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _amount = formatQuantity(existing.pricePaisa);
      _replace = true;
      _quantity = existing.quantityHundredths;
      _note = existing.item;
      _category = existing.category;
      _date = existing.spentOn;
    } else {
      // Start on the category used last.
      final before = context.read<ExpenseList>().expenses ?? const [];
      final latest = recentExpenses(before, limit: 1);
      _category = latest.isEmpty
          ? ExpenseCategory.food
          : latest.single.category;
      _date = widget.date ?? _today;
    }
    if (existing != null || widget.eventId != null) {
      _eventChosen = true;
      _eventId = existing?.eventId ?? widget.eventId;
    }
  }

  /// The event this expense will go into.
  int? _event(List<ExpenseEvent> events) =>
      _eventChosen ? _eventId : defaultEvent(events, _date)?.id;

  void _type(String key) => setState(() {
    if (_replace && key != '<') _amount = '';
    _replace = false;
    _amount = typeAmount(_amount, key);
    _priceError = null;
  });

  Future<void> _chooseQuantity() async {
    final quantity = await showSheet<int>(
      context,
      QuantitySheet(current: _quantity),
    );
    if (quantity != null) setState(() => _quantity = quantity);
  }

  Future<void> _chooseNote() async {
    final note = await showSheet<String>(context, NoteSheet(current: _note));
    if (note != null) setState(() => _note = note.trim());
  }

  /// Fills the screen with something bought before.
  void _repeat(Expense before) => setState(() {
    _amount = formatQuantity(before.pricePaisa);
    _replace = true;
    _quantity = 100;
    _note = before.item;
    _category = before.category;
    _priceError = null;
  });

  Future<void> _chooseDate() async {
    final yesterday = DateTime(_today.year, _today.month, _today.day - 1);
    final choice = await showSheet<String>(
      context,
      ChoiceSheet<String>(
        title: 'Date',
        choices: const [
          ('Today', 'today'),
          ('Yesterday', 'yesterday'),
          ('Pick a date', 'other'),
        ],
        selected: _date == _today
            ? 'today'
            : _date == yesterday
            ? 'yesterday'
            : 'other',
      ),
    );
    if (choice == null || !mounted) return;
    final picked = switch (choice) {
      'today' => _today,
      'yesterday' => yesterday,
      _ => await showDatePicker(
        context: context,
        initialDate: _date.isAfter(_today) ? _today : _date,
        firstDate: DateTime(_today.year - 10),
        lastDate: _today,
      ),
    };
    if (picked != null) setState(() => _date = picked);
  }

  /// Zero stands for no event.
  Future<void> _chooseEvent(List<ExpenseEvent> offered, int? current) async {
    final choice = await showSheet<int>(
      context,
      ChoiceSheet<int>(
        title: 'Event',
        choices: [('None', 0), for (final e in offered) (e.name, e.id)],
        selected: current ?? 0,
      ),
    );
    if (choice == null) return;
    setState(() {
      _eventChosen = true;
      _eventId = choice == 0 ? null : choice;
    });
  }

  Future<void> _save({bool addNext = false}) async {
    final price = parseHundredths(_amount);
    setState(() {
      _priceError = price == null ? 'Enter a price above 0' : null;
    });
    if (price == null || _saving) return;
    _saving = true;

    final list = context.read<ExpenseList>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final quantity = _quantity;
    final ExpenseDetails details = (
      item: _note,
      category: _category,
      pricePaisa: price,
      quantityHundredths: quantity,
      spentOn: _date,
      eventId: _event(list.events),
    );
    try {
      final existing = widget.existing;
      if (existing == null) {
        await list.add(details);
      } else {
        await list.update(existing.id, details);
      }
    } finally {
      _saving = false;
    }
    if (!mounted) return;
    if (!addNext) {
      // Say so, or it would seem to be missing from the month.
      final id = details.eventId;
      final event = id == null ? null : list.event(id);
      if (event != null && !event.countsInMonth) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Saved in ${event.name}. Not added to the month.'),
          ),
        );
      }
      return navigator.pop();
    }
    setState(() {
      _added++;
      _addedPaisa += totalPaisa(price, quantity);
      _amount = '';
      _note = '';
      _quantity = 100;
    });
  }

  Future<void> _delete() async {
    final list = context.read<ExpenseList>();
    final navigator = Navigator.of(context);
    final existing = widget.existing!;
    final sure = await confirmDelete(
      context,
      heading: 'Delete expense?',
      name: existing.title,
    );
    if (!sure) return;
    await list.delete(existing.id);
    navigator.pop();
  }

  Widget _extra(
    String key,
    IconData icon,
    String label,
    VoidCallback onPressed,
  ) => ActionChip(
    key: Key(key),
    avatar: Icon(icon, size: 18),
    // Narrow, so that the four of them share one row.
    visualDensity: VisualDensity.compact,
    padding: const EdgeInsets.all(4),
    labelPadding: const EdgeInsets.symmetric(horizontal: 4),
    label: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 140),
      child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    ),
    onPressed: onPressed,
  );

  /// The date, quantity, note and event buttons. One row where there is room,
  /// with the two that hold words giving way.
  Widget _extras(List<ExpenseEvent> offered, int? eventId, String? event) {
    final yesterday = DateTime(_today.year, _today.month, _today.day - 1);
    final date = _extra(
      'date',
      Icons.calendar_today,
      _date == _today
          ? 'Today'
          : _date == yesterday
          ? 'Yesterday'
          : DateFormat('d MMM y').format(_date),
      () => unawaited(_chooseDate()),
    );
    final quantity = _extra(
      'qty',
      Icons.numbers,
      'Qty ${formatQuantity(_quantity)}',
      () => unawaited(_chooseQuantity()),
    );
    final note = _extra(
      'note',
      Icons.edit_note,
      _note.isEmpty ? 'Note' : _note,
      () => unawaited(_chooseNote()),
    );
    final chosen = offered.isEmpty
        ? null
        : _extra(
            'event',
            Icons.event,
            event ?? 'No event',
            () => unawaited(_chooseEvent(offered, eventId)),
          );

    return LayoutBuilder(
      builder: (context, space) =>
          // Two rows on a narrow screen or with large text, so none is
          // squeezed to nothing.
          space.maxWidth < 360 ||
              MediaQuery.textScalerOf(context).scale(14) > 17
          ? Wrap(
              spacing: 6,
              alignment: WrapAlignment.center,
              children: [date, quantity, note, ?chosen],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 6,
              children: [
                date,
                quantity,
                if (_note.isEmpty) note else Flexible(child: note),
                if (chosen != null) Flexible(child: chosen),
              ],
            ),
    );
  }

  /// What was bought before, one tap away.
  Widget _recent(List<Expense> recent) => SizedBox(
    key: const Key('recent'),
    height: 48,
    child: ListView(
      scrollDirection: Axis.horizontal,
      children: [
        Center(
          child: Text('Recent', style: Theme.of(context).textTheme.labelMedium),
        ),
        for (final e in recent)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: ActionChip(
              label: Text('${e.title} ${formatTaka(e.pricePaisa)}'),
              shape: const StadiumBorder(),
              onPressed: () => _repeat(e),
            ),
          ),
      ],
    ),
  );

  /// What the budget has left, and would have after this.
  Widget _left(({String? event, int left}) leaves, {required bool after}) {
    final colors = Theme.of(context).colorScheme;
    final (:event, :left) = leaves;
    final over = left < 0;
    final text = [
      if (event != null) '$event:',
      formatTaka(left.abs()),
      over ? 'over' : 'left',
      if (event == null) 'this month',
      if (after) over ? 'with this' : 'after this',
    ].join(' ');

    return Container(
      key: const Key('left'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: over ? colors.errorContainer : colors.primaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: over ? colors.onErrorContainer : colors.onPrimaryContainer,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final theme = Theme.of(context);
    final list = context.watch<ExpenseList>();
    final eventId = _event(list.events);
    final offered = offeredEvents(list.events, _today, _date);
    // Keep the chosen one in the list even if it is an old one.
    final chosen = eventId == null ? null : list.event(eventId);
    if (chosen != null && !offered.contains(chosen)) offered.add(chosen);

    final price = parseHundredths(_amount);
    final detail = _priceError != null
        ? _priceError!
        : _quantity != 100 && price != null
        ? '${formatQuantity(_quantity)} × ${formatTaka(price)} = '
              '${formatTaka(totalPaisa(price, _quantity))}'
        : '';
    final cost = price == null ? 0 : totalPaisa(price, _quantity);
    final leaves = leftAfter(
      expenses: list.expenses ?? const [],
      events: list.events,
      monthBudget: list.budget(_date),
      date: _date,
      eventId: eventId,
      cost: cost,
      replacing: existing?.id,
    );
    final recent = existing == null
        ? recentExpenses(list.expenses ?? const [])
        : const <Expense>[];

    return Scaffold(
      // The keys are the screen's own; a keyboard only comes up for a box on
      // top, which keeps clear of it by itself.
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: Text(existing == null ? 'Add expense' : 'Edit expense'),
        actions: [
          if (existing != null)
            IconButton(
              tooltip: 'Delete expense',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => unawaited(_delete()),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Scrolls only on a screen too small to hold it.
            Expanded(
              child: LayoutBuilder(
                builder: (context, room) => SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: room.maxHeight),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Text(
                          showTyped(_amount),
                          key: const Key('amount'),
                          style: theme.textTheme.displayMedium,
                        ),
                        Text(
                          detail,
                          style: TextStyle(
                            color: _priceError == null
                                ? null
                                : theme.colorScheme.error,
                          ),
                        ),
                        if (leaves != null) _left(leaves, after: cost > 0),
                        if (recent.isNotEmpty) _recent(recent),
                        const SizedBox(height: 4),
                        LayoutBuilder(
                          builder: (context, space) => Wrap(
                            children: [
                              for (final category in ExpenseCategory.values)
                                SizedBox(
                                  width: space.maxWidth / 5,
                                  child: CategoryButton(
                                    key: Key('pick-${category.name}'),
                                    category: category,
                                    selected: _category == category,
                                    onTap: () =>
                                        setState(() => _category = category),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        _extras(offered, eventId, chosen?.name),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (_added > 0)
              Text('$_added added, ${formatTaka(_addedPaisa)} so far'),
            AmountKeypad(
              onKey: _type,
              onClear: () => setState(() => _amount = ''),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Row(
                children: [
                  if (existing == null) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => unawaited(_save(addNext: true)),
                        child: const Text(
                          'Save and add next',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: FilledButton(
                      key: const Key('save'),
                      onPressed: () => unawaited(_save()),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          price == null ? 'Save' : 'Save ${formatTaka(cost)}',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
