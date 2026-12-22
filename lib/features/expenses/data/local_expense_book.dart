import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:frantend/core/constants/api_constants.dart';
import 'package:frantend/core/error/error_handler.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/offline/offline_writer.dart';
import 'package:frantend/core/sync/outbox_op.dart';
import 'package:frantend/core/sync/sync_config.dart';
import 'package:frantend/core/sync/sync_store.dart';
import 'package:frantend/core/utils/decimal_utils.dart';
import 'package:frantend/features/cash_register/domain/repositories/cash_register_repository.dart';
import 'package:frantend/features/expenses/domain/expense_book.dart';
import 'package:frantend/features/expenses/domain/expense_text.dart';

/// [ExpenseBook] over the sync database. New expenses go through the outbox;
/// edits, deletes and categories are sent at once and the server's answer is
/// written to the same database the screens read.
class LocalExpenseBook implements ExpenseBook {
  LocalExpenseBook({
    required SyncStore store,
    required OfflineWriter writer,
    required Dio dio,
    required ErrorHandler errorHandler,
    required CashRegisterRepository shifts,
    required void Function() requestSync,
  })  : _store = store,
        _writer = writer,
        _dio = dio,
        _errorHandler = errorHandler,
        _shifts = shifts,
        _requestSync = requestSync;

  final SyncStore _store;
  final OfflineWriter _writer;
  final Dio _dio;
  final ErrorHandler _errorHandler;
  final CashRegisterRepository _shifts;
  final void Function() _requestSync;

  @override
  int get historyDays => 30;

  @override
  void refresh() => _requestSync();

  @override
  Future<List<ExpenseEntry>> expenses({
    required String? branchId,
    required String from,
    required String to,
  }) async {
    final waiting = {
      for (final op in await _store.ops(statuses: OutboxStatus.unfinished))
        if (op.type == OpTypes.expenseCreate && op.entityId != null)
          op.entityId!: op,
    };
    // search_text starts with the date, so it filters and orders the list.
    final rows = await _store.entities(
      'expense',
      where: 'substr(search_text, 1, 10) BETWEEN ? AND ?'
          '${branchId == null ? '' : ' AND branch_id = ?'}',
      args: [from, to, ?branchId],
      orderBy: 'search_text DESC',
    );
    return [
      for (final row in rows) _entry(row, waiting['${row['id']}']),
    ];
  }

  ExpenseEntry _entry(Map<String, dynamic> row, OutboxOp? op) {
    if (op == null) return ExpenseEntry.fromRow(row);
    final refused = op.needsAttention;
    return ExpenseEntry.fromRow(
      row,
      sync: refused ? ExpenseSync.refused : ExpenseSync.waiting,
      problem: refused
          ? SyncErrorText.explain(op.errorCode, op.errorMessage, op.type)
          : null,
      opId: op.opId,
    );
  }

  @override
  Future<List<ExpenseCategoryEntry>> categories() async => [
        for (final row in await _store.entities('expense_category'))
          ExpenseCategoryEntry.fromRow(row),
      ];

  @override
  Future<List<ExpenseShift>> openShifts({
    required String branchId,
    required String userId,
    required bool others,
  }) async {
    bool here(String? branch) => branch == null || branch == branchId;
    final result = <ExpenseShift>[];
    final mine = (await _shifts.getMyActiveShift()).fold((_) => null, (s) => s);
    if (mine != null && here(mine.branchId)) {
      result.add(ExpenseShift(
        id: mine.id,
        label: ExpenseText.myShift(mine.register?.name),
        mine: true,
      ));
    }
    if (!others) return result;
    final open = (await _shifts.getShifts(branchId: branchId, status: 'open'))
        .fold((_) => const [], (list) => list);
    for (final shift in open) {
      if (shift.id == mine?.id || shift.openedBy == userId) continue;
      result.add(ExpenseShift(
        id: shift.id,
        label: ExpenseText.theirShift(shift.openedByName, shift.register?.name),
        mine: false,
      ));
    }
    return result;
  }

  @override
  Future<Either<Failure, void>> add(NewExpense expense) async {
    final note = expense.note?.trim();
    try {
      await _writer.createExpense({
        'branch_id': expense.branchId,
        'expense_category_id': expense.categoryId,
        'expense_date': ExpenseMath.day(expense.date),
        'amount': DecimalUtils.format(expense.amount),
        'tax_amount': '0.00',
        if (note != null && note.isNotEmpty) 'description': note,
        'payment_source': expense.source,
        'shift_id': ?expense.shiftId,
        'payments': <Map<String, dynamic>>[],
      });
      return const Right(null);
    } on NoOpenShiftException {
      return const Left(
        ValidationFailure(ExpenseText.noOpenShift, {}, 'no_open_shift'),
      );
    } catch (e) {
      return const Left(CacheFailure(ExpenseText.notSaved));
    }
  }

  Future<Either<Failure, void>> _online(Future<void> Function() send) async {
    try {
      await send();
      _requestSync();
      return const Right(null);
    } catch (e) {
      return Left(_errorHandler.mapExceptionToFailure(e));
    }
  }

  Future<void> _keep(String entity, Map<String, dynamic>? answer) async {
    final id = answer?['id']?.toString();
    if (id == null) return;
    await _store.transaction(() async {
      final row = await _store.entity(entity, id) ?? const {};
      await _store.putFromServer(
        entity,
        id,
        {...row, ...answer!}..remove(SyncStore.localRowKey),
      );
    });
  }

  @override
  Future<Either<Failure, void>> update(String id, ExpenseChange change) =>
      _online(() async {
        final response = await _dio.put<Map<String, dynamic>>(
          ApiConstants.expenseById(id),
          data: {
            if (change.amount != null)
              'amount': DecimalUtils.format(change.amount!),
            if (change.date != null)
              'expense_date': ExpenseMath.day(change.date!),
            'description': ?change.note,
            'payment_source': ?change.source,
            'shift_id': ?change.shiftId,
          },
        );
        await _keep('expense', response.data);
      });

  @override
  Future<Either<Failure, void>> delete(String id, {String? shiftId}) =>
      _online(() async {
        await _dio.delete<dynamic>(
          ApiConstants.expenseById(id),
          queryParameters: shiftId == null ? null : {'shift_id': shiftId},
        );
        await _store.transaction(
          () => _store.removeFromServer('expense', id),
        );
      });

  @override
  Future<void> discard(ExpenseEntry entry) async {
    final opId = entry.opId;
    if (opId == null) return;
    await _store.transaction(
      () => _store.discardOp(opId, reason: 'removed from Expenses'),
    );
  }

  @override
  Future<Either<Failure, void>> addCategory(String name, {String? parentId}) =>
      _online(() async {
        final response = await _dio.post<Map<String, dynamic>>(
          ApiConstants.expenseCategories,
          data: {'name': name.trim(), 'parent_id': ?parentId},
        );
        await _keep('expense_category', _flat(response.data));
      });

  @override
  Future<Either<Failure, void>> renameCategory(String id, String name) =>
      _changeCategory(id, {'name': name.trim()});

  @override
  Future<Either<Failure, void>> setCategoryActive(String id, bool active) =>
      _changeCategory(id, {'is_active': active});

  Future<Either<Failure, void>> _changeCategory(
    String id,
    Map<String, dynamic> body,
  ) =>
      _online(() async {
        final response = await _dio.put<Map<String, dynamic>>(
          ApiConstants.expenseCategoryById(id),
          data: body,
        );
        await _keep('expense_category', _flat(response.data));
      });

  /// A category as it is stored: without the tree the API nests under it.
  static Map<String, dynamic>? _flat(Map<String, dynamic>? data) =>
      data == null ? null : ({...data}..remove('children'));
}
