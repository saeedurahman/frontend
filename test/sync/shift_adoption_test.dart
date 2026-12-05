// BLK-M9-01: the user's shift that the server already has open (seeded by
// the demo, or opened on another device) is the till's current shift. It is
// read from the pulled `register_shift` rows, adopted instead of opening a
// second one, and the sale carries on in it.

import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/error/error_handler.dart';
import 'package:frantend/core/offline/repos/offline_decorators.dart';
import 'package:frantend/core/offline/repos/offline_pos_repository.dart';
import 'package:frantend/core/sync/outbox_op.dart';
import 'package:frantend/features/cash_register/data/datasources/cash_register_remote_datasource.dart';
import 'package:frantend/features/pos/data/datasources/pos_remote_datasource.dart';

import 'sync_rig.dart';

class _NoRemote extends Fake implements PosRemoteDataSource {}

class _NoCashRemote extends Fake implements CashRegisterRemoteDataSource {}

OfflinePosRepository _pos(
  SyncRig rig, {
  Future<Map<String, Object?>?> Function()? server,
}) =>
    OfflinePosRepository(
      catalog: rig.catalog,
      writer: rig.writer,
      store: rig.store,
      remote: _NoRemote(),
      errorHandler: const ErrorHandler(),
      userId: () async => kUser,
      serverActiveShift: server,
    );

OfflineCashRegisterRepository _cash(SyncRig rig) => OfflineCashRegisterRepository(
      remoteDataSource: _NoCashRemote(),
      errorHandler: const ErrorHandler(),
      writer: rig.writer,
      catalog: rig.catalog,
      store: rig.store,
      userId: () async => kUser,
      isReachable: () => false,
    );

/// A shift as the server sends it in the pull (`register_shift`).
void _serverShift(
  SyncRig rig, {
  String id = 'srv-shift',
  String openedBy = kUser,
  String status = 'open',
  String openedAt = '2026-10-29T08:00:00Z',
}) =>
    rig.server.put('register_shift', id, {
      'id': id,
      'cash_register_id': 'reg-1',
      'branch_id': kBranch,
      'opened_by': openedBy,
      'status': status,
      'opening_float': '1000.00',
      'opened_at': openedAt,
      if (status != 'open') 'closed_at': '2026-10-29T18:00:00Z',
      if (status != 'open') 'actual_cash': '1500.00',
    });

Future<int> _shiftOpens(SyncRig rig) async => [
      for (final o in await rig.store.ops(statuses: OutboxStatus.unfinished))
        if (o.type == OpTypes.shiftOpen) o,
    ].length;

void main() {
  late SyncRig rig;

  setUp(() async {
    rig = SyncRig();
    rig.seedServer();
    await rig.sync();
  });

  tearDown(() => rig.dispose());

  test('the pulled open shift of the user is the current shift', () async {
    _serverShift(rig);
    await rig.sync();

    final pos = _pos(rig);
    final active = (await pos.getActiveShift('reg-1')).getOrElse(() => null);
    expect(active?.id, 'srv-shift');
    expect(active?.openingFloat, '1000.00');
    expect(active?.register?.name, 'Front');

    final mine = (await _cash(rig).getMyActiveShift()).getOrElse(() => null);
    expect(mine?.id, 'srv-shift');
  });

  test('Open shift adopts the server shift; no second shift.open is queued',
      () async {
    _serverShift(rig);
    await rig.sync();

    final opened = (await _pos(rig).openShift({
      'cash_register_id': 'reg-1',
      'opening_float': '0.00',
    }))
        .getOrElse(() => throw 'open failed');
    expect(opened.id, 'srv-shift');
    expect(await _shiftOpens(rig), 0);

    // The sale goes into that shift and syncs without waiting on anything.
    await rig.sell(shiftId: opened.id, saleId: 'sale-1');
    await rig.sync();
    final sent = rig.server.receivedOps.lastWhere((o) => o['type'] == OpTypes.saleCreate);
    expect((sent['payload'] as Map)['register_shift_id'], 'srv-shift');
    expect((await rig.store.sale('sale-1'))!['sync_state'], 'synced');
  });

  test("another user's open shift is not taken", () async {
    _serverShift(rig, openedBy: 'someone-else');
    await rig.sync();
    expect((await _pos(rig).getActiveShift('reg-1')).getOrElse(() => null), isNull);
  });

  test('a shift the server has closed is no longer the current shift', () async {
    _serverShift(rig);
    await rig.sync();
    expect((await _pos(rig).getActiveShift('reg-1')).getOrElse(() => null), isNotNull);

    _serverShift(rig, status: 'closed');
    await rig.sync();
    expect((await _pos(rig).getActiveShift('reg-1')).getOrElse(() => null), isNull);
    final local = (await rig.store.shift('srv-shift'))!;
    expect(local['status'], 'closed');
    expect(local['actual_cash'], '1500.00');
  });

  test('a shift closed on this device (close not yet sent) is not reopened',
      () async {
    _serverShift(rig);
    await rig.sync();
    await _pos(rig).getActiveShift('reg-1'); // adopted
    rig.server.offline = true;
    await rig.writer.closeShift(shiftId: 'srv-shift', actualCash: Decimal.zero);

    expect(await rig.store.openShiftFor(kUser), isNull);
    expect(
      await rig.store.adoptServerShift({
        'id': 'srv-shift',
        'register_id': 'reg-1',
        'user_id': kUser,
        'opened_at': '2026-10-29T08:00:00Z',
      }),
      isNull,
      reason: '/shifts/my-active still says open until the close is sent',
    );
    expect((await rig.store.shift('srv-shift'))!['status'], 'closed');
  });

  test('nothing on the device: the shift the server reports is adopted',
      () async {
    var asked = 0;
    final pos = _pos(rig, server: () async {
      asked++;
      return rig.store.adoptServerShift({
        'id': 'web-shift',
        'register_id': 'reg-1',
        'branch_id': kBranch,
        'user_id': kUser,
        'opening_float': '200.00',
        'opened_at': '2026-10-29T07:00:00Z',
      });
    });
    final opened = (await pos.openShift({'cash_register_id': 'reg-1'}))
        .getOrElse(() => throw 'open failed');
    expect(asked, 1);
    expect(opened.id, 'web-shift');
    expect(await _shiftOpens(rig), 0);
    expect((await rig.store.openShiftFor(kUser))!['id'], 'web-shift');
  });

  test('no shift anywhere: a new one is opened on the device', () async {
    final opened = (await _pos(rig, server: () async => null)
            .openShift({'cash_register_id': 'reg-1', 'opening_float': '0.00'}))
        .getOrElse(() => throw 'open failed');
    expect(opened.id, isNot('srv-shift'));
    expect(await _shiftOpens(rig), 1);
  });
}
