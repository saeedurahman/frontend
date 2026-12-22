import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/features/expenses/domain/expense_book.dart';
import 'package:frantend/features/expenses/domain/expense_text.dart';
import 'package:frantend/mobile/features/cash_register/mobile_shift_widgets.dart';
import 'package:frantend/mobile/features/expenses/mobile_expense_widgets.dart';
import 'package:frantend/mobile/features/expenses/mobile_expenses_cubit.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Add, rename and hide expense categories (needs internet).
class MobileExpenseCategoriesPage extends StatelessWidget {
  const MobileExpenseCategoriesPage({super.key, required this.cubit});

  final MobileExpensesCubit cubit;

  Future<void> _edit(BuildContext context, ExpenseCategoryEntry? category) =>
      showAppBottomSheet<void>(
        context: context,
        builder: (_) => _CategorySheet(cubit: cubit, category: category),
      );

  Future<void> _toggle(
    BuildContext context,
    ExpenseCategoryEntry category,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await cubit.setCategoryActive(category.id, !category.active);
    result.fold(
      (f) => messenger.showSnackBar(
        SnackBar(content: Text(ExpenseText.problem(f))),
      ),
      (_) {},
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MobileExpensesCubit, MobileExpensesState>(
      bloc: cubit,
      builder: (context, state) {
        final rows = <(ExpenseCategoryEntry, bool)>[
          for (final parent in state.categories)
            if (state.category(parent.parentId) == null) ...[
              (parent, false),
              for (final child in state.categories)
                if (child.parentId == parent.id) (child, true),
            ],
        ];
        return ShiftScaffold(
          title: ExpenseText.categories,
          bottom: AppButton(
            key: const Key('expense-add-category'),
            label: ExpenseText.addCategory,
            expand: true,
            onPressed: () => _edit(context, null),
          ),
          body: rows.isEmpty
              ? const SingleChildScrollView(
                  padding: EdgeInsets.all(AppDesignSpacing.screenHorizontal),
                  child: AppEmptyState(
                    illustration: AppIllustrations.emptyLedger,
                    message: ExpenseText.noCategories,
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(
                    AppDesignSpacing.screenHorizontal,
                  ),
                  itemCount: rows.length,
                  itemBuilder: (context, i) =>
                      _row(context, rows[i].$1, child: rows[i].$2),
                ),
        );
      },
    );
  }

  Widget _row(
    BuildContext context,
    ExpenseCategoryEntry category, {
    required bool child,
  }) {
    return Container(
      key: Key('category-row-${category.id}'),
      margin: EdgeInsetsDirectional.only(
        start: child ? AppDesignSpacing.lg : 0,
        bottom: AppDesignSpacing.sm,
      ),
      padding: const EdgeInsetsDirectional.only(
        start: AppDesignSpacing.md,
        end: AppDesignSpacing.xs,
        top: AppDesignSpacing.xs,
        bottom: AppDesignSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppDesignColors.surfaceCard,
        borderRadius: AppDesignRadii.cardRadius,
        border: AppDesignElevation.cardBorder,
      ),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: AppDesignSpacing.sm,
              runSpacing: AppDesignSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  category.name,
                  style: AppDesignTypography.labelLg.copyWith(
                    color: category.active
                        ? AppDesignColors.textPrimary
                        : AppDesignColors.textSecondary,
                  ),
                ),
                if (!category.active)
                  const AppStatusPill(label: ExpenseText.hidden),
              ],
            ),
          ),
          AppIconCircleButton(
            key: Key('category-rename-${category.id}'),
            icon: AppIcons.edit,
            semanticLabel: '${ExpenseText.rename} ${category.name}',
            onPressed: () => _edit(context, category),
          ),
          AppIconCircleButton(
            key: Key('category-toggle-${category.id}'),
            icon: category.active ? AppIcons.eye : AppIcons.eyeOff,
            semanticLabel:
                '${category.active ? ExpenseText.hide : ExpenseText.show} '
                '${category.name}',
            onPressed: () => _toggle(context, category),
          ),
        ],
      ),
    );
  }
}

class _CategorySheet extends StatefulWidget {
  const _CategorySheet({required this.cubit, this.category});

  final MobileExpensesCubit cubit;
  final ExpenseCategoryEntry? category;

  @override
  State<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<_CategorySheet> {
  late final _name = TextEditingController(text: widget.category?.name ?? '');
  String? _parentId;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().length < 2) {
      setState(() => _error = ExpenseText.nameRequired);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.cubit.saveCategory(
      id: widget.category?.id,
      name: _name.text,
      parentId: _parentId,
    );
    if (!mounted) return;
    result.fold(
      (f) => setState(() {
        _busy = false;
        _error = ExpenseText.problem(f);
      }),
      (_) => Navigator.of(context).pop(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final parents = widget.category == null
        ? widget.cubit.state.topCategories
        : const <ExpenseCategoryEntry>[];
    return ExpenseSheet(
      title: widget.category == null
          ? ExpenseText.addCategory
          : ExpenseText.rename,
      children: [
        AppTextField(
          key: const Key('category-name'),
          label: ExpenseText.categoryName,
          controller: _name,
          errorText: _error,
        ),
        const SizedBox(height: AppDesignSpacing.md12),
        if (parents.isNotEmpty)
          ExpenseChoice(
            label: ExpenseText.parent,
            chips: [
              AppCategoryChip(
                label: ExpenseText.topLevel,
                selected: _parentId == null,
                onTap: () => setState(() => _parentId = null),
              ),
              for (final p in parents)
                AppCategoryChip(
                  label: p.name,
                  selected: _parentId == p.id,
                  onTap: () => setState(() => _parentId = p.id),
                ),
            ],
          ),
        AppButton(
          key: const Key('category-save'),
          label: ExpenseText.saveCategory,
          expand: true,
          loading: _busy,
          onPressed: _save,
        ),
      ],
    );
  }
}
