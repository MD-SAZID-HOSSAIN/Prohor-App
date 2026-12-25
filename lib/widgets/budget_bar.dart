import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/expense_summary.dart';
import '../data/money.dart';
import '../theme.dart';

/// For example '৳760 left' or '৳40 over'.
String leftOrOver(int spent, int budget) => spent > budget
    ? '${formatTaka(spent - budget)} over'
    : '${formatTaka(budget - spent)} left';

/// How much of a budget is used, on a coloured card. The amount left or over
/// is written next to it, so that colour is never the only sign.
class BudgetBar extends StatelessWidget {
  const BudgetBar({super.key, required this.spent, required this.budget});

  final int spent;
  final int budget;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(5),
    child: LinearProgressIndicator(
      value: min(spent / budget, 1),
      minHeight: 9,
      backgroundColor: Colors.white24,
      color: switch (budgetLevel(spent, budget)) {
        BudgetLevel.ok => AppColors.marigold,
        BudgetLevel.warning => const Color(0xFFFF9B50),
        BudgetLevel.over => const Color(0xFFFF8A80),
      },
    ),
  );
}
