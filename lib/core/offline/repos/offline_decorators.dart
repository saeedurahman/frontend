import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:decimal/decimal.dart';
import 'package:frantend/core/error/error_handler.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/features/cash_register/data/datasources/cash_register_remote_datasource.dart';
import 'package:frantend/core/error/user_error_message.dart';
import 'package:frantend/core/offline/local_catalog.dart';
import 'package:frantend/core/offline/local_first_reads.dart';
import 'package:frantend/core/offline/local_history.dart';
import 'package:frantend/core/offline/offline_writer.dart';
import 'package:frantend/core/offline/pending_records.dart';
import 'package:frantend/core/offline/shift_adoption.dart';
import 'package:frantend/core/sync/outbox_op.dart';
import 'package:frantend/features/expenses/data/models/expense_list_item_model.dart';
import 'package:frantend/features/expenses/data/models/expense_payment_response_model.dart';
import 'package:frantend/features/expenses/data/models/paginated_expenses_model.dart';
import 'package:frantend/features/expenses/domain/pending_expenses.dart';
import 'package:frantend/features/returns/data/models/sale_return_payment_model.dart';
import 'package:frantend/features/returns/domain/pending_returns.dart';
import 'package:frantend/core/offline/repos/local_sale_mapper.dart';
import 'package:frantend/features/cash_register/data/models/shift_cash_movement.dart';
import 'package:frantend/features/cash_register/domain/pending_shift_source.dart';
import 'package:frantend/core/sync/sync_store.dart';
import 'package:frantend/core/utils/decimal_utils.dart';
import 'package:frantend/core/utils/logger.dart';
import 'package:frantend/features/cash_register/data/models/cash_register_model.dart';
import 'package:frantend/features/cash_register/data/models/register_shift_model.dart';
import 'package:frantend/features/cash_register/data/models/shift_summary_model.dart';
import 'package:frantend/features/cash_register/data/repositories/cash_register_repository_impl.dart';
import 'package:frantend/features/customers/data/models/customer_balance_model.dart';
import 'package:frantend/features/customers/data/models/customer_ledger_entry_model.dart';
import 'package:frantend/features/customers/domain/pending_ledger.dart';
import 'package:frantend/features/customers/data/models/customer_model.dart';
import 'package:frantend/features/customers/data/models/customer_payment_response_model.dart';
import 'package:frantend/features/customers/data/repositories/customers_repository_impl.dart';
import 'package:frantend/features/expenses/data/models/expense_category_model.dart';
import 'package:frantend/features/expenses/data/models/expense_model.dart';
import 'package:frantend/features/expenses/data/repositories/expenses_repository_impl.dart';
import 'package:frantend/features/returns/data/models/sale_return_response_model.dart';
import 'package:frantend/features/returns/data/repositories/returns_repository_impl.dart';
import 'package:frantend/features/inventory/data/models/stock_model.dart';
import 'package:frantend/features/inventory/data/repositories/inventory_repository_impl.dart';
import 'package:frantend/features/products/data/models/barcode_model.dart';
import 'package:frantend/features/products/data/models/brand_model.dart';
import 'package:frantend/features/products/data/models/category_model.dart';
import 'package:frantend/features/products/data/models/paginated_products_model.dart';
import 'package:frantend/features/products/data/models/product_model.dart';
import 'package:frantend/features/products/data/models/unit_model.dart';
import 'package:frantend/features/products/data/models/variation_model.dart';
import 'package:frantend/features/products/data/repositories/products_repository_impl.dart';
import 'package:frantend/features/sales/data/models/paginated_sales_model.dart';
import 'package:frantend/shared/widgets/sync/offline_aware.dart';
import 'package:frantend/features/sales/data/models/sale_list_item_model.dart';
import 'package:frantend/features/sales/data/models/sale_response_model.dart';
import 'package:frantend/features/sales/data/repositories/sales_repository_impl.dart';

// Management-screen repositories keep their remote reads; the *writes the
// counter needs* go through the same single path as the POS: local record +
// outbox op in one transaction.
//
// Reads that have a copy on the device fall back to it when the server
// cannot be reached (and skip the attempt while the probe says "offline"),
// so a screen never shows a connection error for data it already has.

/// A local write failed. Only a database problem can land here; whatever it
/// is, the text shown must not be transport-library output.
Failure _localWriteFailure(Object error) => CacheFailure(
      UserErrorMessage.clean(
        '$error',
        fallback: 'Could not be saved on this device.',
      ),
    );

class OfflineCustomersRepository extends CustomersRepositoryImpl
    implements PendingLedgerSource, DeviceLedgerSource {
  OfflineCustomersRepository({
    required super.remoteDataSource,
    required super.errorHandler,
    required OfflineWriter writer,
    required LocalCatalog catalog,
    bool Function()? isReachable,
    bool Function()? receivesEveryBranch,
  })  : _writer = writer,
        _catalog = catalog,
        _isReachable = isReachable,
        _receivesEveryBranch = receivesEveryBranch;

  final OfflineWriter _writer;
  final LocalCatalog _catalog;
  final bool Function()? _isReachable;
  final bool Function()? _receivesEveryBranch;

  @override
  Future<DeviceLedger?> deviceLedger(String customerId) => _catalog.deviceLedger(
        customerId,
        everyBranch: _receivesEveryBranch?.call() ?? false,
      );

  bool get _reachable => _isReachable?.call() ?? true;

  /// Server list when reachable, else the customers on this device. Either way
  /// the ones created here and not synced yet are in it.
  @override
  Future<Either<Failure, List<CustomerModel>>> getCustomers({
    String? search,
  }) async {
    // Read before asking the server: a customer sent in between is then in
    // the server's answer, so it is never missing from both.
    final mine = await _catalog.unsyncedCustomers(search: search);
    if (_reachable && !LocalFirstReads.enabled) {
      final remote = await super.getCustomers(search: search);
      if (remote.isRight() || !_isNetwork(remote)) {
        return remote.map((list) => _withMine(list, mine));
      }
    }
    return Right(_withMine(await _catalog.customers(search: search), mine));
  }

  /// [list] plus the customers in [mine] it lacks, each placed by name.
  static List<CustomerModel> _withMine(
    List<CustomerModel> list,
    List<CustomerModel> mine,
  ) {
    final known = {for (final c in list) c.id};
    final result = [...list];
    for (final c in mine) {
      if (known.contains(c.id)) continue;
      final name = c.name.toLowerCase();
      final at =
          result.indexWhere((o) => o.name.toLowerCase().compareTo(name) > 0);
      result.insert(at < 0 ? result.length : at, c);
    }
    return result;
  }

  @override
  Future<Either<Failure, CustomerModel>> getCustomer(String id) async {
    final local = await _catalog.customer(id);
    // Not on the server yet: only the device knows this customer.
    final localOnly =
        local != null && (await _catalog.unsyncedCustomerIds()).contains(id);
    if (LocalFirstReads.enabled && local != null) return Right(local);
    if (_reachable && !localOnly) {
      final remote = await super.getCustomer(id);
      if (remote.isRight() || !_isNetwork(remote) || local == null) {
        return remote;
      }
    }
    return local == null
        ? const Left(NetworkFailure(UserErrorMessage.offline))
        : Right(local);
  }

  @override
  Future<Either<Failure, CustomerBalanceModel>> getCustomerBalance(
    String customerId, {
    String? branchId,
  }) async {
    final known = await _catalog.customer(customerId) != null;
    final localOnly =
        known && (await _catalog.unsyncedCustomerIds()).contains(customerId);
    if (_reachable && !localOnly && !(LocalFirstReads.enabled && known)) {
      // What the server cannot know about yet (read first, as above).
      final waiting = _sum(
          await _catalog.pendingLedger(customerId, branchId: branchId));
      final remote = await super.getCustomerBalance(customerId, branchId: branchId);
      if (remote.isRight() || !_isNetwork(remote) || !known) {
        return remote.map((b) => _adjusted(b, waiting));
      }
    }
    if (!known) return const Left(NetworkFailure(UserErrorMessage.offline));
    final balance = await _catalog.customerBalance(customerId);
    final owed = balance < Decimal.zero ? -balance : Decimal.zero;
    final rawLimit = Decimal.tryParse(
      '${(await _catalog.customer(customerId))?.creditLimit ?? ''}',
    );
    // Same rule as the server: a limit of 0 is "no limit"; the room left is
    // limit + balance (an advance adds to it).
    final limit =
        rawLimit == null || rawLimit <= Decimal.zero ? null : rawLimit;
    final left = limit == null ? null : limit + balance;
    return Right(CustomerBalanceModel(
      customerId: customerId,
      balance: DecimalUtils.format(balance),
      balanceOwed: DecimalUtils.format(owed),
      creditLimit: rawLimit == null ? null : DecimalUtils.format(rawLimit),
      creditAvailable: left == null
          ? null
          : DecimalUtils.format(left < Decimal.zero ? Decimal.zero : left),
    ));
  }

  static bool _isNetwork(Either<Failure, Object?> result) =>
      result.fold((f) => f is NetworkFailure, (_) => false);

  static Decimal _sum(List<CustomerLedgerEntryModel> lines) => lines.fold(
        Decimal.zero,
        (total, l) => total + (Decimal.tryParse(l.amount) ?? Decimal.zero),
      );

  /// The server's balance with [waiting] (negative = owes more) on top.
  static CustomerBalanceModel _adjusted(
    CustomerBalanceModel b,
    Decimal waiting,
  ) {
    if (waiting == Decimal.zero) return b;
    final balance = (Decimal.tryParse(b.balance) ?? Decimal.zero) + waiting;
    final owed = balance < Decimal.zero ? -balance : Decimal.zero;
    final limit = Decimal.tryParse(b.creditLimit ?? '');
    var available = b.creditAvailable;
    if (available != null && limit != null) {
      final left = limit - owed;
      available = DecimalUtils.format(left < Decimal.zero ? Decimal.zero : left);
    }
    return b.copyWith(
      balance: DecimalUtils.format(balance),
      balanceOwed: b.balanceOwed == null ? null : DecimalUtils.format(owed),
      creditAvailable: available,
    );
  }

  @override
  Future<List<CustomerLedgerEntryModel>> pendingLedger(
    String customerId, {
    String? branchId,
  }) =>
      _catalog.pendingLedger(customerId, branchId: branchId);

  /// The server's account lines with this device's unsent ones on top, each
  /// with its running balance. A customer the server does not have yet is
  /// answered from the device alone.
  @override
  Future<Either<Failure, List<CustomerLedgerEntryModel>>> getCustomerLedger(
    String customerId, {
    String? branchId,
    int? skip,
    int? limit,
  }) async {
    final firstPage = (skip ?? 0) == 0;
    // Read before asking the server (a line sent in between is then in its
    // answer, and the duplicate is dropped below).
    final waiting = firstPage
        ? await _catalog.pendingLedger(customerId, branchId: branchId)
        : const <CustomerLedgerEntryModel>[];
    if ((await _catalog.unsyncedCustomerIds()).contains(customerId)) {
      return Right(_withRunning(waiting, Decimal.zero));
    }
    if (!_reachable) {
      return const Left(NetworkFailure(UserErrorMessage.offline));
    }
    final remote = await super.getCustomerLedger(
      customerId,
      branchId: branchId,
      skip: skip,
      limit: limit,
    );
    return remote.map((page) {
      if (waiting.isEmpty) return page;
      final ids = {for (final e in page) e.id};
      final sales = {
        for (final e in page)
          if (e.entryType == LedgerEntryType.sale) e.referenceId,
      };
      final missing = [
        for (final e in waiting)
          if (!ids.contains(e.id) &&
              !(e.entryType == LedgerEntryType.sale &&
                  sales.contains(e.referenceId)))
            e,
      ];
      // The server sends newest first, so the first line carries its balance.
      final base = page.isEmpty
          ? Decimal.zero
          : Decimal.tryParse(page.first.runningBalance ?? '');
      return [..._withRunning(missing, base), ...page];
    });
  }

  /// [lines] (oldest first) on top of [base], returned newest first.
  static List<CustomerLedgerEntryModel> _withRunning(
    List<CustomerLedgerEntryModel> lines,
    Decimal? base,
  ) {
    var running = base;
    final result = <CustomerLedgerEntryModel>[];
    for (final line in lines) {
      if (running != null) {
        running = running + (Decimal.tryParse(line.amount) ?? Decimal.zero);
      }
      result.add(line.copyWith(
        runningBalance: running == null ? null : DecimalUtils.format(running),
      ));
    }
    return result.reversed.toList();
  }

  /// An accepted change is also written into the device copy, so the POS
  /// customer picker shows it before the next pull.
  @override
  Future<Either<Failure, CustomerModel>> updateCustomer(
    String id,
    Map<String, dynamic> body,
  ) async {
    final result = await super.updateCustomer(id, body);
    await result.fold((_) async {}, (customer) async {
      try {
        await _catalog.rememberCustomer(customer);
      } catch (e) {
        AppLogger.warning('Local catalog write failed (${e.runtimeType})');
      }
    });
    return result;
  }

  @override
  Future<Either<Failure, CustomerModel>> createCustomer(
    Map<String, dynamic> body,
  ) async {
    try {
      final entity = await _writer.createCustomer(body);
      return Right(CustomerModel.fromJson(entity).copyWith(balance: '0.00'));
    } catch (e) {
      return Left(_localWriteFailure(e));
    }
  }

  @override
  Future<Either<Failure, CustomerPaymentResponseModel>> recordPayment(
    String customerId, {
    required Decimal amount,
    required String paymentSource,
    String? referenceNo,
    String? notes,
    String? registerShiftId,
    String? branchId,
  }) async {
    try {
      final ledgerId = await _writer.recordCustomerPayment(
        customerId: customerId,
        amount: amount,
        paymentSource: paymentSource,
        registerShiftId: registerShiftId,
        referenceNo: referenceNo,
        notes: notes,
        branchId: branchId,
      );
      return Right(CustomerPaymentResponseModel(
        ledgerEntryId: ledgerId,
        customerId: customerId,
        amount: DecimalUtils.format(amount),
        newBalance: DecimalUtils.format(await _catalog.customerBalance(customerId)),
      ));
    } catch (e) {
      return Left(_localWriteFailure(e));
    }
  }
}

class OfflineCashRegisterRepository extends CashRegisterRepositoryImpl
    implements PendingShiftSource, OwnShiftSource {
  OfflineCashRegisterRepository({
    required CashRegisterRemoteDataSource remoteDataSource,
    required ErrorHandler errorHandler,
    required OfflineWriter writer,
    required LocalCatalog catalog,
    required SyncStore store,
    required Future<String?> Function() userId,
    bool Function()? isReachable,
    ServerActiveShift? serverActiveShift,
  })  : _own = remoteDataSource,
        _errors = errorHandler,
        _writer = writer,
        _catalog = catalog,
        _store = store,
        _userId = userId,
        _isReachable = isReachable,
        _serverActiveShift = serverActiveShift,
        super(
          remoteDataSource: remoteDataSource,
          errorHandler: errorHandler,
        );

  final CashRegisterRemoteDataSource _own;
  final ErrorHandler _errors;
  final OfflineWriter _writer;
  final LocalCatalog _catalog;
  final SyncStore _store;
  final Future<String?> Function() _userId;
  final bool Function()? _isReachable;
  final ServerActiveShift? _serverActiveShift;

  static const _notOnDevice =
      'This shift is not saved on this device. Connect to the internet to open it.';

  @override
  Future<bool> hasUnsentWork(String shiftId) async {
    final row = await _store.shift(shiftId);
    if (row != null && row['sync_state'] != 'synced') return true;
    final ops = await _store.ops(statuses: OutboxStatus.unfinished);
    return ops.any((op) {
      // A refused cash entry or expense is reported, not waited for.
      if ((op.type == OpTypes.cashMovementCreate ||
              op.type == OpTypes.expenseCreate) &&
          op.status == OutboxStatus.rejected) {
        return false;
      }
      if (op.payload['register_shift_id'] == shiftId ||
          op.payload['shift_id'] == shiftId) {
        return true;
      }
      // An expense with no money source: the server books its cash on the
      // shift open at the time.
      return op.type == OpTypes.expenseCreate &&
          op.payload['payment_source'] == null &&
          row != null &&
          LocalCatalog.duringShift(row, op.payload['branch_id'], op.occurredAt);
    });
  }

  @override
  Future<List<RefusedMovement>> refusedMovements({String? shiftId}) async => [
        for (final op in await _store.ops(statuses: [OutboxStatus.rejected]))
          if (op.type == OpTypes.cashMovementCreate &&
              (shiftId == null || op.payload['shift_id'] == shiftId))
            RefusedMovement(
              cashIn: op.payload['tx_type'] == 'cash_in',
              amount: '${op.payload['amount']}',
              reason: op.errorMessage ?? '',
            ),
      ];

  @override
  Future<Either<Failure, List<RegisterShiftModel>>> ownClosedShifts({
    int limit = 10,
  }) async {
    final user = await _userId();
    if (user == null) return const Right([]);
    Future<Either<Failure, List<RegisterShiftModel>>> onDevice() async => Right(
          (await _catalog.shifts(status: 'closed', limit: 500))
              .where((s) => s.openedBy == user)
              .take(limit)
              .toList(),
        );
    if (_isReachable?.call() == false) return onDevice();
    try {
      final accepted = await _acceptedOps();
      final server = await _own.getMyClosedShifts(limit: limit);
      for (final own in server) {
        await _catalog.cacheServerShiftSummary(
          own.shift.id,
          own.summary,
          accepted,
        );
      }
      return Right(await _withUnsent(
        [for (final own in server) own.shift],
        (s) => s.status == 'closed' && s.openedBy == user,
      ));
    } catch (e) {
      final failure = _errors.mapExceptionToFailure(e);
      return failure is NetworkFailure || failure is ServerFailure
          ? onDevice()
          : Left(failure);
    }
  }

  Future<Set<String>> _acceptedOps() async => {
        for (final op in await _store.ops(statuses: [OutboxStatus.applied]))
          op.opId,
      };

  /// [list] (the server's) with what this device did and has not sent yet: a
  /// shift closed here is not "open" any more.
  Future<List<RegisterShiftModel>> _withUnsent(
    List<RegisterShiftModel> list,
    bool Function(RegisterShiftModel shift) wanted,
  ) async {
    final unsent = {
      for (final row in await _unsentShifts()) '${row['id']}': row,
    };
    if (unsent.isEmpty) return list;
    final known = {for (final s in list) s.id};
    final result = <RegisterShiftModel>[];
    for (final row in unsent.values) {
      if (known.contains('${row['id']}')) continue;
      final s = await _catalog.shiftModelWithTotals(row);
      if (wanted(s)) result.add(s);
    }
    for (final server in list) {
      final row = unsent[server.id];
      if (row == null) {
        result.add(server);
        continue;
      }
      final s = await _catalog.shiftModelWithTotals(
        row,
        register: server.register,
      );
      if (wanted(s)) result.add(s);
    }
    return result;
  }

  /// Shift history: the server's list when reachable (plus shifts only this
  /// device has), otherwise pulled + local shifts.
  @override
  Future<Either<Failure, List<RegisterShiftModel>>> getShifts({
    String? branchId,
    String? registerId,
    String? status,
    int skip = 0,
    int limit = 50,
  }) async {
    Future<Either<Failure, List<RegisterShiftModel>>> local() async => Right(
          await _catalog.shifts(
            branchId: branchId,
            registerId: registerId,
            status: status,
            skip: skip,
            limit: limit,
          ),
        );
    if (_isReachable?.call() == false) return local();
    final remote = await super.getShifts(
      branchId: branchId,
      registerId: registerId,
      status: status,
      skip: skip,
      limit: limit,
    );
    return remote.fold(
      (failure) => failure is NetworkFailure || failure is ServerFailure
          ? local()
          : Left(failure),
      (list) async {
        if (skip != 0) return Right(list);
        return Right(await _withUnsent(
          list,
          (s) =>
              (branchId == null || s.branchId == branchId) &&
              (registerId == null || s.cashRegisterId == registerId) &&
              (status == null || s.status == status),
        ));
      },
    );
  }

  Future<List<Map<String, Object?>>> _unsentShifts() async => [
        for (final row in await _store.shifts())
          if (row['sync_state'] != 'synced') row,
      ];

  /// The register's open shift. A shift opened or closed on this device is
  /// answered from the device until the server has heard about it.
  @override
  Future<Either<Failure, RegisterShiftModel?>> getActiveShift(
    String registerId,
  ) async {
    final rows = [
      for (final row in await _store.shifts())
        if (row['register_id'] == registerId) row,
    ];
    Map<String, Object?>? open;
    for (final row in rows) {
      if (row['status'] == 'open') {
        open = row;
        break;
      }
    }
    if (open != null && open['sync_state'] != 'synced') {
      return Right(_catalog.shiftModel(open));
    }
    final unsentClosed = {
      for (final row in rows)
        if (row['sync_state'] != 'synced' && row['status'] != 'open')
          '${row['id']}',
    };
    Either<Failure, RegisterShiftModel?> fromDevice(Failure failure) {
      if (open != null) return Right(_catalog.shiftModel(open));
      if (unsentClosed.isNotEmpty) return const Right(null);
      return Left(failure);
    }

    if (_isReachable?.call() == false) {
      return fromDevice(const NetworkFailure(UserErrorMessage.offline));
    }
    final remote = await super.getActiveShift(registerId);
    return remote.fold(
      (failure) => failure is NetworkFailure || failure is ServerFailure
          ? fromDevice(failure)
          : Left(failure),
      (shift) => Right(
        shift == null || unsentClosed.contains(shift.id) ? null : shift,
      ),
    );
  }

  @override
  Future<Either<Failure, RegisterShiftModel>> getShiftById(String shiftId) async {
    final row = await _store.shift(shiftId);
    final offline = _isReachable?.call() == false;
    if (row != null && (row['sync_state'] != 'synced' || offline)) {
      return Right(await _catalog.shiftModelWithTotals(row));
    }
    if (!offline) {
      final remote = await super.getShiftById(shiftId);
      if (remote.isRight()) return remote;
    }
    final pulled = await _catalog.shiftById(shiftId);
    if (pulled != null) return Right(pulled);
    return const Left(NetworkFailure(_notOnDevice));
  }

  @override
  Future<Either<Failure, List<CashRegisterModel>>> getRegisters({String? branchId}) async =>
      Right(await _catalog.registers(branchId: branchId));

  @override
  Future<Either<Failure, RegisterShiftModel?>> getMyActiveShift() async {
    final user = await _userId();
    if (user == null) return const Right(null);
    final row = await _store.openShiftFor(user);
    return Right(row == null ? null : _catalog.shiftModel(row));
  }

  @override
  Future<Either<Failure, RegisterShiftModel>> openShift(
    Map<String, dynamic> body,
  ) async {
    final user = await _userId();
    if (user != null) {
      // Already open (here, on another device, or seeded): carry on in it.
      final existing = await existingOpenShift(_store, user, _serverActiveShift);
      if (existing != null) return Right(_catalog.shiftModel(existing));
    }
    final registerId = '${body['cash_register_id']}';
    CashRegisterModel? register;
    for (final r in await _catalog.registers()) {
      if (r.id == registerId) register = r;
    }
    final row = await _writer.openShift(
      registerId: registerId,
      registerName: register?.name,
      branchId: register?.branchId,
      openingFloat: Decimal.tryParse('${body['opening_float'] ?? 0}') ?? Decimal.zero,
      notes: body['notes'] as String?,
    );
    return Right(_catalog.shiftModel(row, register: register));
  }

  @override
  Future<Either<Failure, ShiftSummaryModel>> getShiftSummary(String shiftId) async {
    final local = await _store.shift(shiftId);
    Failure? refused;
    // A shift the server has not heard of yet is answered from the device.
    final neverSent = local != null &&
        local['sync_state'] != 'synced' &&
        local['close_op_id'] == null;
    if (!neverSent && _isReachable?.call() != false) {
      final accepted = await _acceptedOps();
      final remote = await _serverSummary(shiftId, local);
      final server = remote.fold((failure) {
        refused = failure;
        return null;
      }, (summary) => summary);
      if (server != null) {
        await _catalog.cacheServerShiftSummary(shiftId, server, accepted);
        // The server's figures are the shift's figures. The device adds to
        // them only while something of the shift is still waiting to be sent.
        if (!await hasUnsentWork(shiftId)) return Right(server);
        return Right(await _catalog.shiftSummary(shiftId));
      }
    }
    if (local != null || await _catalog.hasServerShiftSummary(shiftId)) {
      return Right(await _catalog.shiftSummary(shiftId));
    }
    final pulled = await _catalog.pulledShiftSummary(shiftId);
    if (pulled != null) return Right(pulled);
    return Left(refused ?? const NetworkFailure(_notOnDevice));
  }

  /// The server's totals: the user's own shifts come with them from
  /// `my-active` / `my-closed`; anything else from the summary route.
  Future<Either<Failure, ShiftSummaryModel>> _serverSummary(
    String shiftId,
    Map<String, Object?>? local,
  ) async {
    final user = await _userId();
    final pulled = local == null
        ? await _store.entity('register_shift', shiftId)
        : null;
    final mine = user != null &&
        (local?['user_id'] ?? pulled?['opened_by'])?.toString() == user;
    if (mine) {
      try {
        if ((local?['status'] ?? pulled?['status']) == 'open') {
          final active = await _own.getMyActiveShiftSummary();
          if (active?.shift.id == shiftId) return Right(active!.summary);
        }
        for (final own in await _own.getMyClosedShifts()) {
          if (own.shift.id == shiftId) return Right(own.summary);
        }
      } catch (e) {
        return Left(_errors.mapExceptionToFailure(e));
      }
    }
    return super.getShiftSummary(shiftId);
  }

  @override
  Future<Either<Failure, ShiftSummaryModel>> closeShift(
    String shiftId, {
    required String actualCash,
    String? notes,
  }) async {
    final local = await _store.shift(shiftId);
    if (local == null) {
      // Somebody else's shift: this device has no drawer record for it, so
      // the server closes it (and says why when it will not).
      if (_isReachable?.call() == false) {
        return const Left(NetworkFailure(
          'Closing this shift needs an internet connection.',
        ));
      }
      final remote = await super.closeShift(
        shiftId,
        actualCash: actualCash,
        notes: notes,
      );
      await remote.fold(
        (_) async {},
        (s) => _catalog.cacheServerShiftSummary(shiftId, s, const {}),
      );
      return remote;
    }
    if (local['status'] != 'open') {
      return const Left(ValidationFailure('This shift is already closed.'));
    }
    try {
      await _writer.closeShift(
        shiftId: shiftId,
        actualCash: Decimal.parse(actualCash),
        notes: notes,
      );
      return Right(await _catalog.shiftSummary(shiftId));
    } catch (e) {
      return Left(_localWriteFailure(e));
    }
  }

  /// Saved on the device and sent with the rest, online or not.
  @override
  Future<Either<Failure, ShiftCashMovement>> addCashMovement(
    String shiftId, {
    required bool cashIn,
    required String amount,
    required String reason,
  }) async {
    final local = await _store.shift(shiftId);
    if (local != null && local['status'] != 'open') {
      return const Left(ValidationFailure('This shift is already closed.'));
    }
    try {
      final pulled = await _store.entity('register_shift', shiftId);
      return Right(await _writer.addCashMovement(
        shiftId: shiftId,
        cashIn: cashIn,
        amount: Decimal.parse(amount),
        reason: reason,
        openedAt: pulled?['opened_at']?.toString(),
      ));
    } catch (e) {
      return Left(_localWriteFailure(e));
    }
  }
}

class OfflineExpensesRepository extends ExpensesRepositoryImpl
    implements PendingExpensesSource {
  OfflineExpensesRepository({
    required super.remoteDataSource,
    required super.errorHandler,
    required OfflineWriter writer,
    SyncStore? store,
  })  : _writer = writer,
        _store = store;

  final OfflineWriter _writer;
  final SyncStore? _store;

  static const categoriesKey = 'expense_categories_cache';

  /// The expense form needs the categories to save anything. The last list
  /// the server sent is kept on the device and used when it cannot be
  /// reached, so an expense can be recorded offline.
  @override
  Future<Either<Failure, List<ExpenseCategoryModel>>> getCategories() async {
    final remote = await super.getCategories();
    final store = _store;
    if (store == null) return remote;
    return remote.fold((failure) async {
      if (failure is! NetworkFailure) return Left(failure);
      final raw = await store.meta(categoriesKey);
      if (raw == null) return Left(failure);
      try {
        return Right([
          for (final c in jsonDecode(raw) as List)
            ExpenseCategoryModel.fromJson(Map<String, dynamic>.from(c as Map)),
        ]);
      } catch (_) {
        return Left(failure);
      }
    }, (categories) async {
      await store.setMeta(
        categoriesKey,
        jsonEncode([for (final c in categories) c.toJson()]),
      );
      return Right(categories);
    });
  }

  @override
  Future<List<ExpenseListItemModel>> pendingExpenses({
    String? branchId,
    String? categoryId,
    String? supplierId,
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async {
    final store = _store;
    if (store == null) return const [];
    final from = dateFrom == null ? null : _day(dateFrom);
    final to = dateTo == null ? null : _day(dateTo);
    final result = <ExpenseListItemModel>[];
    for (final op in await store.ops(statuses: OutboxStatus.unfinished)) {
      if (op.type != OpTypes.expenseCreate) continue;
      final p = op.payload;
      final date = '${p['expense_date']}';
      if ((branchId != null && p['branch_id'] != branchId) ||
          (categoryId != null && p['expense_category_id'] != categoryId) ||
          (supplierId != null && p['supplier_id'] != supplierId) ||
          (from != null && date.compareTo(from) < 0) ||
          (to != null && date.compareTo(to) > 0)) {
        continue;
      }
      result.add(ExpenseListItemModel(
        id: PendingRecords.id(op.opId),
        branchId: '${p['branch_id']}',
        expenseCategoryId: '${p['expense_category_id']}',
        supplierId: p['supplier_id'] as String?,
        expenseNumber: op.needsAttention
            ? PendingRecords.needsAttention
            : PendingRecords.waiting,
        description: p['description'] as String?,
        expenseDate: date,
        amount: '${p['amount']}',
        taxAmount: '${p['tax_amount'] ?? '0'}',
        createdAt: op.occurredAt,
      ));
    }
    return result.reversed.toList();
  }

  static String _day(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// The server's page with this device's unsent expenses on top.
  @override
  Future<Either<Failure, PaginatedExpensesModel>> getExpenses({
    String? branchId,
    String? categoryId,
    String? supplierId,
    DateTime? dateFrom,
    DateTime? dateTo,
    int skip = 0,
    int limit = 50,
  }) async {
    final waiting = skip != 0
        ? const <ExpenseListItemModel>[]
        : await pendingExpenses(
            branchId: branchId,
            categoryId: categoryId,
            supplierId: supplierId,
            dateFrom: dateFrom,
            dateTo: dateTo,
          );
    final remote = await super.getExpenses(
      branchId: branchId,
      categoryId: categoryId,
      supplierId: supplierId,
      dateFrom: dateFrom,
      dateTo: dateTo,
      skip: skip,
      limit: limit,
    );
    return remote.map(
      (page) => waiting.isEmpty
          ? page
          : page.copyWith(
              total: page.total + waiting.length,
              items: [...waiting, ...page.items],
            ),
    );
  }

  static const _notSentYet = ValidationFailure(PendingRecords.cannotOpenYet);

  @override
  Future<Either<Failure, ExpenseModel>> getExpenseById(String id) async =>
      PendingRecords.isPendingId(id)
          ? const Left(_notSentYet)
          : await super.getExpenseById(id);

  @override
  Future<Either<Failure, void>> deleteExpense(String id) async =>
      PendingRecords.isPendingId(id)
          ? const Left(_notSentYet)
          : await super.deleteExpense(id);

  @override
  Future<Either<Failure, ExpensePaymentResponseModel>> addPayment(
    String expenseId,
    Map<String, dynamic> body,
  ) async =>
      PendingRecords.isPendingId(expenseId)
          ? const Left(_notSentYet)
          : await super.addPayment(expenseId, body);

  @override
  Future<Either<Failure, ExpenseModel>> createExpense(Map<String, dynamic> body) async {
    try {
      final opId = await _writer.createExpense(body);
      return Right(ExpenseModel(
        id: PendingRecords.id(opId),
        branchId: '${body['branch_id']}',
        expenseCategoryId: '${body['expense_category_id']}',
        supplierId: body['supplier_id'] as String?,
        expenseNumber: PendingRecords.waiting,
        description: body['description'] as String?,
        expenseDate: '${body['expense_date']}',
        amount: '${body['amount']}',
        taxAmount: '${body['tax_amount'] ?? '0'}',
      ));
    } catch (e) {
      return Left(_localWriteFailure(e));
    }
  }
}

class OfflineReturnsRepository extends ReturnsRepositoryImpl
    implements PendingReturnsSource {
  OfflineReturnsRepository({
    required super.remoteDataSource,
    required super.errorHandler,
    required OfflineWriter writer,
    SyncStore? store,
  })  : _writer = writer,
        _store = store;

  final OfflineWriter _writer;
  final SyncStore? _store;

  @override
  Future<List<SaleReturnResponseModel>> pendingReturns({String? branchId}) async {
    final store = _store;
    if (store == null) return const [];
    final result = <SaleReturnResponseModel>[];
    for (final op in await store.ops(statuses: OutboxStatus.unfinished)) {
      if (op.type != OpTypes.returnCreate) continue;
      final p = op.payload;
      if (branchId != null && p['branch_id'] != branchId) continue;
      final id = PendingRecords.id(op.opId);
      final refunds = p['refund_payments'] as List? ?? const [];
      result.add(SaleReturnResponseModel(
        id: id,
        businessId: '',
        branchId: '${p['branch_id']}',
        saleId: p['sale_id'] as String?,
        customerId: p['customer_id'] as String?,
        returnNumber: op.needsAttention
            ? PendingRecords.needsAttention
            : PendingRecords.waiting,
        returnedAt: op.occurredAt,
        reason: p['reason'] as String?,
        payments: [
          for (var i = 0; i < refunds.length; i++)
            SaleReturnPaymentModel(
              id: '$id:$i',
              businessId: '',
              saleReturnId: id,
              paymentMethod: '${(refunds[i] as Map)['payment_method']}',
              amount: '${(refunds[i] as Map)['amount']}',
              status: 'pending',
            ),
        ],
      ));
    }
    return result.reversed.toList();
  }

  /// The server's page with this device's unsent returns on top.
  @override
  Future<Either<Failure, List<SaleReturnResponseModel>>> getReturns({
    String? branchId,
    int skip = 0,
    int limit = 50,
  }) async {
    final waiting = skip != 0
        ? const <SaleReturnResponseModel>[]
        : await pendingReturns(branchId: branchId);
    final remote =
        await super.getReturns(branchId: branchId, skip: skip, limit: limit);
    return remote.map((page) => [...waiting, ...page]);
  }

  @override
  Future<Either<Failure, SaleReturnResponseModel>> getReturnById(
    String id,
  ) async =>
      PendingRecords.isPendingId(id)
          ? const Left(ValidationFailure(PendingRecords.cannotOpenYet))
          : await super.getReturnById(id);

  @override
  Future<Either<Failure, SaleReturnResponseModel>> createReturn(
    Map<String, dynamic> body,
  ) async {
    try {
      final id = await _writer.createReturn(body);
      return Right(SaleReturnResponseModel(
        id: id,
        businessId: '',
        branchId: '${body['branch_id']}',
        saleId: body['sale_id'] as String?,
        customerId: body['customer_id'] as String?,
        returnNumber: 'Pending sync',
        reason: body['reason'] as String?,
      ));
    } catch (e) {
      return Left(_localWriteFailure(e));
    }
  }
}

class OfflineSalesRepository extends SalesRepositoryImpl {
  OfflineSalesRepository({
    required super.remoteDataSource,
    required super.errorHandler,
    required OfflineWriter writer,
    required SyncStore store,
    bool Function()? isReachable,
  })  : _writer = writer,
        _store = store,
        _history = LocalHistory(store),
        _isReachable = isReachable;

  final LocalHistory _history;

  /// Online: the server's page plus this device's unsent sales (so a sale
  /// never vanishes between "saved" and "synced"). Offline (or the server
  /// not answering): pulled recent sales merged with the local ones.
  @override
  Future<Either<Failure, PaginatedSalesModel>> getSales({
    String? branchId,
    String? customerId,
    String? status,
    String? saleType,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? search,
    int skip = 0,
    int limit = 50,
  }) async {
    Future<Either<Failure, PaginatedSalesModel>> local() async => Right(
          await _withVoids(
            await _history.sales(
              branchId: branchId,
              customerId: customerId,
              status: status,
              saleType: saleType,
              dateFrom: dateFrom,
              dateTo: dateTo,
              search: search,
              skip: skip,
              limit: limit,
            ),
            status,
          ),
        );
    if (_isReachable?.call() == false) return local();
    // Mobile: the pulled history answers whatever it fully covers.
    if (LocalFirstReads.enabled &&
        LocalFirstReads.coversSalesFrom(dateFrom)) {
      return local();
    }
    final remote = await super.getSales(
      branchId: branchId,
      customerId: customerId,
      status: status,
      saleType: saleType,
      dateFrom: dateFrom,
      dateTo: dateTo,
      search: search,
      skip: skip,
      limit: limit,
    );
    return remote.fold(
      (failure) => failure is NetworkFailure || failure is ServerFailure
          ? local()
          : Left(failure),
      (serverPage) async {
        final voided = await _withVoids(serverPage, status);
        final page = voided.copyWith(items: await _named(voided.items));
        final remoteIds = {for (final i in serverPage.items) i.id};
        for (final i in page.items) {
          SaleSyncBadges.set(i.id, SaleSyncBadge.none);
        }
        if (skip != 0 || status != null || (search ?? '').isNotEmpty) {
          return Right(page);
        }
        final pending = [
          for (final p in await _history.pendingOnly(
            branchId: branchId,
            customerId: customerId,
          ))
            if (!remoteIds.contains(p.id)) p,
        ];
        if (pending.isEmpty) return Right(page);
        return Right(page.copyWith(
          total: page.total + pending.length,
          items: [...pending, ...page.items],
        ));
      },
    );
  }

  final OfflineWriter _writer;
  final SyncStore _store;
  final bool Function()? _isReachable;

  /// Sales voided here whose void is still on its way to the server.
  Future<Set<String>> _voiding() async => {
        for (final op in await _store.ops(
          statuses: const [OutboxStatus.pending, OutboxStatus.sending],
        ))
          if (op.type == OpTypes.saleVoid) '${op.payload['sale_id']}',
      };

  Future<PaginatedSalesModel> _withVoids(
    PaginatedSalesModel page,
    String? status,
  ) async {
    final voiding = await _voiding();
    if (!page.items.any((s) => voiding.contains(s.id))) return page;
    return page.copyWith(
      items: [
        for (final sale in page.items)
          if (!voiding.contains(sale.id))
            sale
          else if (status == null || status == 'voided')
            sale.copyWith(status: 'voided'),
      ],
    );
  }

  @override
  Future<Either<Failure, SaleResponseModel>> getSaleById(String id) async {
    final voiding = (await _voiding()).contains(id);
    final result = await _readSale(id);
    return result.map(
      (sale) => voiding ? sale.copyWith(saleStatus: 'voided') : sale,
    );
  }

  /// The server's list carries no product names: the pulled summaries have
  /// them, so no sale has to be fetched for the list.
  Future<List<SaleListItemModel>> _named(List<SaleListItemModel> items) async =>
      [
        for (final item in items)
          item.productNames.isNotEmpty
              ? item
              : item.copyWith(productNames: await _history.namesFor(item.id)),
      ];

  /// A sale made on this device is shown from the local record until the
  /// server has it (and again if the server cannot be reached; while the
  /// probe says "offline" the server is not even asked, so a reprint opens
  /// at once).
  Future<Either<Failure, SaleResponseModel>> _readSale(String id) async {
    final local = await _store.sale(id);
    if (local != null &&
        (local['sync_state'] != 'synced' || _isReachable?.call() == false)) {
      return Right(LocalSaleMapper.toResponse(await _history.named(local)));
    }
    // Not made here: a pulled summary answers while the server is out of
    // reach (no lines; the screen says full details need internet).
    if (local == null && _isReachable?.call() == false) {
      final summary = await _store.entity('sale_summary', id);
      if (summary != null) return Right(LocalSaleMapper.fromSummary(summary));
    }
    final remote = await super.getSaleById(id);
    if (remote.isRight()) return remote;
    if (local != null) {
      return Right(LocalSaleMapper.toResponse(await _history.named(local)));
    }
    final summary = await _store.entity('sale_summary', id);
    if (summary != null) return Right(LocalSaleMapper.fromSummary(summary));
    return remote;
  }

  /// Void is only for sales the server already has; it is queued and applied
  /// on the next sync (the sale's shift must still be open, per the server).
  @override
  Future<Either<Failure, SaleResponseModel>> voidSale(String id) async {
    if (!await _writer.canVoid(id)) {
      return const Left(ValidationFailure(
        "This sale hasn't reached the server yet, so it can't be voided. "
        'Wait for it to sync, then void it.',
      ));
    }
    try {
      await _writer.voidSale(id);
      final current = await getSaleById(id);
      return current.map((s) => s.copyWith(saleStatus: 'voided'));
    } catch (e) {
      return Left(_localWriteFailure(e));
    }
  }
}

/// Products: **reading** works offline (list, detail, categories come from
/// the pulled catalog); editing stays online-only and says so plainly.
///
/// Every change the server accepts is written into the local catalog at once
/// (the POS grid, pickers and offline reads use that copy) and a pull is
/// requested to confirm it, so no screen has to wait for the next scheduled
/// pull to see what was just saved.
class OfflineProductsRepository extends ProductsRepositoryImpl {
  OfflineProductsRepository({
    required super.remoteDataSource,
    required super.localDataSource,
    required super.connectivityProbe,
    required super.errorHandler,
    required LocalCatalog catalog,
    bool Function()? isReachable,
    void Function()? afterWrite,
  })  : _catalog = catalog,
        _isReachable = isReachable,
        _afterWrite = afterWrite;

  final LocalCatalog _catalog;
  final bool Function()? _isReachable;

  /// Asks the sync engine for a pull (the server stays the source of truth).
  final void Function()? _afterWrite;

  bool get _offline => _isReachable?.call() == false;

  static bool _network(Failure f) => f is NetworkFailure || f is ServerFailure;

  /// Runs [write] after a successful server change. A failure here must never
  /// turn the server's success into an error on screen, so it is only logged.
  Future<void> _remember(Future<void> Function() write) async {
    try {
      await write();
    } catch (e) {
      AppLogger.warning('Local catalog write failed (${e.runtimeType})');
    }
    try {
      _afterWrite?.call();
    } catch (_) {}
  }

  Future<Either<Failure, T>> _after<T>(
    Either<Failure, T> result,
    Future<void> Function(T value) write,
  ) async {
    await result.fold((_) async {}, (value) => _remember(() => write(value)));
    return result;
  }

  @override
  Future<Either<Failure, PaginatedProductsModel>> getProducts({
    String? categoryId,
    String? brandId,
    bool? isActive,
    String? search,
    bool? needsAttention,
    int skip = 0,
    int limit = 50,
  }) async {
    Future<Either<Failure, PaginatedProductsModel>> local() async => Right(
          await _catalog.products(
            needsAttention: needsAttention == true,
            search: search,
            categoryId: categoryId,
            activeOnly: isActive ?? false,
            skip: skip,
            limit: limit,
          ),
        );
    if (_offline || LocalFirstReads.enabled) return local();
    final remote = await super.getProducts(
      categoryId: categoryId,
      brandId: brandId,
      isActive: isActive,
      search: search,
      needsAttention: needsAttention,
      skip: skip,
      limit: limit,
    );
    return remote.fold((f) => _network(f) ? local() : Left(f), (_) => remote);
  }

  @override
  Future<Either<Failure, ProductModel>> getProductById(String id) async {
    Future<Either<Failure, ProductModel>> local(Failure original) async {
      final p = await _catalog.product(id);
      return p == null
          ? const Left(NetworkFailure(UserErrorMessage.offline))
          : Right(p);
    }

    if (_offline) return local(const NetworkFailure());
    if (LocalFirstReads.enabled) {
      final p = await _catalog.product(id);
      if (p != null) return Right(p);
    }
    final remote = await super.getProductById(id);
    return remote.fold((f) => _network(f) ? local(f) : Left(f), (_) => remote);
  }

  @override
  Future<Either<Failure, List<CategoryModel>>> getCategories({String? parentId}) async {
    Future<Either<Failure, List<CategoryModel>>> local() async =>
        Right(await _catalog.categories(parentId: parentId));
    if (_offline || LocalFirstReads.enabled) return local();
    final remote = await super.getCategories(parentId: parentId);
    return remote.fold((f) => _network(f) ? local() : Left(f), (_) => remote);
  }

  /// Nothing is queued: say so, so nobody thinks the product was saved.
  @override
  Future<Either<Failure, ProductModel>> createProduct(Map<String, dynamic> body) async {
    if (_offline) return const Left(NetworkFailure(OfflineMessages.editingNeedsInternet));
    final result = await super.createProduct(body);
    return _after(
      result.fold(
        (f) => f is NetworkFailure
            ? const Left<Failure, ProductModel>(
                NetworkFailure(OfflineMessages.editingNeedsInternet))
            : Left<Failure, ProductModel>(f),
        (_) => result,
      ),
      _catalog.rememberProduct,
    );
  }

  @override
  Future<Either<Failure, ProductModel>> updateProduct(
    String id,
    Map<String, dynamic> body,
  ) async =>
      _after(await super.updateProduct(id, body), _catalog.rememberProduct);

  @override
  Future<Either<Failure, void>> deleteProduct(String id) async =>
      _after(await super.deleteProduct(id), (_) => _catalog.forgetProduct(id));

  @override
  Future<Either<Failure, VariationModel>> addVariation(
    String productId,
    Map<String, dynamic> body,
  ) async =>
      _after(
        await super.addVariation(productId, body),
        (v) => _catalog.rememberVariation(v, productId),
      );

  @override
  Future<Either<Failure, VariationModel>> updateVariation(
    String productId,
    String variationId,
    Map<String, dynamic> body,
  ) async =>
      _after(
        await super.updateVariation(productId, variationId, body),
        (v) => _catalog.rememberVariation(v, productId),
      );

  @override
  Future<Either<Failure, BarcodeModel>> addBarcode(
    String productId,
    Map<String, dynamic> body,
  ) async =>
      _after(await super.addBarcode(productId, body), _catalog.rememberBarcode);

  @override
  Future<Either<Failure, CategoryModel>> createCategory(Map<String, dynamic> body) async =>
      _after(await super.createCategory(body), _catalog.rememberCategory);

  @override
  Future<Either<Failure, void>> deleteCategory(String id) async =>
      _after(await super.deleteCategory(id), (_) => _catalog.forgetCategory(id));

  @override
  Future<Either<Failure, BrandModel>> createBrand(Map<String, dynamic> body) async =>
      _after(await super.createBrand(body), _catalog.rememberBrand);

  @override
  Future<Either<Failure, void>> deleteBrand(String id) async =>
      _after(await super.deleteBrand(id), (_) => _catalog.forgetBrand(id));

  @override
  Future<Either<Failure, UnitModel>> createUnit(Map<String, dynamic> body) async =>
      _after(await super.createUnit(body), _catalog.rememberUnit);
}

/// Inventory: stock levels read from the pulled stock offline; adjustments
/// and movement history need the server.
class OfflineInventoryRepository extends InventoryRepositoryImpl {
  OfflineInventoryRepository({
    required super.remoteDataSource,
    required super.errorHandler,
    required LocalCatalog catalog,
    bool Function()? isReachable,
  })  : _catalog = catalog,
        _isReachable = isReachable;

  final LocalCatalog _catalog;
  final bool Function()? _isReachable;

  bool get _offline => _isReachable?.call() == false;

  static bool _network(Failure f) => f is NetworkFailure || f is ServerFailure;

  @override
  Future<Either<Failure, StockBalanceModel>> getStockBalance({
    required String branchId,
    required String productId,
    String? variationId,
  }) async {
    Future<Either<Failure, StockBalanceModel>> local() async {
      final qty = await _catalog.availableStock(branchId, productId, variationId: variationId);
      if (qty == null) return const Left(NetworkFailure(UserErrorMessage.offline));
      return Right(StockBalanceModel(
        productId: productId,
        variationId: variationId,
        branchId: branchId,
        currentQty: qty.toString(),
      ));
    }

    if (_offline) return local();
    final remote = await super.getStockBalance(
      branchId: branchId,
      productId: productId,
      variationId: variationId,
    );
    return remote.fold((f) => _network(f) ? local() : Left(f), (_) => remote);
  }

  @override
  Future<Either<Failure, List<StockBalanceModel>>> getStockBalances({
    required String branchId,
    List<String>? productIds,
  }) async {
    Future<Either<Failure, List<StockBalanceModel>>> local() async =>
        Right(await _catalog.stockBalances(branchId, productIds: productIds));
    if (_offline) return local();
    final remote = await super.getStockBalances(branchId: branchId, productIds: productIds);
    return remote.fold((f) => _network(f) ? local() : Left(f), (_) => remote);
  }
}
