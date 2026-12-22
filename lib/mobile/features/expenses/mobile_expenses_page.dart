import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/error_handler.dart';
import 'package:frantend/core/offline/offline_writer.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/sync/sync_engine.dart';
import 'package:frantend/core/sync/sync_store.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:frantend/features/branches/presentation/cubit/branch_selector_cubit.dart';
import 'package:frantend/features/cash_register/domain/repositories/cash_register_repository.dart';
import 'package:frantend/features/expenses/data/local_expense_book.dart';
import 'package:frantend/features/expenses/domain/expense_book.dart';
import 'package:frantend/features/expenses/domain/expense_text.dart';
import 'package:frantend/features/khata/domain/payment_source.dart';
import 'package:frantend/mobile/features/cash_register/mobile_cash_register_page.dart';
import 'package:frantend/mobile/features/cash_register/mobile_shift_widgets.dart';
import 'package:frantend/mobile/features/expenses/mobile_expense_categories_page.dart';
import 'package:frantend/mobile/features/expenses/mobile_expense_form_page.dart';
import 'package:frantend/mobile/features/expenses/mobile_expense_widgets.dart';
import 'package:frantend/mobile/features/expenses/mobile_expenses_cubit.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// M6-2 Expenses: the list, read from the phone's own database.
class MobileExpensesPage extends StatefulWidget {
  const MobileExpensesPage({
    super.key,
    required this.cubit,
    this.onOpenShift,
    this.ownsCubit = false,
  });

  final MobileExpensesCubit cubit;
  final Future<void> Function(BuildContext context)? onOpenShift;
  final bool ownsCubit;

  static Future<void> open(
    BuildContext context, {
    required UserAccess access,
  }) async {
    final user = await sl<AuthLocalDataSource>().getCachedUser();
    if (user == null || !context.mounted) return;
    final branchId = sl.isRegistered<BranchSelectorCubit>()
        ? sl<BranchSelectorCubit>().state.selectedBranchId ?? user.branchId
        : user.branchId;
    final cubit = MobileExpensesCubit(
      book: LocalExpenseBook(
        store: sl<SyncStore>(),
        writer: sl<OfflineWriter>(),
        dio: sl<Dio>(),
        errorHandler: sl<ErrorHandler>(),
        shifts: sl<CashRegisterRepository>(),
        requestSync: () => sl<SyncEngine>().requestSync(),
      ),
      access: access,
      userId: user.id,
      branchId: branchId,
    );
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MobileExpensesPage(
          cubit: cubit,
          ownsCubit: true,
          onOpenShift: (context) =>
              MobileCashRegisterPage.open(context, access: access),
        ),
      ),
    );
  }

  @override
  State<MobileExpensesPage> createState() => _MobileExpensesPageState();
}

class _MobileExpensesPageState extends State<MobileExpensesPage> {
  MobileExpensesCubit get _cubit => widget.cubit;

  @override
  void initState() {
    super.initState();
    if (_cubit.canView) unawaited(_cubit.refresh());
  }

  @override
  void dispose() {
    if (widget.ownsCubit) unawaited(_cubit.close());
    super.dispose();
  }

  Future<void> _openForm([ExpenseEntry? entry]) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => MobileExpenseFormPage(
            cubit: _cubit,
            entry: entry,
            onOpenShift: widget.onOpenShift,
          ),
        ),
      );

  Future<void> _openCategories() => Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => MobileExpenseCategoriesPage(cubit: _cubit),
        ),
      );

  Future<void> _pickCategory(MobileExpensesState state) async {
    final chosen = await pickExpenseOption(
      context,
      title: ExpenseText.category,
      selected: state.categoryId ?? '',
      options: [
        const ExpenseOption('', ExpenseText.allCategories),
        for (final c in state.categories)
          ExpenseOption(c.id, state.categoryName(c.id)),
      ],
    );
    if (chosen == null) return;
    await _cubit.setCategory(chosen.isEmpty ? null : chosen);
  }

  Future<void> _pickSource(MobileExpensesState state) async {
    final chosen = await pickExpenseOption(
      context,
      title: ExpenseText.paidFrom,
      selected: state.source ?? '',
      options: [
        const ExpenseOption('', ExpenseText.allSources),
        for (final s in PaymentSource.expenseSources)
          ExpenseOption(s.apiValue, s.label),
      ],
    );
    if (chosen == null) return;
    await _cubit.setSource(chosen.isEmpty ? null : chosen);
  }

  Future<void> _pickRange(MobileExpensesState state) async {
    final today = _cubit.today;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(today.year - 2),
      lastDate: today,
      initialDateRange: DateTimeRange(start: state.from, end: state.to),
    );
    if (picked == null) return;
    await _cubit.setRange(
      ExpenseRange.custom,
      from: picked.start,
      to: picked.end,
    );
  }

  Future<void> _openDetail(ExpenseEntry entry) async {
    final action = await showAppBottomSheet<_Action>(
      context: context,
      builder: (_) => _DetailSheet(
        entry: entry,
        category: _cubit.state.categoryName(entry.categoryId),
        canEdit: _cubit.canEdit,
        canDelete: _cubit.canDelete,
      ),
    );
    if (!mounted) return;
    switch (action) {
      case _Action.edit:
        await _openForm(entry);
      case _Action.delete:
        await _delete(entry);
      case _Action.discard:
        if (await _confirm(ExpenseText.discardAsk, ExpenseText.discard)) {
          await _cubit.discard(entry);
        }
      case null:
        break;
    }
  }

  Future<bool> _confirm(String question, String yes) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          content: Text(question, style: AppDesignTypography.bodyMd),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(false),
              child: const Text(ExpenseText.cancel),
            ),
            TextButton(
              key: const Key('expense-confirm'),
              onPressed: () => Navigator.of(dialog).pop(true),
              child: Text(
                yes,
                style: const TextStyle(color: AppDesignColors.udhaar),
              ),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _delete(ExpenseEntry entry) async {
    final drawer = entry.source == 'drawer';
    final question = [
      ExpenseText.deleteAsk,
      if (drawer) ExpenseText.deleteDrawer,
    ].join(' ');
    if (!await _confirm(question, ExpenseText.delete) || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    var result = await _cubit.delete(entry.id);
    final failure = result.fold((f) => f, (_) => null);
    if (failure != null && _cubit.needsDrawerChoice(failure) && mounted) {
      final drawers = await _cubit.drawers();
      if (drawers.isNotEmpty && mounted) {
        final chosen = await pickExpenseDrawer(context, drawers);
        if (chosen != null) {
          result = await _cubit.delete(entry.id, shiftId: chosen);
        }
      }
    }
    messenger.showSnackBar(SnackBar(
      content: Text(
        result.fold(ExpenseText.problem, (_) => ExpenseText.deleted),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MobileExpensesCubit, MobileExpensesState>(
      bloc: _cubit,
      builder: (context, state) => ShiftScaffold(
        title: ExpenseText.title,
        action: _cubit.canView && _cubit.canManageCategories
            ? AppIconCircleButton(
                key: const Key('expense-categories'),
                icon: AppIcons.settings,
                semanticLabel: ExpenseText.categories,
                onPressed: _openCategories,
              )
            : null,
        bottom: _cubit.canAdd
            ? AppButton(
                key: const Key('expense-add'),
                label: ExpenseText.add,
                leadingIcon: AppIcons.plus,
                expand: true,
                onPressed: _openForm,
              )
            : null,
        body: _body(state),
      ),
    );
  }

  Widget _body(MobileExpensesState state) {
    const padding = EdgeInsets.all(AppDesignSpacing.screenHorizontal);
    if (!_cubit.canView) {
      return const SingleChildScrollView(
        padding: padding,
        child: AppEmptyState(
          illustration: AppIllustrations.noAccess,
          message: ExpenseText.noAccess,
        ),
      );
    }
    if (state.loading) {
      return const Padding(
        padding: padding,
        child: Column(
          children: [
            AppSkeletonBox(width: double.infinity, height: 120),
            SizedBox(height: AppDesignSpacing.md12),
            AppSkeletonBox(width: double.infinity, height: 72),
          ],
        ),
      );
    }
    if (state.error != null) {
      return SingleChildScrollView(
        padding: padding,
        child: AppErrorState(
          message: state.error!,
          retryLabel: 'Retry',
          onRetry: _cubit.load,
        ),
      );
    }
    final header = _header(state);
    final entries = state.entries;
    return RefreshIndicator(
      color: AppDesignColors.primary,
      onRefresh: _cubit.refresh,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: padding,
        itemCount: header.length + (entries.isEmpty ? 1 : entries.length),
        itemBuilder: (context, i) {
          if (i < header.length) return header[i];
          if (entries.isEmpty) {
            return const AppEmptyState(
              illustration: AppIllustrations.emptyLedger,
              message: ExpenseText.empty,
            );
          }
          final entry = entries[i - header.length];
          return _ExpenseRow(
            key: Key('expense-row-${entry.id}'),
            entry: entry,
            category: state.categoryName(entry.categoryId),
            onTap: () => _openDetail(entry),
          );
        },
      ),
    );
  }

  List<Widget> _header(MobileExpensesState state) {
    Widget range(ExpenseRange value, String label) => AppCategoryChip(
          key: Key('expense-range-${value.name}'),
          label: label,
          selected: state.range == value,
          onTap: value == ExpenseRange.custom
              ? () => _pickRange(state)
              : () => _cubit.setRange(value),
        );
    final totals = state.totals;
    return [
      Wrap(
        spacing: AppDesignSpacing.sm,
        children: [
          range(ExpenseRange.today, ExpenseText.today),
          range(ExpenseRange.week, ExpenseText.week),
          range(ExpenseRange.month, ExpenseText.month),
          range(ExpenseRange.custom, ExpenseText.custom),
        ],
      ),
      Wrap(
        spacing: AppDesignSpacing.sm,
        children: [
          AppCategoryChip(
            key: const Key('expense-filter-category'),
            label: state.categoryId == null
                ? ExpenseText.allCategories
                : state.categoryName(state.categoryId),
            selected: state.categoryId != null,
            onTap: () => _pickCategory(state),
          ),
          AppCategoryChip(
            key: const Key('expense-filter-source'),
            label: state.source == null
                ? ExpenseText.allSources
                : ExpenseText.source(state.source),
            selected: state.source != null,
            onTap: () => _pickSource(state),
          ),
        ],
      ),
      const SizedBox(height: AppDesignSpacing.sm),
      if (state.range == ExpenseRange.custom)
        Padding(
          padding: const EdgeInsets.only(bottom: AppDesignSpacing.sm),
          child: Text(
            '${expenseDay(ExpenseMath.day(state.from))} to '
            '${expenseDay(ExpenseMath.day(state.to))}',
            style: AppDesignTypography.labelMd,
          ),
        ),
      if (_cubit.beyondHistory)
        ShiftNotice(ExpenseText.history(_cubit.book.historyDays)),
      ShiftCard(
        key: const Key('expense-totals'),
        children: [
          ShiftBigNumber(label: ExpenseText.total, amount: totals.total),
          if (totals.bySource.isNotEmpty || totals.unpaid > Decimal.zero)
            const SizedBox(height: AppDesignSpacing.sm),
          for (final e in totals.bySource.entries)
            ShiftMoneyRow(
              label: ExpenseText.source(e.key),
              value: formatPKR(e.value),
            ),
          if (totals.unpaid > Decimal.zero)
            ShiftMoneyRow(
              label: ExpenseText.notPaid,
              value: formatPKR(totals.unpaid),
            ),
        ],
      ),
    ];
  }
}

class _ExpenseRow extends StatelessWidget {
  const _ExpenseRow({
    super.key,
    required this.entry,
    required this.category,
    required this.onTap,
  });

  final ExpenseEntry entry;
  final String category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final line = [
      expenseDay(entry.date),
      ExpenseText.source(entry.source),
    ].join(' · ');
    final secondary = AppDesignTypography.bodySm.copyWith(
      color: AppDesignColors.textSecondary,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppDesignSpacing.sm),
      child: Material(
        color: AppDesignColors.surfaceCard,
        borderRadius: AppDesignRadii.cardRadius,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppDesignRadii.cardRadius,
          child: Container(
            padding: const EdgeInsets.all(AppDesignSpacing.md12),
            decoration: BoxDecoration(
              borderRadius: AppDesignRadii.cardRadius,
              border: AppDesignElevation.cardBorder,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppDesignTypography.labelLg,
                      ),
                      if (entry.note != null)
                        Text(
                          entry.note!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppDesignTypography.bodySm,
                        ),
                      Text(line, style: secondary),
                      if (entry.sync != ExpenseSync.synced) ...[
                        const SizedBox(height: AppDesignSpacing.xs),
                        AppStatusPill(
                          label: entry.sync == ExpenseSync.refused
                              ? ExpenseText.refused
                              : ExpenseText.waiting,
                          tone: entry.sync == ExpenseSync.refused
                              ? AppStatusTone.danger
                              : AppStatusTone.warning,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppDesignSpacing.sm),
                ShiftAmountText(
                  formatPKR(entry.total),
                  style: AppDesignTypography.labelLg.tnum,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _Action { edit, delete, discard }

class _DetailSheet extends StatelessWidget {
  const _DetailSheet({
    required this.entry,
    required this.category,
    required this.canEdit,
    required this.canDelete,
  });

  final ExpenseEntry entry;
  final String category;
  final bool canEdit;
  final bool canDelete;

  @override
  Widget build(BuildContext context) {
    void done(_Action action) => Navigator.of(context).pop(action);
    return ExpenseSheet(
      title: category,
      children: [
        ShiftBigNumber(label: ExpenseText.amount, amount: entry.total),
        const SizedBox(height: AppDesignSpacing.sm),
        ShiftMoneyRow(
          label: ExpenseText.date,
          value: expenseDay(entry.date),
        ),
        ShiftMoneyRow(
          label: ExpenseText.paidFrom,
          value: ExpenseText.source(entry.source),
        ),
        if (entry.number != null && entry.sync == ExpenseSync.synced)
          ShiftMoneyRow(label: 'Number', value: entry.number!),
        if (entry.note != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppDesignSpacing.xs),
            child: Text(entry.note!, style: AppDesignTypography.bodyMd),
          ),
        const SizedBox(height: AppDesignSpacing.md12),
        if (entry.sync == ExpenseSync.waiting)
          const ShiftNotice(ExpenseText.waitingHelp),
        if (entry.sync == ExpenseSync.refused) ...[
          ShiftNotice(entry.problem ?? ExpenseText.refused),
          AppButton(
            key: const Key('expense-discard'),
            label: ExpenseText.discard,
            variant: AppButtonVariant.destructive,
            expand: true,
            onPressed: () => done(_Action.discard),
          ),
        ],
        if (entry.sync == ExpenseSync.synced && canEdit) ...[
          AppButton(
            key: const Key('expense-edit'),
            label: ExpenseText.edit,
            leadingIcon: AppIcons.edit,
            variant: AppButtonVariant.secondary,
            expand: true,
            onPressed: () => done(_Action.edit),
          ),
          const SizedBox(height: AppDesignSpacing.sm),
        ],
        if (entry.sync == ExpenseSync.synced && canDelete)
          AppButton(
            key: const Key('expense-delete'),
            label: ExpenseText.delete,
            leadingIcon: AppIcons.trash,
            variant: AppButtonVariant.destructive,
            expand: true,
            onPressed: () => done(_Action.delete),
          ),
      ],
    );
  }
}
