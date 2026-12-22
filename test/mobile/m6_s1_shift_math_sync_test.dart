// M6-1: the cash drawer maths, offline open/close through the outbox, and
// no double counting between the server's figures and the device's.

import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/error/error_handler.dart';
import 'package:frantend/core/offline/repos/offline_decorators.dart';
import 'package:frantend/core/sync/outbox_op.dart';
import 'package:frantend/features/cash_register/data/datasources/cash_register_remote_datasource.dart';
import 'package:frantend/features/cash_register/data/models/own_shift.dart';
import 'package:frantend/features/cash_register/data/models/shift_cash_movement.dart';
import 'package:frantend/features/cash_register/data/models/shift_summary_model.dart';
import 'package:frantend/features/cash_register/domain/shift_math.dart';

import '../sync/sync_rig.dart';

class _Remote extends Fake implements CashRegisterRemoteDataSource {
  ShiftSummaryModel? summary;

  // Not in the own-shift lists: the summary route answers.
  @override
  Future<OwnShift?> getMyActiveShiftSummary() async => null;

  @override
  Future<List<OwnShift>> getMyClosedShifts({int limit = 10}) async => const [];

  @override
  Future<ShiftSummaryModel> getShiftSummary(String shiftId) async =>
      summary ?? (throw Exception('403'));
}

void main() {
  group('drawer rules', () {
    test('expected = float + sales − refunds + in − out − expenses', () {
      final totals = ShiftTotals()
        ..sale('cash', Decimal.fromInt(500))
        ..sale('card', Decimal.fromInt(200))
        ..sale('upi', Decimal.fromInt(50))
        ..sale('credit', Decimal.fromInt(80))
        ..refund('cash', Decimal.fromInt(40))
        ..refund('card', Decimal.fromInt(10))
        ..movement(const ShiftCashMovement(
          id: 'a', type: 'cash_in', amount: '100', source: 'manual'))
        ..movement(const ShiftCashMovement(
          id: 'b', type: 'cash_out', amount: '70', source: 'manual'))
        ..movement(const ShiftCashMovement(
          id: 'c', type: 'expense', amount: '30', source: 'expense'));
      final summary = totals.applyTo(
        const ShiftSummaryModel(openingFloat: '1000', expectedCash: '1000'),
        counted: '1450',
      );
      expect(summary.expectedCashDecimal, Decimal.fromInt(1460));
      expect(summary.cashDifferenceDecimal, Decimal.fromInt(-10));
      expect(Decimal.parse(summary.totalReturns), Decimal.fromInt(50));
      expect(ShiftMath.cashRefunds(summary), Decimal.fromInt(40));
      expect(summary.totalSalesAmount, Decimal.fromInt(830));
    });

    test('over, short and exact', () {
      ShiftDifference kind(int counted) => ShiftMath.kindOf(
            ShiftMath.difference(
              Decimal.fromInt(counted),
              Decimal.fromInt(100),
            ),
          );
      expect(kind(100), ShiftDifference.exact);
      expect(kind(120), ShiftDifference.over);
      expect(kind(90), ShiftDifference.short);
    });
  });

  group('on the device', () {
    late SyncRig rig;
    late _Remote remote;
    var online = false;

    OfflineCashRegisterRepository repo() => OfflineCashRegisterRepository(
          remoteDataSource: remote,
          errorHandler: const ErrorHandler(),
          writer: rig.writer,
          catalog: rig.catalog,
          store: rig.store,
          userId: () async => kUser,
          isReachable: () => online,
        );

    setUp(() async {
      online = false;
      remote = _Remote();
      rig = SyncRig();
      rig.seedServer();
      rig.server.put('supplier_balance', 's1', {
        'id': 's1',
        'supplier_id': 's1',
        'balance_owed': '500.00',
        'advance_amount': '0.00',
      });
      await rig.sync();
    });

    tearDown(() => rig.dispose());

    Future<String> open() async => (await repo().openShift({
          'cash_register_id': 'reg-1',
          'opening_float': '1000.00',
        }))
            .getOrElse(() => throw 'open failed')
            .id;

    Future<ShiftSummaryModel> summaryOf(String id) async =>
        (await repo().getShiftSummary(id))
            .getOrElse(() => throw 'no summary');

    /// One of everything that moves the drawer.
    Future<void> trade(String shiftId) async {
      await rig.sell(shiftId: shiftId, saleId: 'sale-1'); // +210 cash
      await rig.writer.recordCustomerPayment(
        customerId: 'c1',
        amount: Decimal.fromInt(300),
        paymentSource: 'drawer',
        registerShiftId: shiftId,
        branchId: kBranch,
      );
      await rig.writer.recordSupplierPayment({
        'supplier_id': 's1',
        'amount': '120.00',
        'payment_source': 'drawer',
        'branch_id': kBranch,
      });
      await rig.writer.createReturn({
        'branch_id': kBranch,
        'sale_id': 'sale-1',
        'register_shift_id': shiftId,
        'lines': [
          {'sale_line_id': 'l1', 'qty': '1'},
        ],
        'refund_payments': [
          {'payment_method': 'cash', 'amount': '105.00'},
        ],
      });
      await rig.writer.createExpense({
        'branch_id': kBranch,
        'amount': '50.00',
        'description': 'Tea',
        'payments': [
          {'payment_method': 'cash', 'amount': '50.00'},
        ],
      });
    }

    test('offline: every drawer movement counts, then close short', () async {
      final id = await open();
      await trade(id);

      var summary = await summaryOf(id);
      // 1000 + 210 + 300 − 120 − 105 − 50
      expect(summary.expectedCashDecimal, Decimal.fromInt(1235));
      expect(summary.cashMovements, hasLength(3));
      expect(await repo().hasUnsentWork(id), isTrue);

      final closed = (await repo().closeShift(id, actualCash: '1200.00'))
          .getOrElse(() => throw 'close failed');
      expect(closed.status, 'closed');
      expect(closed.cashDifferenceDecimal, Decimal.fromInt(-35));

      final queued = [
        for (final o in await rig.store.ops(statuses: OutboxStatus.unfinished))
          o.type,
      ];
      expect(queued, containsAll([OpTypes.shiftOpen, OpTypes.shiftClose]));

      // A second close is refused, not queued again.
      final again = await repo().closeShift(id, actualCash: '1.00');
      expect(again.isLeft(), isTrue);
    });

    test('offline open and close reach the server on the next sync', () async {
      final id = await open();
      await repo().closeShift(id, actualCash: '1000.00');
      await rig.sync();

      expect(await rig.store.ops(statuses: OutboxStatus.unfinished), isEmpty);
      expect((await rig.store.shift(id))?['sync_state'], 'synced');
      expect(await repo().hasUnsentWork(id), isFalse);
    });

    test('the server figures are not added a second time', () async {
      final id = await open();
      await trade(id);
      await rig.sync();
      remote.summary = const ShiftSummaryModel(
        status: 'open',
        openingFloat: '1000.00',
        totalCashSales: '210.00',
        totalReturns: '105.00',
        totalCashIn: '300.00',
        totalCashOut: '120.00',
        totalExpenses: '50.00',
        expectedCash: '1235.00',
      );
      online = true;
      expect(
        (await summaryOf(id)).expectedCashDecimal,
        Decimal.fromInt(1235),
      );

      // Offline afterwards: the saved server figures plus what is new.
      online = false;
      await rig.sell(shiftId: id, saleId: 'sale-2');
      final later = await summaryOf(id);
      expect(later.expectedCashDecimal, Decimal.fromInt(1445));
      expect(Decimal.parse(later.totalCashSales), Decimal.fromInt(420));
    });
  });
}
