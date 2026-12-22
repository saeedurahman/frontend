import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/features/expenses/domain/expense_book.dart';
import 'package:frantend/features/expenses/domain/expense_text.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:intl/intl.dart';

/// Pieces shared by the expense screens.
String expenseDay(String isoDay) {
  final date = DateTime.tryParse(isoDay);
  return date == null ? isoDay : DateFormat('d MMM yyyy', 'en_US').format(date);
}

/// A bottom sheet that stays above the keyboard and scrolls when tall.
class ExpenseSheet extends StatelessWidget {
  const ExpenseSheet({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: AppDesignTypography.headlineSm),
          const SizedBox(height: AppDesignSpacing.md12),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One choice of a [pickExpenseOption] sheet.
class ExpenseOption {
  const ExpenseOption(this.value, this.label);

  final String value;
  final String label;
}

/// The chosen value; null when the sheet was dismissed.
Future<String?> pickExpenseOption(
  BuildContext context, {
  required String title,
  required List<ExpenseOption> options,
  String? selected,
}) {
  return showAppBottomSheet<String>(
    context: context,
    builder: (sheet) => ExpenseSheet(
      title: title,
      children: [
        for (final option in options)
          InkWell(
            key: Key('expense-option-${option.value}'),
            onTap: () => Navigator.of(sheet).pop(option.value),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppDesignSpacing.minTouchTarget,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      option.label,
                      style: AppDesignTypography.bodyMd,
                    ),
                  ),
                  if (option.value == selected)
                    const AppIcon(
                      AppIcons.check,
                      color: AppDesignColors.primary,
                    ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

/// Which open drawer a correction goes into; null when dismissed.
Future<String?> pickExpenseDrawer(
  BuildContext context,
  List<ExpenseShift> drawers,
) =>
    pickExpenseOption(
      context,
      title: ExpenseText.whichShift,
      options: [for (final d in drawers) ExpenseOption(d.id, d.label)],
    );

/// A field's label with its chips under it.
class ExpenseChoice extends StatelessWidget {
  const ExpenseChoice({
    super.key,
    required this.label,
    required this.chips,
    this.error,
    this.help,
  });

  final String label;
  final List<Widget> chips;
  final String? error;
  final String? help;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppDesignSpacing.md12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppDesignTypography.labelMd),
          const SizedBox(height: AppDesignSpacing.xs),
          Wrap(
            spacing: AppDesignSpacing.sm,
            runSpacing: AppDesignSpacing.xs,
            children: chips,
          ),
          if (help != null)
            Text(
              help!,
              style: AppDesignTypography.bodySm.copyWith(
                color: AppDesignColors.textSecondary,
              ),
            ),
          if (error != null)
            Text(
              error!,
              style: AppDesignTypography.bodySm.copyWith(
                color: AppDesignColors.udhaar,
              ),
            ),
        ],
      ),
    );
  }
}
