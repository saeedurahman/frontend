// M6-2 Expenses: totals, `expense.create` through the outbox, the drawer
// figures, every refusal, and the online edit / delete / category calls.

import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/error/error_handler.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/offline/repos/offline_decorators.dart';
import 'package:frantend/core/sync/outbox_op.dart';
import 'package:frantend/core/sync/sync_config.dart';
import 'package:frantend/core/sync/sync_models.dart';
import 'package:frantend/features/cash_register/data/datasources/cash_register_remote_datasource.dart';
import 'package:frantend/features/cash_register/data/models/shift_summary_model.dart';
import 'package:frantend/features/expenses/data/local_expense_book.dart';
import 'package:frantend/features/expenses/domain/expense_book.dart';
import 'package:frantend/features/expenses/domain/expense_text.dart';
import 'package:frantend/features/khata/domain/payment_source.dart';
import 'package:frantend/features/khata/domain/statement_wording.dart';
import 'package:frantend/features/khata/domain/khata_text.dart';
import 'package:frantend/features/sync/domain/op_describer.dart';

import '../helpers/fake_http.dart';
import '../sync/sync_rig.dart';

class _NoRemote extends Fake implements CashRegisterRemoteDataSource {}

Decimal _d(String v) => Decimal.parse(v);

ExpenseEntry _entry(
  String amount, {
  String tax = '0',
  List<(String?, String)> paid = const [],
  ExpenseSync sync = ExpenseSync.synced,
}) =>
    ExpenseEntry(
      id: amount,
      branchId: kBranch,
      categoryId: 'ec-1',
      date: '2026-10-29',
      amount: _d(amount),
      tax: _d(tax),
      sync: sync,
      parts: [
        for (final p in paid) ExpensePart(source: p.$1, amount: _d(p.$2)),
      ],
    );

void main() {
  group('math and words', () {
    test('totals by source, unpaid rest, refused left out', () {
      final totals = ExpenseMath.totals([
        _entry('100', tax: '17', paid: [('drawer', '117')]),
        _entry('500', paid: [('bank', '200')]),
        _entry('40', paid: [(null, '40')]),
        _entry('999', sync: ExpenseSync.refused, paid: [('drawer', '999')]),
      ]);

      expect(totals.total, _d('657'));
      expect(totals.unpaid, _d('300'));
      expect(totals.bySource, {
        'bank': _d('200'),
        'drawer': _d('117'),
        ExpenseMath.unspecified: _d('40'),
      });
    });

    test('one source, several, or none', () {
      expect(_entry('5', paid: [('drawer', '5')]).source, 'drawer');
      expect(
        _entry('5', paid: [('drawer', '2'), ('bank', '3')]).source,
        ExpenseMath.mixed,
      );
      expect(_entry('5').source, isNull);
    });

    test('cash outside till: its own name here, "Cash" in statements', () {
      expect(PaymentSource.describe('outside_till'), 'Cash outside till');
      expect(StatementWording.source('outside_till'), 'Cash');
      expect(PaymentSource.expenseSources.map((s) => s.apiValue), [
        'drawer',
        'outside_till',
        'owner_pocket',
        'bank',
        'easypaisa',
        'jazzcash',
      ]);
      expect(
        KhataText.movementLine('expense_reversal', 'cash_in', null),
        'Expense corrected',
      );
    });
  });

  group('offline', () {
    late SyncRig rig;
    late List<RequestOptions> sent;
    ResponseBody Function(RequestOptions) answer = (_) => jsonResponse({});

    OfflineCashRegisterRepository repo() => OfflineCashRegisterRepository(
          remoteDataSource: _NoRemote(),
          errorHandler: const ErrorHandler(),
          writer: rig.writer,
          catalog: rig.catalog,
          store: rig.store,
          userId: () async => kUser,
          isReachable: () => false,
        );

    LocalExpenseBook book() {
      final dio = Dio(BaseOptions(baseUrl: 'http://test'))
        ..httpClientAdapter = FakeAdapter((request) {
          sent.add(request);
          return answer(request);
        });
      return LocalExpenseBook(
        store: rig.store,
        writer: rig.writer,
        dio: dio,
        errorHandler: const ErrorHandler(),
        shifts: repo(),
        requestSync: () {},
      );
    }

    setUp(() async {
      sent = [];
      answer = (_) => jsonResponse({});
      rig = SyncRig();
      rig.seedServer();
      rig.server.put('expense_category', 'ec-1', {
        'id': 'ec-1',
        'name': 'Utilities',
        'is_active': true,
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

    /// The failure of an add, or null.
    Future<Failure?> add({String source = 'drawer', String? shiftId}) async {
      final result = await book().add(NewExpense(
        branchId: kBranch,
        categoryId: 'ec-1',
        amount: _d('250'),
        date: DateTime(2026, 10, 29),
        source: source,
        shiftId: shiftId,
        note: 'Bill',
      ));
      return result.fold((f) => f, (_) => null);
    }

    Future<List<ExpenseEntry>> listed() => book().expenses(
          branchId: kBranch,
          from: '2026-10-01',
          to: '2026-10-31',
        );

    Future<ShiftSummaryModel> summaryOf(String id) async =>
        (await repo().getShiftSummary(id))
            .getOrElse(() => throw 'no summary');

    Future<List<OutboxOp>> queued() async => [
          for (final o in await rig.store.ops())
            if (o.type == OpTypes.expenseCreate) o,
        ];

    List<Map<String, dynamic>> sentOps() => [
          for (final o in rig.server.receivedOps)
            if (o['type'] == OpTypes.expenseCreate) o,
        ];

    test('categories come from the pulled rows', () async {
      expect((await book().categories()).single.name, 'Utilities');
    });

    test('drawer: queued with its id and shift, behind shift.open', () async {
      final shift = await open();
      expect(await add(shiftId: shift), isNull);

      final op = (await queued()).single;
      expect(op.payload, {
        'id': op.entityId,
        'branch_id': kBranch,
        'expense_category_id': 'ec-1',
        'expense_date': '2026-10-29',
        'amount': '250.00',
        'tax_amount': '0.00',
        'description': 'Bill',
        'payment_source': 'drawer',
        'shift_id': shift,
        'payments': isEmpty,
      });
      final shiftOpen = (await rig.store.ops())
          .firstWhere((o) => o.type == OpTypes.shiftOpen);
      expect(op.dependsOn, [shiftOpen.opId]);

      final entry = (await listed()).single;
      expect(entry.sync, ExpenseSync.waiting);
      expect(entry.source, 'drawer');
      expect(entry.total, _d('250'));
      expect((await summaryOf(shift)).expectedCashDecimal, _d('750'));
      expect(await repo().hasUnsentWork(shift), isTrue);
      expect(OpDescriber.describe(op).subtitle, contains('Bill'));
    });

    test('sent and pulled back: one row, counted in the drawer once', () async {
      final shift = await open();
      await add(shiftId: shift);
      await rig.sync();

      final entry = (await listed()).single;
      expect(entry.sync, ExpenseSync.synced);
      expect(entry.number, 'EXP-1');
      final summary = await summaryOf(shift);
      expect(summary.expectedCashDecimal, _d('750'));
      expect(summary.cashMovements, hasLength(1));
      expect(await repo().hasUnsentWork(shift), isFalse);
    });

    test('cash outside till does not touch the drawer', () async {
      final shift = await open();
      await add(source: 'outside_till');

      expect((await summaryOf(shift)).expectedCashDecimal, _d('1000'));
      expect((await queued()).single.payload, isNot(contains('shift_id')));
      await rig.sync();
      expect((await summaryOf(shift)).expectedCashDecimal, _d('1000'));
      expect((await listed()).single.source, 'outside_till');
    });

    test('drawer without a shift is refused on the phone', () async {
      final failure = await add();

      expect(failure?.code, 'no_open_shift');
      expect(ExpenseText.problem(failure!), ExpenseText.noOpenShift);
      expect(await queued(), isEmpty);
      expect(await listed(), isEmpty);
      expect(
        await book().openShifts(
          branchId: kBranch,
          userId: kUser,
          others: false,
        ),
        isEmpty,
      );
    });

    test('the own open shift is offered', () async {
      final shift = await open();
      final drawers = await book().openShifts(
        branchId: kBranch,
        userId: kUser,
        others: false,
      );
      expect(drawers.single.id, shift);
      expect(drawers.single.mine, isTrue);
    });

    for (final refusal in {
      'no_open_shift': ('rejected', 'No shift was open'),
      'shift_not_yours': ('rejected', 'belongs to someone else'),
      'shift_branch_mismatch': ('rejected', 'another branch'),
      'occurred_before_open': ('rejected', 'before the shift opened'),
      'shift_already_closed': ('conflict', 'already closed'),
      'payment_source_mismatch': ('rejected', 'does not match'),
      'invalid_reference': ('rejected', 'not available any more'),
      'id_exists': ('conflict', 'different expense'),
    }.entries) {
      test('${refusal.key}: said in words, sent once, can be discarded',
          () async {
        final shift = await open();
        await rig.sync();
        await add(shiftId: shift);
        rig.server.errors[OpTypes.expenseCreate] =
            OpError(code: refusal.key, message: 'server text');
        rig.server.errorStatus[OpTypes.expenseCreate] = refusal.value.$1;

        await rig.sync();
        rig.advance(const Duration(hours: 1));
        await rig.sync();
        await rig.store.transaction(() => rig.store.retryAllFailed());
        await rig.sync();

        expect(sentOps(), hasLength(1));
        final op = (await queued()).single;
        expect(op.status, OutboxStatus.rejected);
        expect(SyncErrorText.canRetry(op.type, op.errorCode), isFalse);
        final entry = (await listed()).single;
        expect(entry.sync, ExpenseSync.refused);
        expect(entry.problem, contains(refusal.value.$2));
        expect((await summaryOf(shift)).expectedCashDecimal, _d('1000'));
        expect(await repo().hasUnsentWork(shift), isFalse);

        await book().discard(entry);
        expect(await listed(), isEmpty);
        expect(await queued(), isEmpty);
      });
    }

    test('unknown_shift is retried a limited number of times', () async {
      final shift = await open();
      await rig.sync();
      await add(shiftId: shift);
      rig.server.errors[OpTypes.expenseCreate] = const OpError(
        code: 'unknown_shift',
        message: 'not yet',
        retryable: true,
      );

      for (var i = 0; i < 8; i++) {
        rig.advance(const Duration(hours: 1));
        await rig.sync(manual: false);
      }

      // The rig allows three attempts.
      expect(sentOps().length, lessThanOrEqualTo(3));
      expect((await queued()).single.status, OutboxStatus.failed);
    });

    Map<String, dynamic> row(String amount) => {
          'id': 'e-1',
          'branch_id': kBranch,
          'expense_category_id': 'ec-1',
          'expense_number': 'EXP-9',
          'expense_date': '2026-10-28',
          'amount': amount,
          'tax_amount': '0.00',
          'payments': [
            {'payment_source': 'bank', 'amount': amount},
          ],
        };

    Future<void> seedExpense() async {
      rig.server.put('expense', 'e-1', row('300.00'));
      await rig.sync();
    }

    test('edit sends only what changed and keeps the answer', () async {
      await seedExpense();
      answer = (_) => jsonResponse(row('320.00'));

      final result =
          await book().update('e-1', ExpenseChange(amount: _d('320')));

      expect(result.isRight(), isTrue);
      expect(sent.single.method, 'PUT');
      expect(sent.single.data, {'amount': '320.00'});
      expect((await listed()).single.amount, _d('320'));
    });

    test('delete names a drawer only when one was chosen', () async {
      await seedExpense();
      answer = (_) => jsonResponse(null, status: 204);

      await book().delete('e-1');
      await book().delete('e-1', shiftId: 's-2');

      expect(sent.first.queryParameters, isEmpty);
      expect(sent.last.queryParameters, {'shift_id': 's-2'});
      expect(await listed(), isEmpty);
    });

    for (final reply in {
      'open_shift_required_to_reverse': (409, ExpenseText.openShiftToReverse),
      'amount_below_paid': (400, 'cannot be lower'),
      'expense_not_paid': (400, 'not paid yet'),
      'multiple_payments': (400, 'several parts'),
      'shift_closed': (409, 'is closed'),
      'shift_not_yours': (403, 'belongs to someone else'),
      'unknown_shift': (404, 'does not know that shift'),
      'demo_read_only': (403, 'This is a demo'),
    }.entries) {
      test('${reply.key} from an edit is explained, nothing changes', () async {
        await seedExpense();
        answer = (_) => jsonResponse(
              {
                'detail': {'code': reply.key, 'message': 'server text'},
              },
              status: reply.value.$1,
            );

        final result =
            await book().update('e-1', ExpenseChange(amount: _d('1')));

        final failure = result.fold((f) => f, (_) => null)!;
        expect(failure, isNot(isA<NetworkFailure>()));
        expect(ExpenseText.problem(failure), contains(reply.value.$2));
        expect((await listed()).single.amount, _d('300'));
      });
    }

    test('hiding a category is written to the phone', () async {
      answer = (_) => jsonResponse({
            'id': 'ec-1',
            'name': 'Utilities',
            'is_active': false,
            'children': <dynamic>[],
          });

      await book().setCategoryActive('ec-1', false);

      expect(sent.single.data, {'is_active': false});
      expect((await book().categories()).single.active, isFalse);
    });
  });
}
