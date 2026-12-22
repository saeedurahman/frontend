import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/database/app_database.dart';
import 'package:frantend/core/sync/sync_models.dart';
import 'package:frantend/core/sync/sync_store.dart';

/// The browser sends a pulled page to its database worker as one batch (a
/// round trip per row made the first sync take minutes). Desktop keeps the
/// row-by-row path. Both must store exactly the same data.
void main() {
  // Two in-memory databases on purpose: one per path being compared.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  Future<(AppDatabase, SyncStore)> open({required bool batched}) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final store = SyncStore(db)..batchWrites = batched;
    return (db, store);
  }

  List<SyncChange> page() => [
        for (var i = 0; i < 40; i++)
          SyncChange(
            entity: 'product',
            id: 'p$i',
            op: 'upsert',
            seq: i + 1,
            data: {'id': 'p$i', 'name': 'Item $i', 'sku': 'S$i', 'is_active': true},
          ),
        for (var i = 0; i < 10; i++)
          SyncChange(
            entity: 'stock_level',
            id: 's$i',
            op: 'upsert',
            seq: 100 + i,
            data: {
              'branch_id': 'b1',
              'product_id': 'p$i',
              'qty': '${i * 3}',
              'last_movement_at': '2026-01-01T00:00:00Z',
            },
          ),
        // A read in the middle of the page (the removed price row is looked up
        // first) must see the row written earlier in the same page.
        const SyncChange(
          entity: 'price_list_item',
          id: 'pi1',
          op: 'upsert',
          seq: 200,
          data: {
            'id': 'pi1',
            'price_list_id': 'pl1',
            'product_id': 'p1',
            'price': '10.00',
            'min_qty': '1',
          },
        ),
        const SyncChange(
          entity: 'price_list_item',
          id: 'pi1',
          op: 'delete',
          seq: 201,
        ),
        // Written, then removed again, in the same page.
        const SyncChange(
          entity: 'product',
          id: 'p5',
          op: 'delete',
          seq: 300,
        ),
        const SyncChange(
          entity: 'stock_level',
          id: 's2',
          op: 'delete',
          seq: 301,
        ),
      ];

  Future<List<String>> dump(AppDatabase db) async {
    final entities = await db
        .customSelect(
          'SELECT entity, id, data, seq FROM entities ORDER BY entity, id',
        )
        .get();
    final stock = await db
        .customSelect('SELECT id, qty, seq FROM stock_levels ORDER BY id')
        .get();
    return [
      for (final r in entities) 'e|${r.data}',
      for (final r in stock) 's|${r.data}',
    ];
  }

  test('a batched page stores exactly what the row-by-row path stores', () async {
    final (directDb, direct) = await open(batched: false);
    final (batchedDb, batched) = await open(batched: true);
    addTearDown(() async {
      await directDb.close();
      await batchedDb.close();
    });

    final a = await direct.transaction(() => direct.applyChanges(page()));
    final b = await batched.transaction(() => batched.applyChanges(page()));

    expect(b, a);
    final expected = await dump(directDb);
    expect(expected, isNotEmpty);
    expect(await dump(batchedDb), expected);
    expect(expected.where((l) => l.contains('Item 5')), isEmpty,
        reason: 'p5 was deleted at the end of the page');
    expect(expected.where((l) => l.contains('pi1')), isEmpty,
        reason: 'the price row was written and removed in the same page');
  });

  test('a failing statement rolls the whole batched page back', () async {
    final (db, store) = await open(batched: true);
    addTearDown(db.close);

    await expectLater(
      store.transaction(() async {
        await store.applyChanges(page());
        throw StateError('crash after the page was applied');
      }),
      throwsStateError,
    );

    expect(await dump(db), isEmpty);
  });
}
