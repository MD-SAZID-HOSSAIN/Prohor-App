import 'package:material_ui/material_ui.dart';

/// Number keys that are part of the screen, so that nothing is covered. '<'
/// erases, and holding it clears.
class AmountKeypad extends StatelessWidget {
  const AmountKeypad({super.key, required this.onKey, required this.onClear});

  final void Function(String key) onKey;
  final VoidCallback onClear;

  static const _rows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    ['.', '0', '<'],
  ];

  /// Lower keys leave room for the rest on a short screen.
  static double _keyHeight(BuildContext context) =>
      MediaQuery.sizeOf(context).height < 700 ? 44 : 52;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final row in _rows)
        Row(
          children: [
            for (final key in row)
              Expanded(
                child: InkWell(
                  key: Key('key-$key'),
                  onTap: () => onKey(key),
                  onLongPress: key == '<' ? onClear : null,
                  child: SizedBox(
                    height: _keyHeight(context),
                    child: Center(
                      child: key == '<'
                          ? const Icon(
                              Icons.backspace_outlined,
                              semanticLabel: 'Erase',
                            )
                          : Text(
                              key,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                    ),
                  ),
                ),
              ),
          ],
        ),
    ],
  );
}
