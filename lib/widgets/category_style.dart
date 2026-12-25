import 'package:material_ui/material_ui.dart';

import '../data/models.dart';

/// Each category has its own icon and colour, so it is found at a glance. The
/// name is always written too.
extension CategoryStyle on ExpenseCategory {
  IconData get icon => switch (this) {
    ExpenseCategory.food => Icons.restaurant,
    ExpenseCategory.transport => Icons.directions_bus,
    ExpenseCategory.bills => Icons.receipt_long,
    ExpenseCategory.shopping => Icons.shopping_bag,
    ExpenseCategory.health => Icons.medical_services,
    ExpenseCategory.education => Icons.school,
    ExpenseCategory.family => Icons.family_restroom,
    ExpenseCategory.charity => Icons.volunteer_activism,
    ExpenseCategory.other => Icons.category,
  };

  Color get color => switch (this) {
    ExpenseCategory.food => Colors.orange.shade800,
    ExpenseCategory.transport => Colors.blue.shade700,
    ExpenseCategory.bills => Colors.purple.shade600,
    ExpenseCategory.shopping => Colors.pink.shade600,
    ExpenseCategory.health => Colors.red.shade700,
    ExpenseCategory.education => Colors.indigo.shade600,
    ExpenseCategory.family => Colors.brown.shade600,
    ExpenseCategory.charity => Colors.green.shade700,
    ExpenseCategory.other => Colors.blueGrey.shade600,
  };

  /// The same colour, lightened on a dark screen.
  Color tone(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? Color.lerp(color, Colors.white, 0.45)!
      : color;
}

/// The category's icon in a round spot of its colour.
class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar({
    super.key,
    required this.category,
    this.filled = false,
    this.radius = 20,
  });

  final ExpenseCategory category;

  /// A solid circle, to show that it is chosen.
  final bool filled;
  final double radius;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: radius,
    backgroundColor: filled
        ? category.color
        : category.tone(context).withValues(alpha: 0.16),
    child: Icon(
      category.icon,
      size: radius,
      color: filled ? Colors.white : category.tone(context),
    ),
  );
}

/// One choice in the grid of categories.
class CategoryButton extends StatelessWidget {
  const CategoryButton({
    super.key,
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final ExpenseCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            CategoryAvatar(category: category, filled: selected, radius: 22),
            const SizedBox(height: 4),
            // Shrinks to fit its column rather than lose letters.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                category.label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  color: selected ? category.tone(context) : null,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
