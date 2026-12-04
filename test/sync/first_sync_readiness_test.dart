import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/data_changes/data_change_bus.dart';
import 'package:frantend/core/database/app_database.dart';
import 'package:frantend/core/sync/pull_service.dart';
import 'package:frantend/core/sync/sync_config.dart';
import 'package:frantend/core/sync/sync_models.dart';
import 'package:frantend/core/sync/sync_store.dart';

/// The backend's snapshot order (sync_feed.ENTITIES, trimmed): reference data
/// and the catalog first, then the sales history, then suppliers.
const _order = [
  'settings',
  'branch',
  'category',
  'product',
  'price_list',
  'price_list_item',
  'customer',
  'stock_level',
  'register_shift',
  'sale_summary',
  'customer_balance',
  'customer_ledger',
  'supplier',
  'supplier_balance',
  'stock_batch',
];

SyncChange _row(String entity, int seq, [Map<String, dynamic>? extra]) =>
    SyncChange(
      entity: entity,
      id: '$entity-$seq',
      op: 'upsert',
      seq: seq,
      data: {
        'id': '$entity-$seq',
        'business_id': 'biz-1',
        'name': '$entity $seq',
        ...?extra,
      },
    );

/// Serves [pages] in order, as the server would, and lets a test look at the
/// device between two pages.
class _PagedSnapshot implements SyncApi {
  _PagedSnapshot(this.pages);

  final List<List<SyncChange>> pages;
  int calls = 0;
  Future<void> Function(int nextPage)? beforePage;

  @override
  Future<SnapshotPage> snapshot({String? pageToken, int limit = 500}) async {
    final index = pageToken == null ? 0 : int.parse(pageToken);
    await beforePage?.call(index);
    calls++;
    final more = index + 1 < pages.length;
    return SnapshotPage(
      changes: pages[index],
      nextPageToken: more ? '${index + 1}' : null,
      hasMore: more,
      cursor: 'c-0',
      permissionsVersion: 'pv',
      entities: _order,
    );
  }

  @override
  Future<PullPage> pull({String? since, int limit = 500, String? branchId}) async =>
      PullPage(
        changes: const [],
        nextCursor: since ?? 'c-0',
        hasMore: false,
        permissionsVersion: 'pv',
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late AppDatabase db;
  late SyncStore store;
  late DataChangeBus bus;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    bus = DataChangeBus();
    store = SyncStore(db, bus: bus);
  });

  tearDown(() async {
    store.dispose();
    await db.close();
  });

  group('entitiesReady', () {
    test('nothing is ready before the first page', () async {
      expect(await store.catalogReady, isFalse);
      expect(await store.entitiesReady(SyncStore.supplierEntities), isFalse);
    });

    test('an entity is ready once the download has moved past it', () async {
      await store.noteSnapshotProgress(_order, [_row('product', 1)]);
      expect(await store.catalogReady, isFalse,
          reason: 'products are still arriving');

      await store.noteSnapshotProgress(_order, [_row('sale_summary', 9)]);
      expect(await store.catalogReady, isTrue);
      expect(await store.entitiesReady(SyncStore.supplierEntities), isFalse,
          reason: 'suppliers come after the sales history');

      await store.noteSnapshotProgress(_order, [_row('stock_batch', 20)]);
      expect(await store.entitiesReady(SyncStore.supplierEntities), isTrue);
    });

    test('an entity this user does not receive counts as ready', () async {
      final noSuppliers = [
        for (final e in _order)
          if (!e.startsWith('supplier')) e,
      ];
      await store.noteSnapshotProgress(noSuppliers, [_row('stock_batch', 1)]);
      expect(await store.entitiesReady(SyncStore.supplierEntities), isTrue);
    });

    test('a complete snapshot makes everything ready', () async {
      await store.setMeta(SyncStore.snapshotCompleteKey, '1');
      expect(await store.catalogReady, isTrue);
      expect(await store.entitiesReady({'anything'}), isTrue);
    });
  });

  group('first download', () {
    test('the catalog is ready (and announced) before the history arrives',
        () async {
      final api = _PagedSnapshot([
        [
          _row('settings', 1),
          _row('category', 2),
          _row('product', 3),
          _row('price_list_item', 4),
          _row('customer', 5),
          _row('stock_level', 6, {
            'branch_id': 'b-1',
            'product_id': 'product-3',
            'qty': '5',
          }),
          _row('register_shift', 7),
        ],
        [for (var i = 0; i < 5; i++) _row('sale_summary', 10 + i)],
        [_row('supplier', 30), _row('supplier_balance', 31)],
      ]);
      final topics = <DataTopic>{};
      bus.changes.listen((c) => topics.addAll(c.topics));
      final readyBeforePage = <int, bool>{};
      final historyBeforePage = <int, bool>{};
      api.beforePage = (page) async {
        readyBeforePage[page] = await store.catalogReady;
        historyBeforePage[page] = await store.hasSnapshot;
      };

      final pull = PullService(
        store: store,
        api: api,
        config: const SyncConfig(),
      );
      final outcome = await pull.pullAll();
      await Future<void>.delayed(Duration.zero);

      expect(outcome.snapshotRan, isTrue);
      expect(readyBeforePage[0], isFalse);
      // The first page brought the whole catalog: ready while the sales
      // history is still on its way.
      expect(readyBeforePage[1], isTrue);
      expect(historyBeforePage[1], isFalse);
      expect(topics, containsAll({DataTopic.products, DataTopic.customers}));
      expect(await store.hasSnapshot, isTrue);
      expect(await store.entitiesReady(SyncStore.supplierEntities), isTrue);
    });

    test('a forced resync starts the readiness over', () async {
      await store.noteSnapshotProgress(_order, [_row('stock_batch', 1)]);
      await store.setMeta(SyncStore.snapshotCompleteKey, '1');
      final api = _PagedSnapshot([
        [_row('product', 1)],
        [_row('sale_summary', 2)],
      ]);
      bool? readyMidway;
      api.beforePage = (page) async {
        if (page == 1) readyMidway = await store.catalogReady;
      };
      final pull = PullService(store: store, api: api);

      await pull.pullAll(forceSnapshot: true);

      expect(readyMidway, isFalse,
          reason: 'only products had arrived; customers and stock had not');
      expect(await store.catalogReady, isTrue);
    });
  });

  test('pages are as large as the server allows', () {
    expect(const SyncConfig().pageLimit, 1000);
  });
}
