import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/expenses/domain/expense_book.dart';
import 'package:frantend/features/expenses/domain/expense_text.dart';
import 'package:frantend/features/khata/domain/payment_source.dart';
import 'package:frantend/mobile/features/cash_register/mobile_shift_widgets.dart';
import 'package:frantend/mobile/features/expenses/mobile_expense_widgets.dart';
import 'package:frantend/mobile/features/expenses/mobile_expenses_cubit.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Add an expense, or change a saved one ([entry]).
class MobileExpenseFormPage extends StatefulWidget {
  const MobileExpenseFormPage({
    super.key,
    required this.cubit,
    this.entry,
    this.onOpenShift,
  });

  final MobileExpensesCubit cubit;
  final ExpenseEntry? entry;

  /// Takes the user to open a shift and comes back.
  final Future<void> Function(BuildContext context)? onOpenShift;

  @override
  State<MobileExpenseFormPage> createState() => _MobileExpenseFormPageState();
}

class _MobileExpenseFormPageState extends State<MobileExpenseFormPage> {
  MobileExpensesCubit get _cubit => widget.cubit;
  ExpenseEntry? get _entry => widget.entry;
  bool get _editing => _entry != null;

  late final _amount = TextEditingController(
    text: _entry?.amount.toString() ?? '',
  );
  late final _note = TextEditingController(text: _entry?.note ?? '');
  late DateTime _date = DateTime.tryParse(_entry?.date ?? '') ?? _cubit.today;

  /// New expenses start on the drawer, the usual way shop expenses are paid.
  late String? _source = _editing ? _entry!.source : 'drawer';
  String? _categoryId;
  String? _subId;
  List<ExpenseShift>? _drawers;
  String? _shiftId;
  bool _busy = false;
  String? _error;
  String? _amountError;
  String? _categoryError;

  /// The source of a saved expense can be moved only when it is one payment.
  bool get _sourceFixed => _editing && (_entry!.parts.length != 1);

  bool get _sourceChanged => !_editing || _source != _entry!.source;

  bool get _picksDrawer => _source == 'drawer' && _sourceChanged;

  @override
  void initState() {
    super.initState();
    unawaited(_loadDrawers());
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _loadDrawers() async {
    final drawers = await _cubit.drawers();
    if (!mounted) return;
    setState(() {
      _drawers = drawers;
      if (!drawers.any((d) => d.id == _shiftId)) {
        _shiftId = drawers.where((d) => d.mine).firstOrNull?.id;
      }
    });
  }

  Future<void> _openShift() async {
    await widget.onOpenShift!(context);
    await _loadDrawers();
  }

  Future<void> _pickDate() async {
    final today = _cubit.today;
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(today) ? today : _date,
      firstDate: DateTime(today.year - 2),
      lastDate: today,
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final amount = ShiftAmountField.read(_amount);
    final category = _subId ?? _categoryId;
    setState(() {
      _error = null;
      _amountError = amount == null || amount <= Decimal.zero
          ? ExpenseText.amountRequired
          : null;
      _categoryError = !_editing && category == null
          ? ExpenseText.categoryRequired
          : null;
    });
    if (_amountError != null || _categoryError != null) return;
    if (_picksDrawer && _shiftId == null) {
      setState(
        () => _error = (_drawers ?? const []).isEmpty
            ? ExpenseText.noOpenShift
            : ExpenseText.chooseShift,
      );
      return;
    }
    if (_editing) return _saveChanges(amount!);
    final branch = _cubit.branchId;
    if (branch == null) return;
    setState(() => _busy = true);
    _finish(
      await _cubit.add(
        NewExpense(
          branchId: branch,
          categoryId: category!,
          amount: amount!,
          date: _date,
          source: _source!,
          shiftId: _picksDrawer ? _shiftId : null,
          note: _note.text,
        ),
      ),
      ExpenseText.saved,
    );
  }

  Future<void> _saveChanges(Decimal amount) async {
    final entry = _entry!;
    final note = _note.text.trim();
    final dateChanged = ExpenseMath.day(_date) != entry.date;
    ExpenseChange change({String? shiftId}) => ExpenseChange(
      amount: amount == entry.amount ? null : amount,
      date: dateChanged ? _date : null,
      note: note == (entry.note ?? '') ? null : note,
      source: _sourceChanged ? _source : null,
      shiftId: shiftId ?? (_picksDrawer ? _shiftId : null),
    );
    if (change().isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _busy = true);
    var result = await _cubit.update(entry.id, change());
    final failure = result.fold((f) => f, (_) => null);
    if (failure != null && _cubit.needsDrawerChoice(failure) && mounted) {
      final others = await _cubit.drawers();
      if (others.isNotEmpty && mounted) {
        final chosen = await pickExpenseDrawer(context, others);
        if (chosen != null) {
          result = await _cubit.update(entry.id, change(shiftId: chosen));
        }
      }
    }
    _finish(result, ExpenseText.updated);
  }

  void _finish(Either<Failure, void> result, String done) {
    if (!mounted) return;
    result.fold(
      (failure) => setState(() {
        _busy = false;
        _error = ExpenseText.problem(failure);
      }),
      (_) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(SnackBar(content: Text(done)));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MobileExpensesCubit, MobileExpensesState>(
      bloc: _cubit,
      builder: (context, state) => ShiftScaffold(
        title: _editing ? ExpenseText.edit : ExpenseText.add,
        bottom: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null) ...[
              Text(
                _error!,
                key: const Key('expense-error'),
                style: AppDesignTypography.bodySm.copyWith(
                  color: AppDesignColors.udhaar,
                ),
              ),
              const SizedBox(height: AppDesignSpacing.sm),
            ],
            AppButton(
              key: const Key('expense-save'),
              label: _editing ? ExpenseText.saveChanges : ExpenseText.save,
              expand: true,
              loading: _busy,
              onPressed: _save,
            ),
          ],
        ),
        // Not a lazy list: a field scrolled away and rebuilt would take the
        // keyboard back.
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ShiftAmountField(
                key: const Key('expense-amount'),
                label: ExpenseText.amount,
                controller: _amount,
                errorText: _amountError,
                autofocus: !_editing,
                help: _entry != null && _entry!.tax > Decimal.zero
                    ? 'Plus tax ${formatPKR(_entry!.tax)}'
                    : null,
              ),
              const SizedBox(height: AppDesignSpacing.md12),
              ..._categoryFields(state),
              ..._sourceFields(),
              ExpenseChoice(label: ExpenseText.date, chips: _dateChips()),
              AppTextField(
                key: const Key('expense-note'),
                label: ExpenseText.note,
                controller: _note,
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _dateChips() {
    final today = _cubit.today;
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final other = _date != today && _date != yesterday;
    return [
      AppCategoryChip(
        label: ExpenseText.today,
        selected: _date == today,
        onTap: () => setState(() => _date = today),
      ),
      AppCategoryChip(
        label: ExpenseText.yesterday,
        selected: _date == yesterday,
        onTap: () => setState(() => _date = yesterday),
      ),
      AppCategoryChip(
        key: const Key('expense-pick-date'),
        label: other
            ? expenseDay(ExpenseMath.day(_date))
            : ExpenseText.pickDate,
        selected: other,
        onTap: _pickDate,
      ),
    ];
  }

  List<Widget> _categoryFields(MobileExpensesState state) {
    if (_editing) {
      return [
        ExpenseChoice(
          label: ExpenseText.category,
          help: ExpenseText.notEditableCategory,
          chips: [AppStatusPill(label: state.categoryName(_entry!.categoryId))],
        ),
      ];
    }
    final top = state.topCategories;
    if (top.isEmpty) {
      return [
        ShiftNotice(
          _cubit.canManageCategories
              ? ExpenseText.noCategories
              : ExpenseText.askForCategories,
        ),
      ];
    }
    final children = state.childrenOf(_categoryId);
    return [
      ExpenseChoice(
        label: ExpenseText.category,
        error: _categoryError,
        chips: [
          for (final c in top)
            AppCategoryChip(
              key: Key('expense-category-${c.id}'),
              label: c.name,
              selected: c.id == _categoryId,
              onTap: () => setState(() {
                _categoryId = c.id;
                _subId = null;
                _categoryError = null;
              }),
            ),
        ],
      ),
      if (children.isNotEmpty)
        ExpenseChoice(
          label: ExpenseText.subcategory,
          chips: [
            for (final c in children)
              AppCategoryChip(
                key: Key('expense-category-${c.id}'),
                label: c.name,
                selected: c.id == _subId,
                onTap: () =>
                    setState(() => _subId = _subId == c.id ? null : c.id),
              ),
          ],
        ),
    ];
  }

  List<Widget> _sourceFields() {
    if (_sourceFixed) {
      return [
        ExpenseChoice(
          label: ExpenseText.paidFrom,
          help: _entry!.parts.isEmpty
              ? ExpenseText.sourceFixedUnpaid
              : ExpenseText.sourceFixedMixed,
          chips: [AppStatusPill(label: ExpenseText.source(_entry!.source))],
        ),
      ];
    }
    return [
      ExpenseChoice(
        label: ExpenseText.paidFrom,
        chips: [
          for (final s in PaymentSource.expenseSources)
            AppCategoryChip(
              key: Key('expense-source-${s.apiValue}'),
              label: s.label,
              selected: s.apiValue == _source,
              onTap: () => setState(() {
                _source = s.apiValue;
                _error = null;
              }),
            ),
        ],
      ),
      if (_picksDrawer && _drawers != null) _drawerFields(_drawers!),
    ];
  }

  Widget _drawerFields(List<ExpenseShift> drawers) {
    if (drawers.isEmpty) {
      return Column(
        key: const Key('expense-no-shift'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ShiftNotice(ExpenseText.noOpenShift),
          AppButton(
            key: const Key('expense-use-outside'),
            label: ExpenseText.useOutsideTill,
            variant: AppButtonVariant.secondary,
            expand: true,
            onPressed: () => setState(() {
              _source = PaymentSource.outsideTill.apiValue;
              _error = null;
            }),
          ),
          if (widget.onOpenShift != null) ...[
            const SizedBox(height: AppDesignSpacing.sm),
            AppButton(
              key: const Key('expense-open-shift'),
              label: ExpenseText.openShift,
              variant: AppButtonVariant.ghost,
              expand: true,
              onPressed: _openShift,
            ),
          ],
          const SizedBox(height: AppDesignSpacing.md12),
        ],
      );
    }
    return ExpenseChoice(
      label: ExpenseText.whichShift,
      chips: [
        for (final d in drawers)
          AppCategoryChip(
            key: Key('expense-shift-${d.id}'),
            label: d.label,
            selected: d.id == _shiftId,
            onTap: () => setState(() {
              _shiftId = d.id;
              _error = null;
            }),
          ),
      ],
    );
  }
}
