import 'package:material_ui/material_ui.dart';

/// The week as it runs in Bangladesh: each day, its letter and its name.
const _week = [
  (DateTime.saturday, 'S', 'Saturday'),
  (DateTime.sunday, 'S', 'Sunday'),
  (DateTime.monday, 'M', 'Monday'),
  (DateTime.tuesday, 'T', 'Tuesday'),
  (DateTime.wednesday, 'W', 'Wednesday'),
  (DateTime.thursday, 'T', 'Thursday'),
  (DateTime.friday, 'F', 'Friday'),
];

/// Seven circles with [day] filled. With [onSelect] a tap picks another.
class Weekdays extends StatelessWidget {
  const Weekdays({super.key, required this.day, this.onSelect});

  final int day;
  final void Function(int day)? onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final picking = onSelect != null;
    final size = picking ? 36.0 : 20.0;

    Widget circle(int value, String letter) => Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: value == day ? colors.primary : colors.surfaceContainerHighest,
      ),
      child: Text(
        letter,
        style: TextStyle(
          fontSize: size * 0.45,
          fontWeight: FontWeight.w700,
          color: value == day ? colors.onPrimary : colors.onSurfaceVariant,
        ),
      ),
    );

    if (!picking) {
      final name = _week.firstWhere((d) => d.$1 == day).$3;
      return Semantics(
        label: name,
        excludeSemantics: true,
        child: Wrap(
          spacing: 4,
          children: [
            for (final (value, letter, _) in _week) circle(value, letter),
          ],
        ),
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final (value, letter, name) in _week)
          Semantics(
            button: true,
            selected: value == day,
            label: name,
            excludeSemantics: true,
            child: InkWell(
              key: Key('weekday-$value'),
              customBorder: const CircleBorder(),
              onTap: () => onSelect!(value),
              child: circle(value, letter),
            ),
          ),
      ],
    );
  }
}
