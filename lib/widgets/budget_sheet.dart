import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/money.dart';
import 'amount_keypad.dart';

/// Sets a month's budget with a ready amount or the app's own keypad. Returns
/// the paisa, zero to remove it, or nothing when closed.
class BudgetSheet extends StatefulWidget {
  const BudgetSheet({
    super.key,
    required this.month,
    required this.current,
    required this.spent,
    required this.onlyThisMonth,
  });

  /// True for a month that is over, which is changed on its own.
  final bool onlyThisMonth;
  final DateTime month;
  final int? current;
  final int spent;

  @override
  State<BudgetSheet> createState() => _BudgetSheetState();
}

class _BudgetSheetState extends State<BudgetSheet> {
  static const _ready = [10000, 15000, 20000, 30000];

  /// As typed on the keypad.
  late var _amount = widget.current == null
      ? ''
      : formatQuantity(widget.current!);

  /// The first digit starts a new amount, not adds to the one shown.
  var _replace = true;
  String? _error;

  void _type(String key) => setState(() {
    if (_replace && key != '<') _amount = '';
    _replace = false;
    _amount = typeAmount(_amount, key);
    _error = null;
  });

  void _save() {
    final paisa = parseHundredths(_amount);
    if (paisa == null) {
      setState(() => _error = 'Enter an amount above 0');
      return;
    }
    Navigator.pop(context, paisa);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final paisa = parseHundredths(_amount);
    final days = DateTime(widget.month.year, widget.month.month + 1, 0).day;
    final spent = 'spent so far ${formatTaka(widget.spent)}';

    return SingleChildScrollView(
      child: Column(
        key: const Key('budget-sheet'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Monthly budget',
            style: TextStyle(
              color: colors.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            widget.onlyThisMonth
                ? 'For ${DateFormat('MMMM y').format(widget.month)} only'
                : 'From ${DateFormat('MMMM y').format(widget.month)} onwards',
            style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
          ),
          Text(
            showTyped(_amount),
            key: const Key('budget-amount'),
            textAlign: TextAlign.center,
            style: theme.textTheme.displayMedium?.copyWith(
              color: colors.primary,
              fontWeight: FontWeight.w300,
            ),
          ),
          Text(
            _error ??
                (paisa == null
                    ? 'Spent so far ${formatTaka(widget.spent)}'
                    : 'About ${formatTaka(paisa ~/ days ~/ 100 * 100)} a day'
                          '  ·  $spent'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: _error == null ? colors.onSurfaceVariant : colors.error,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final taka in _ready)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        minimumSize: const Size(0, 44),
                        backgroundColor: paisa == taka * 100
                            ? colors.primary
                            : null,
                        foregroundColor: paisa == taka * 100
                            ? colors.onPrimary
                            : colors.onSurface,
                      ),
                      onPressed: () => setState(() {
                        _amount = '$taka';
                        _replace = true;
                        _error = null;
                      }),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(formatTaka(taka * 100)),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          AmountKeypad(
            onKey: _type,
            onClear: () => setState(() {
              _amount = '';
              _replace = false;
            }),
          ),
          const SizedBox(height: 8),
          FilledButton(onPressed: _save, child: const Text('Save budget')),
          if (widget.current != null)
            TextButton(
              onPressed: () => Navigator.pop(context, 0),
              child: const Text('Remove budget'),
            ),
        ],
      ),
    );
  }
}
