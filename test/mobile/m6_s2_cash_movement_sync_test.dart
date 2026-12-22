// M6-1 follow-ups: cash in/out through the outbox (`cash_movement.create`),
// the pulled `cash_movement` rows, the server's own-shift figures and the
// server-corrected `occurred_at`.

import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/error/error_handler.dart';
import 'package:frantend/core/offline/repos/offline_decorators.dart';
import 'package:frantend/core/sync/outbox_op.dart';
import 'package:frantend/core/sync/sync_config.dart';
import 'package:frantend/core/sync/sync_models.dart';
import 'package:frantend/features/cash_register/data/datasources/cash_register_remote_datasource.dart';
import 'package:frantend/features/cash_register/data/models/own_shift.dart';
import 'package:frantend/features/cash_register/data/models/register_shift_model.dart';
import 'package:frantend/features/cash_register/data/models/shift_summary_model.dart';
import 'package:frantend/features/sync/domain/op_describer.dart';

import '../sync/sync_rig.dart';

/// The own-shift routes. [open] and [closed] are what the server answers.
class _Remote extends Fake implements CashRegisterRemoteDataSource {
  OwnShift? open;
  List<OwnShift> closed = const [];
  final calls = <String>[];

  @override
  Future<OwnShift?> getMyActiveShiftSummary() async {
    calls.add('my-active');
    return open;
  }

  @override
  Future<List<OwnShift>> getMyClosedShifts({int limit = 10}) async {
    calls.add('my-closed');
    return closed;
  }

  @override
  Future<ShiftSummaryModel> getShiftSummary(String shiftId) async {
    calls.add('summary');
    throw Exception('403');
  }
}

OwnShift _own(String id, {required String status, required String expected}) =>
    OwnShift(
      shift: RegisterShiftModel(
        id: id,
        cashRegisterId: 'reg-1',
        branchId: kBranch,
        openedBy: kUser,
        openedByName: 'Cashier',
        status: status,
        openingFloat: '1000.00',
      ),
      summary: ShiftSummaryModel(
        shiftId: id,
        status: status,
        openingFloat: '1000.00',
        expectedCash: expected,
      ),
    );

void main() {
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
    await rig.sync();
  });

  tearDown(() => rig.dispose());

  Future<String> open() async => (await repo().openShift({
        'cash_register_id': 'reg-1',
        'opening_float': '1000.00',
      }))
          .getOrElse(() => throw 'open failed')
          .id;

  Future<void> move(
    String shiftId, {
    bool cashIn = false,
    String amount = '75.00',
    String reason = 'Tea',
  }) async {
    final saved = await repo().addCashMovement(
      shiftId,
      cashIn: cashIn,
      amount: amount,
      reason: reason,
    );
    expect(saved.isRight(), isTrue);
  }

  Future<ShiftSummaryModel> summaryOf(String id) async =>
      (await repo().getShiftSummary(id)).getOrElse(() => throw 'no summary');

  Future<List<OutboxOp>> queuedMoves() async => [
        for (final o in await rig.store.ops())
          if (o.type == OpTypes.cashMovementCreate) o,
      ];

  List<Map<String, dynamic>> sentMoves() => [
        for (final o in rig.server.receivedOps)
          if (o['type'] == OpTypes.cashMovementCreate) o,
      ];

  test('offline: queued as the contract says, behind its shift.open', () async {
    final id = await open();
    await move(id);

    final op = (await queuedMoves()).single;
    expect(op.payload, {
      'id': isA<String>(),
      'shift_id': id,
      'tx_type': 'cash_out',
      'amount': '75.00',
      'notes': 'Tea',
    });
    final shiftOpen = (await rig.store.ops())
        .firstWhere((o) => o.type == OpTypes.shiftOpen);
    expect(op.dependsOn, [shiftOpen.opId]);
    expect(
      (await summaryOf(id)).expectedCashDecimal,
      Decimal.fromInt(925),
    );
    expect(await repo().hasUnsentWork(id), isTrue);
    expect(OpDescriber.describe(op).title, contains('75.00'));
  });

  test('sent after the shift and counted once when pulled back', () async {
    final id = await open();
    await move(id);
    await rig.sync();

    expect(
      rig.server.pushBatches.last,
      [OpTypes.shiftOpen, OpTypes.cashMovementCreate],
    );
    expect(await rig.store.entities('cash_movement', orderBy: 'id'),
        hasLength(1));
    final summary = await summaryOf(id);
    expect(summary.expectedCashDecimal, Decimal.fromInt(925));
    expect(summary.cashMovements, hasLength(1));
    expect(await repo().hasUnsentWork(id), isFalse);
  });

  test('duplicate is success', () async {
    final id = await open();
    await rig.sync();
    await move(id);
    // The server booked it, but the answer never arrived.
    final op = (await queuedMoves()).single;
    await rig.server.push(batchId: 'lost', ops: [op.toEnvelope()]);
    await rig.sync();

    expect((await queuedMoves()).single.status, OutboxStatus.applied);
    final summary = await summaryOf(id);
    expect(summary.expectedCashDecimal, Decimal.fromInt(925));
    expect(summary.cashMovements, hasLength(1));
  });

  for (final refusal in {
    'id_exists': ('conflict', 'different cash entry'),
    'shift_not_yours': ('rejected', 'opened by someone else'),
    'occurred_before_open': ('rejected', 'before the shift opened'),
    'shift_already_closed': ('conflict', 'already closed'),
  }.entries) {
    test('${refusal.key}: said in words, sent once, not in the drawer',
        () async {
      final id = await open();
      await rig.sync();
      await move(id);
      rig.server.errors[OpTypes.cashMovementCreate] =
          OpError(code: refusal.key, message: 'server text');
      rig.server.errorStatus[OpTypes.cashMovementCreate] = refusal.value.$1;

      await rig.sync();
      rig.advance(const Duration(hours: 1));
      await rig.sync();
      await rig.store.transaction(() => rig.store.retryAllFailed());
      await rig.sync();

      expect(sentMoves(), hasLength(1));
      final op = (await queuedMoves()).single;
      expect(op.status, OutboxStatus.rejected);
      expect(op.errorMessage, contains(refusal.value.$2));
      expect(SyncErrorText.canRetry(op.type, op.errorCode), isFalse);

      final refused = await repo().refusedMovements(shiftId: id);
      expect(refused.single.amount, '75.00');
      expect(refused.single.reason, op.errorMessage);
      expect(
        (await summaryOf(id)).expectedCashDecimal,
        Decimal.fromInt(1000),
      );
      // Nothing is "waiting to sync" for it.
      expect(await repo().hasUnsentWork(id), isFalse);
    });
  }

  test('movements made elsewhere reach the expected cash through the pull',
      () async {
    final id = await open();
    await rig.sync();
    rig.server.put('cash_movement', 'tx-web', {
      'id': 'tx-web',
      'register_shift_id': id,
      'branch_id': kBranch,
      'type': 'expense',
      'amount': '40.00',
      'source': 'expense',
      'time': '2026-10-29T09:05:00+00:00',
    });
    await rig.sync();
    await move(id, cashIn: true, amount: '100.00', reason: 'Change added');

    final summary = await summaryOf(id);
    expect(summary.expectedCashDecimal, Decimal.fromInt(1060));
    expect(summary.cashMovements, hasLength(2));
  });

  test('a drawer payment already pulled is not counted from the outbox too',
      () async {
    final id = await open();
    await rig.writer.recordCustomerPayment(
      customerId: 'c1',
      amount: Decimal.fromInt(300),
      paymentSource: 'drawer',
      registerShiftId: id,
      branchId: kBranch,
    );
    await rig.writer.createExpense({
      'branch_id': kBranch,
      'amount': '50.00',
      'description': 'Tea',
      'payments': [
        {'payment_method': 'cash', 'amount': '50.00'},
      ],
    });
    final payment = (await rig.store.ops())
        .firstWhere((o) => o.type == OpTypes.customerPayment);
    rig.server.put('cash_movement', 'tx-pay', {
      'id': 'tx-pay',
      'register_shift_id': id,
      'type': 'cash_in',
      'amount': '300.00',
      'source': 'customer_payment',
      'ledger_entry_id': payment.payload['id'],
    });
    rig.server.put('cash_movement', 'tx-exp', {
      'id': 'tx-exp',
      'register_shift_id': id,
      'type': 'expense',
      'amount': '50.00',
      'source': 'expense',
    });
    await rig.sync();

    final summary = await summaryOf(id);
    expect(summary.expectedCashDecimal, Decimal.fromInt(1250));
    expect(summary.cashMovements, hasLength(2));
  });

  test('a synced shift shows the server figures from my-active', () async {
    final id = await open();
    await move(id);
    await rig.sync();
    remote.open = _own(id, status: 'open', expected: '5000.00');
    online = true;

    expect((await summaryOf(id)).expectedCashDecimal, Decimal.fromInt(5000));
    expect(remote.calls, ['my-active']);

    // Something unsent: the server's figures plus it, on the device.
    online = false;
    await move(id, amount: '10.00');
    expect((await summaryOf(id)).expectedCashDecimal, Decimal.fromInt(4915));
  });

  test('own history comes from my-closed; offline from the device', () async {
    final id = await open();
    await repo().closeShift(id, actualCash: '990.00');
    await rig.sync();
    remote.closed = [_own(id, status: 'closed', expected: '1000.00')];
    online = true;

    final history =
        (await repo().ownClosedShifts()).getOrElse(() => throw 'no history');
    expect(history.single.id, id);
    expect((await summaryOf(id)).expectedCashDecimal, Decimal.fromInt(1000));
    expect(remote.calls, isNot(contains('summary')));

    online = false;
    final offline =
        (await repo().ownClosedShifts()).getOrElse(() => throw 'no history');
    expect(offline.single.id, id);
  });

  group('occurred_at', () {
    DateTime at(OutboxOp op) => DateTime.parse(op.occurredAt);

    test('follows the server clock when the device clock is off', () async {
      rig.server.serverTime = rig.now.add(const Duration(minutes: 10));
      await rig.sync();
      final id = await open();
      await move(id);

      expect(
        at((await queuedMoves()).single),
        rig.now.add(const Duration(minutes: 10)),
      );
    });

    test('a few seconds of difference change nothing', () async {
      rig.server.serverTime = rig.now.subtract(const Duration(seconds: 20));
      await rig.sync();
      final id = await open();
      await move(id);

      expect(at((await queuedMoves()).single), rig.now);
    });

    test('is never before the shift opened', () async {
      final id = await open();
      await rig.sync();
      final opened = rig.now;
      rig.advance(const Duration(minutes: -30)); // the clock was put back
      await move(id);

      expect(at((await queuedMoves()).single), opened);
    });
  });
}
