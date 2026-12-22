import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/data_changes/auto_refresh.dart';
import 'package:frantend/core/data_changes/data_change_bus.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/features/expenses/domain/expense_book.dart';
import 'package:frantend/features/expenses/domain/expense_text.dart';

enum ExpenseRange { today, week, month, custom }

class MobileExpensesState {
  const MobileExpensesState({
    this.loading = true,
    this.error,
    this.range = ExpenseRange.month,
    required this.from,
    required this.to,
    this.categoryId,
    this.source,
    this.entries = const [],
    this.categories = const [],
    required this.totals,
  });

  final bool loading;
  final String? error;
  final ExpenseRange range;
  final DateTime from;
  final DateTime to;

  /// Filters; null shows everything. A parent category includes its children.
  final String? categoryId;
  final String? source;
  final List<ExpenseEntry> entries;
  final List<ExpenseCategoryEntry> categories;
  final ExpenseTotals totals;

  ExpenseCategoryEntry? category(String? id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// "Utilities › Electricity".
  String categoryName(String? id) {
    final found = category(id);
    if (found == null) return ExpenseText.category;
    final parent = category(found.parentId);
    return parent == null ? found.name : '${parent.name} › ${found.name}';
  }

  /// The choices when recording: visible categories without a parent.
  List<ExpenseCategoryEntry> get topCategories => [
        for (final c in categories)
          if (c.active && category(c.parentId) == null) c,
      ];

  List<ExpenseCategoryEntry> childrenOf(String? id) => [
        for (final c in categories)
          if (c.active && id != null && c.parentId == id) c,
      ];
}

class MobileExpensesCubit extends Cubit<MobileExpensesState>
    with AutoRefresh<MobileExpensesState> {
  MobileExpensesCubit({
    required this.book,
    required this.access,
    required this.userId,
    required this.branchId,
    DateTime Function()? clock,
    DataChangeBus? dataChanges,
  })  : _clock = clock ?? DateTime.now,
        super(_initial((clock ?? DateTime.now)())) {
    watchData(
      const {DataTopic.expenses, DataTopic.expenseCategories},
      () => load(quiet: true),
      bus: dataChanges,
    );
  }

  static MobileExpensesState _initial(DateTime now) => MobileExpensesState(
        from: DateTime(now.year, now.month),
        to: DateTime(now.year, now.month, now.day),
        totals: ExpenseMath.totals(const []),
      );

  final ExpenseBook book;
  final UserAccess access;
  final String userId;
  final String? branchId;
  final DateTime Function() _clock;

  // Permissions: keys only, never role names (UserAccess knows the owner).
  bool get canView => access.can(Perm.expensesView);
  bool get canAdd => access.can(Perm.expensesCreate);
  bool get canEdit => access.can(Perm.expensesUpdate);
  bool get canDelete => access.can(Perm.expensesDelete);
  bool get canManageCategories => access.can(Perm.expensesCategoriesManage);
  bool get canPickOtherShift => access.can(Perm.shiftsManage);

  DateTime get today {
    final now = _clock();
    return DateTime(now.year, now.month, now.day);
  }

  /// The range starts before what the phone is sent.
  bool get beyondHistory =>
      state.from.isBefore(today.subtract(Duration(days: book.historyDays)));

  ExpenseRange _range = ExpenseRange.month;
  DateTime? _customFrom;
  DateTime? _customTo;
  String? _categoryId;
  String? _source;

  (DateTime, DateTime) get _dates => switch (_range) {
        ExpenseRange.today => (today, today),
        ExpenseRange.week => (
            DateTime(today.year, today.month, today.day - 6),
            today,
          ),
        ExpenseRange.month => (DateTime(today.year, today.month), today),
        ExpenseRange.custom => (_customFrom ?? today, _customTo ?? today),
      };

  Future<void> load({bool quiet = false}) async {
    final read = beginRead();
    final (from, to) = _dates;
    try {
      final categories = await book.categories();
      final all = await book.expenses(
        branchId: branchId,
        from: ExpenseMath.day(from),
        to: ExpenseMath.day(to),
      );
      if (isStale(read)) return;
      final wanted = {
        ?_categoryId,
        for (final c in categories)
          if (_categoryId != null && c.parentId == _categoryId) c.id,
      };
      final entries = [
        for (final e in all)
          if ((_categoryId == null || wanted.contains(e.categoryId)) &&
              (_source == null || e.parts.any((p) => p.source == _source)))
            e,
      ];
      emit(MobileExpensesState(
        loading: false,
        range: _range,
        from: from,
        to: to,
        categoryId: _categoryId,
        source: _source,
        entries: entries,
        categories: categories,
        totals: ExpenseMath.totals(entries),
      ));
    } catch (_) {
      if (isStale(read)) return;
      emit(MobileExpensesState(
        loading: false,
        error: 'Expenses could not be read on this phone.',
        range: _range,
        from: from,
        to: to,
        totals: ExpenseMath.totals(const []),
      ));
    }
  }

  /// Pull to refresh: re-reads the phone and asks for the server's changes.
  Future<void> refresh() {
    book.refresh();
    return load(quiet: true);
  }

  Future<void> setRange(ExpenseRange range, {DateTime? from, DateTime? to}) {
    _range = range;
    if (range == ExpenseRange.custom) {
      _customFrom = from ?? _customFrom;
      _customTo = to ?? _customTo;
    }
    return load(quiet: true);
  }

  Future<void> setCategory(String? id) {
    _categoryId = id;
    return load(quiet: true);
  }

  Future<void> setSource(String? source) {
    _source = source;
    return load(quiet: true);
  }

  Future<List<ExpenseShift>> drawers() async {
    final branch = branchId;
    if (branch == null) return const [];
    return book.openShifts(
      branchId: branch,
      userId: userId,
      others: canPickOtherShift,
    );
  }

  /// The correction needs a drawer, and the user may name someone else's.
  bool needsDrawerChoice(Failure failure) =>
      failure.code == 'open_shift_required_to_reverse' && canPickOtherShift;

  Future<Either<Failure, void>> _after(
    Future<Either<Failure, void>> action,
  ) async {
    final result = await action;
    if (result.isRight()) await load(quiet: true);
    return result;
  }

  Future<Either<Failure, void>> add(NewExpense expense) => canAdd
      ? _after(book.add(expense))
      : Future.value(const Left(PermissionDeniedFailure()));

  Future<Either<Failure, void>> update(String id, ExpenseChange change) =>
      canEdit
          ? _after(book.update(id, change))
          : Future.value(const Left(PermissionDeniedFailure()));

  Future<Either<Failure, void>> delete(String id, {String? shiftId}) =>
      canDelete
          ? _after(book.delete(id, shiftId: shiftId))
          : Future.value(const Left(PermissionDeniedFailure()));

  Future<void> discard(ExpenseEntry entry) async {
    await book.discard(entry);
    await load(quiet: true);
  }

  Future<Either<Failure, void>> saveCategory({
    String? id,
    required String name,
    String? parentId,
  }) {
    if (!canManageCategories) {
      return Future.value(const Left(PermissionDeniedFailure()));
    }
    return _after(
      id == null
          ? book.addCategory(name, parentId: parentId)
          : book.renameCategory(id, name),
    );
  }

  Future<Either<Failure, void>> setCategoryActive(String id, bool active) =>
      canManageCategories
          ? _after(book.setCategoryActive(id, active))
          : Future.value(const Left(PermissionDeniedFailure()));
}
