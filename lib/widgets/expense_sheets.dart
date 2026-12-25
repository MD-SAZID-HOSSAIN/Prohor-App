import 'package:material_ui/material_ui.dart';

import '../data/money.dart';

/// The small panels behind the date, quantity, note and event buttons.
Future<T?> showSheet<T>(BuildContext context, Widget child) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => Padding(
        // Stays above the keyboard when there is one.
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(top: false, child: child),
      ),
    );

/// A title over a set of choices; a tap picks one and closes.
class ChoiceSheet<T> extends StatelessWidget {
  const ChoiceSheet({
    super.key,
    required this.title,
    required this.choices,
    required this.selected,
  });

  final String title;
  final List<(String, T)> choices;
  final T selected;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(title, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: [
          for (final (label, value) in choices)
            ChoiceChip(
              label: Text(label),
              showCheckmark: false,
              selected: value == selected,
              onSelected: (_) => Navigator.pop(context, value),
            ),
        ],
      ),
    ],
  );
}

/// Returns the quantity in hundredths.
class QuantitySheet extends StatefulWidget {
  const QuantitySheet({super.key, required this.current});

  final int current;

  @override
  State<QuantitySheet> createState() => _QuantitySheetState();
}

class _QuantitySheetState extends State<QuantitySheet> {
  late final _quantity = TextEditingController(
    text: formatQuantity(widget.current),
  );
  String? _error;

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  void _step(int hundredths) {
    final next = (parseHundredths(_quantity.text) ?? 0) + hundredths;
    if (next > 0) _quantity.text = formatQuantity(next);
  }

  void _done() {
    final quantity = parseHundredths(_quantity.text);
    if (quantity == null) {
      setState(() => _error = 'Enter a quantity above 0');
      return;
    }
    Navigator.pop(context, quantity);
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Quantity', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Row(
          children: [
            IconButton.filledTonal(
              tooltip: 'One less',
              icon: const Icon(Icons.remove),
              onPressed: () => _step(-100),
            ),
            Expanded(
              child: TextField(
                key: const Key('quantity'),
                controller: _quantity,
                // Typing replaces the number, not adds a digit to it.
                onTap: () => _quantity.selection = TextSelection(
                  baseOffset: 0,
                  extentOffset: _quantity.text.length,
                ),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(errorText: _error),
                onSubmitted: (_) => _done(),
              ),
            ),
            IconButton.filledTonal(
              tooltip: 'One more',
              icon: const Icon(Icons.add),
              onPressed: () => _step(100),
            ),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: _done, child: const Text('Done')),
      ],
    ),
  );
}

/// Returns the typed note.
class NoteSheet extends StatefulWidget {
  const NoteSheet({super.key, required this.current});

  final String current;

  @override
  State<NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<NoteSheet> {
  late final _note = TextEditingController(text: widget.current);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _done() => Navigator.pop(context, _note.text);

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('item'),
          controller: _note,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'What did you buy?'),
          onSubmitted: (_) => _done(),
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: _done, child: const Text('Done')),
      ],
    ),
  );
}
