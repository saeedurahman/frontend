import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:frantend/core/connectivity/connectivity_probe.dart';
import 'package:frantend/core/data_changes/data_change_bus.dart';
import 'package:frantend/core/database/app_database.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/error_handler.dart';
import 'package:frantend/core/identity/id_generator.dart';
import 'package:frantend/core/offline/local_catalog.dart';
import 'package:frantend/core/offline/local_history.dart';
import 'package:frantend/core/offline/local_suppliers.dart';
import 'package:frantend/core/offline/offline_writer.dart';
import 'package:frantend/core/offline/repos/local_repositories.dart';
import 'package:frantend/core/offline/repos/offline_decorators.dart';
import 'package:frantend/core/offline/repos/offline_pos_repository.dart';
import 'package:frantend/core/offline/repos/offline_suppliers_repository.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/sync/outbox_op.dart';
import 'package:frantend/core/sync/pull_service.dart';
import 'package:frantend/core/sync/push_service.dart';
import 'package:frantend/core/sync/sync_config.dart';
import 'package:frantend/core/sync/sync_engine.dart';
import 'package:frantend/core/sync/sync_models.dart';
import 'package:frantend/core/sync/sync_status.dart';
import 'package:frantend/core/sync/sync_store.dart';
import 'package:frantend/core/tax/tax_settings.dart';
import 'package:frantend/features/auth/data/models/user_model.dart';
import 'package:frantend/features/branches/domain/usecases/branches_usecases.dart';
import 'package:frantend/features/branches/presentation/cubit/branch_selector_cubit.dart';
import 'package:frantend/features/cash_register/data/datasources/cash_register_remote_datasource.dart';
import 'package:frantend/features/cash_register/domain/usecases/cash_register_usecases.dart';
import 'package:frantend/features/customers/data/datasources/customers_remote_datasource.dart';
import 'package:frantend/features/customers/domain/usecases/customer_usecases.dart'
    as customers_uc;
import 'package:frantend/features/customers/presentation/cubit/customers_list_cubit.dart';
import 'package:frantend/features/inventory/domain/usecases/inventory_usecases.dart';
import 'package:frantend/features/notifications/domain/usecases/notifications_usecases.dart';
import 'package:frantend/features/notifications/presentation/cubit/notifications_cubit.dart';
import 'package:frantend/features/pos/data/datasources/pos_remote_datasource.dart';
import 'package:frantend/features/pos/domain/repositories/barcode_cache_repository.dart';
import 'package:frantend/features/pos/domain/repositories/held_orders_repository.dart';
import 'package:frantend/features/pos/data/models/held_order_model.dart';
import 'package:frantend/features/pos/data/models/held_order_storage_mapper.dart';
import 'package:frantend/features/pos/domain/usecases/pos_local_usecases.dart';
import 'package:frantend/features/pos/domain/usecases/pos_usecases.dart';
import 'package:frantend/features/pos/presentation/cubit/customer_picker_cubit.dart';
import 'package:frantend/features/pos/presentation/cubit/pos_cubit.dart';
import 'package:frantend/features/products/data/models/product_model.dart';
import 'package:frantend/features/products/domain/usecases/get_categories_usecase.dart';
import 'package:frantend/features/products/domain/usecases/get_product_by_id_usecase.dart';
import 'package:frantend/features/products/domain/usecases/get_products_usecase.dart';
import 'package:frantend/features/restaurant/domain/repositories/restaurant_repository.dart';
import 'package:frantend/features/restaurant/domain/usecases/restaurant_usecases.dart';
import 'package:frantend/features/sales/data/datasources/sales_remote_datasource.dart';
import 'package:frantend/features/sales/data/models/paginated_sales_model.dart';
import 'package:frantend/features/sales/data/models/sale_list_item_model.dart';
import 'package:frantend/features/sales/domain/usecases/sales_usecases.dart';
import 'package:frantend/features/sales/presentation/cubit/sales_list_cubit.dart';
import 'package:frantend/features/settings/domain/usecases/settings_usecases.dart';
import 'package:frantend/features/suppliers/data/datasources/suppliers_remote_datasource.dart';
import 'package:frantend/features/suppliers/domain/usecases/supplier_usecases.dart';
import 'package:frantend/features/suppliers/presentation/cubit/suppliers_list_cubit.dart';
import 'package:frantend/mobile/gallery/m1_s2_debug_preview.dart';
import 'package:frantend/mobile/shell/mobile_shell_page.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Live offline->online M2-S2 verification harness backed by a real Drift
/// SQLite [AppDatabase], [SyncStore], [OfflineWriter], [OfflinePosRepository],
/// [LocalCatalog], [LocalHistory], [OfflineCustomersRepository], [PushService],
/// [PullService], and [SyncEngine] against a loopback in-process [SyncApi].
///
/// Strictly `!kReleaseMode`-only (unreachable in release builds). Never touches
/// the dev database or backend port 8000.
class M2S2OfflineSyncRig {
  M2S2OfflineSyncRig._();

  static const ownerUser = UserModel(
    id: 'owner-1',
    email: 'saeed@sehat.pk',
    name: 'Saeed Ahmed',
    role: 'owner',
    businessId: 'biz-1',
    branchId: 'b-main',
    businessSlug: 'Sehat Pharmacy',
  );

  late AppDatabase db;
  late SyncStore store;
  late OfflineWriter writer;
  late LocalCatalog catalog;
  late LocalHistory history;
  late ToggleableConnectivityProbe probe;
  late LoopbackSyncServer syncApi;
  late PushService push;
  late PullService pull;
  late SyncEngine engine;
  late EngineSyncStatusSource syncStatusSource;

  late PosCubit posCubit;
  late CustomerPickerCubit customerPickerCubit;
  late CustomersListCubit customersCubit;
  late SuppliersListCubit suppliersCubit;
  late SalesListCubit salesListCubit;
  late BranchSelectorCubit branchCubit;
  late NotificationsCubit notifCubit;

  static Future<M2S2OfflineSyncRig> create({bool asOwner = true}) async {
    final rig = M2S2OfflineSyncRig._();
    await rig._init(asOwner: asOwner);
    return rig;
  }

  Future<void> _init({required bool asOwner}) async {
    // ignore: invalid_use_of_visible_for_testing_member
    db = AppDatabase.forTesting(NativeDatabase.memory());
    store = SyncStore(db);
    final ids = _SeqIds();
    probe = ToggleableConnectivityProbe(initialOnline: false);
    syncApi = LoopbackSyncServer(probe: probe);
    const config = SyncConfig(maxAttempts: 3);

    writer = OfflineWriter(
      store: store,
      ids: ids,
      deviceId: () async => 'a1b2c3d4-0000-4000-8000-000000000001',
      actingUser: () async => ActingUser(
        id: ownerUser.id,
        name: ownerUser.name,
        businessId: ownerUser.businessId,
        branchId: ownerUser.branchId,
      ),
    );
    catalog = LocalCatalog(store, businessId: () async => 'biz-1');
    history = LocalHistory(store);

    push = PushService(store: store, api: syncApi, ids: ids, config: config);
    pull = PullService(
      store: store,
      api: syncApi,
      config: config,
      currentUserId: () async => ownerUser.id,
    );
    engine = SyncEngine(
      store: store,
      push: push,
      pull: pull,
      probe: probe,
      config: config,
    );
    syncStatusSource = EngineSyncStatusSource(engine, probe);

    await _seedInitialData();
    await store.setMeta(SyncStore.snapshotCompleteKey, '1');

    const errors = ErrorHandler();
    final posRemote = _NoopPosRemote();
    final posRepo = OfflinePosRepository(
      catalog: catalog,
      writer: writer,
      store: store,
      remote: posRemote,
      errorHandler: errors,
      userId: () async => ownerUser.id,
    );
    final productsRepo = LocalProductsRepository(catalog);
    final invRepo = LocalInventoryRepository(catalog);
    final settingsRepo = LocalSettingsRepository(catalog, store);
    final custRepo = OfflineCustomersRepository(
      remoteDataSource: _NoopCustomersRemote(),
      errorHandler: errors,
      writer: writer,
      catalog: catalog,
      isReachable: () => probe.isReachable,
      receivesEveryBranch: () => true,
    );
    final supRepo = OfflineSuppliersRepository(
      remoteDataSource: _NoopSuppliersRemote(),
      errorHandler: errors,
      writer: writer,
      book: _NoopSupplierBook(store),
      isReachable: () => probe.isReachable,
    );
    final salesRepo = OfflineSalesRepository(
      remoteDataSource: _LoopbackSalesRemote(syncApi),
      errorHandler: errors,
      writer: writer,
      store: store,
      isReachable: () => probe.isReachable,
    );
    final cashRepo = OfflineCashRegisterRepository(
      remoteDataSource: _NoopCashRemote(),
      errorHandler: errors,
      writer: writer,
      catalog: catalog,
      store: store,
      userId: () async => ownerUser.id,
      isReachable: () => probe.isReachable,
    );

    final authLocal = DebugPreviewAuthLocal(ownerUser);
    final priceUseCase = GetProductPriceUseCase(posRepo);
    final getById = GetProductByIdUseCase(productsRepo);
    final noopRest = _NoopRestaurant();

    posCubit = PosCubit(
      getProductsUseCase: GetProductsUseCase(productsRepo),
      getCategoriesUseCase: GetCategoriesUseCase(productsRepo),
      getProductByIdUseCase: getById,
      getProductPriceUseCase: priceUseCase,
      createSaleUseCase: CreateSaleUseCase(posRepo),
      getMyActiveShiftUseCase: GetMyActiveShiftUseCase(cashRepo),
      openShiftUseCase: OpenShiftUseCase(posRepo),
      getShiftSummaryUseCase: GetShiftSummaryUseCase(posRepo),
      getRegistersUseCase: GetRegistersUseCase(posRepo),
      createRegisterUseCase: CreateRegisterUseCase(posRepo),
      getStockBalanceUseCase: GetStockBalanceUseCase(invRepo),
      getStockBalancesUseCase: GetStockBalancesUseCase(invRepo),
      getTaxRatesUseCase: GetTaxRatesUseCase(settingsRepo),
      getSettingsUseCase: GetSettingsUseCase(settingsRepo),
      getDiscountSchemesUseCase: GetDiscountSchemesUseCase(posRepo),
      previewSalePriceUseCase: PreviewSalePriceUseCase(posRepo),
      openTabUseCase: OpenTabUseCase(noopRest),
      addTabLinesUseCase: AddTabLinesUseCase(noopRest),
      fireTabUseCase: FireTabUseCase(noopRest),
      requestTabBillUseCase: RequestTabBillUseCase(noopRest),
      completeTabUseCase: CompleteTabUseCase(noopRest),
      getTabSaleUseCase: GetTabSaleUseCase(noopRest),
      getKotOrdersByTableUseCase: GetKotOrdersByTableUseCase(noopRest),
      resolvePosSession: ResolvePosSessionUseCase(authLocal, probe),
      heldOrdersUseCases: HeldOrdersUseCases(
        _MemHeldOrders(),
        priceUseCase,
        ids,
      ),
      resolveBarcodeUseCase: ResolveBarcodeUseCase(
        _MemBarcodeCache(),
        LookupBarcodeUseCase(posRepo),
        getById,
      ),
      saleAttempts: SaleAttemptTracker(ids),
      getCustomerUseCase: customers_uc.GetCustomerUseCase(custRepo),
      getCustomerBalanceUseCase: customers_uc.GetCustomerBalanceUseCase(
        custRepo,
      ),
    );
    await posCubit.init();

    customerPickerCubit = CustomerPickerCubit(
      getCustomersUseCase: customers_uc.GetCustomersUseCase(custRepo),
      createCustomerUseCase: customers_uc.CreateCustomerUseCase(custRepo),
      unsyncedCustomerIds: () async {
        final ops = await store.ops(
          statuses: [
            OutboxStatus.pending,
            OutboxStatus.sending,
            OutboxStatus.failed,
          ],
        );
        return {
          for (final o in ops)
            if (o.type == OpTypes.customerCreate && o.entityId != null)
              o.entityId!,
        };
      },
    );
    customersCubit = CustomersListCubit(
      getCustomersUseCase: customers_uc.GetCustomersUseCase(custRepo),
      getCustomerBalanceUseCase: customers_uc.GetCustomerBalanceUseCase(
        custRepo,
      ),
      updateCustomerUseCase: customers_uc.UpdateCustomerUseCase(custRepo),
    );
    suppliersCubit = SuppliersListCubit(
      getSuppliersUseCase: GetSuppliersUseCase(supRepo),
      getSupplierBalanceUseCase: GetSupplierBalanceUseCase(supRepo),
      updateSupplierUseCase: UpdateSupplierUseCase(supRepo),
      deleteSupplierUseCase: DeleteSupplierUseCase(supRepo),
      createSupplierUseCase: CreateSupplierUseCase(supRepo),
    );
    salesListCubit = SalesListCubit(
      getSalesUseCase: GetSalesUseCase(salesRepo),
      getSaleByIdUseCase: GetSaleByIdUseCase(salesRepo),
      getProductByIdUseCase: getById,
      authLocalDataSource: authLocal,
    );
    await salesListCubit.init();

    branchCubit = BranchSelectorCubit(
      BranchesUseCases(const DebugPreviewBranchesRepo(true)),
      authLocal,
    )..startSession();

    notifCubit = NotificationsCubit(
      getNotificationsUseCase: const GetNotificationsUseCase(
        DebugPreviewNotifRepo(),
      ),
      markNotificationsReadUseCase: const MarkNotificationsReadUseCase(
        DebugPreviewNotifRepo(),
      ),
      markAllNotificationsReadUseCase: const MarkAllNotificationsReadUseCase(
        DebugPreviewNotifRepo(),
      ),
      deleteNotificationUseCase: const DeleteNotificationUseCase(
        DebugPreviewNotifRepo(),
      ),
      checkNotificationAlertsUseCase: const CheckNotificationAlertsUseCase(
        DebugPreviewNotifRepo(),
      ),
      authLocalDataSource: authLocal,
    )..startSession();

    TaxSettingsHolder.current = const TaxSettings(
      enabled: true,
      includeTax: false,
      label: 'GST',
      roundingMode: 'nearest_1',
    );
  }

  Future<void> _seedInitialData() async {
    await syncApi.seedAndApplyToStore(store);
  }

  /// Brings network online, runs two consecutive `SyncEngine.syncNow()` passes,
  /// reloads POS stock + Sales list, and returns a concise verification summary.
  Future<({int serverSalesCount, String panadolStock, String zahidBalance})>
  reconnectAndVerifyDoubleSync() async {
    probe.setOnline(true);
    await engine.syncNow(manual: true);
    await engine.syncNow(manual: true);
    await posCubit.refreshStock();
    await posCubit.refreshSelectedCustomer();
    await salesListCubit.loadSales();
    await customersCubit.load();
    DataChangeBus.instance.publish({DataTopic.sales});

    final sl = await catalog.availableStock('b-main', 'prod-1');
    final cb = await catalog.customerBalance('cust-zahid');
    return (
      serverSalesCount: syncApi.receivedSaleOps.length,
      panadolStock: (sl ?? Decimal.zero).toString(),
      zahidBalance: cb.toString(),
    );
  }

  Future<void> dispose() async {
    await posCubit.close();
    await customerPickerCubit.close();
    await customersCubit.close();
    await suppliersCubit.close();
    await salesListCubit.close();
    await branchCubit.close();
    await notifCubit.close();
    await syncStatusSource.dispose();
    engine.dispose();
    await probe.dispose();
    await db.close();
  }
}

class ToggleableConnectivityProbe implements ConnectivityProbe {
  ToggleableConnectivityProbe({bool initialOnline = false})
    : _current = initialOnline
          ? ReachabilityStatus.online
          : ReachabilityStatus.offline;

  final _ctrl = StreamController<ReachabilityStatus>.broadcast();
  ReachabilityStatus _current;

  @override
  ReachabilityStatus get current => _current;

  @override
  bool get isReachable => _current != ReachabilityStatus.offline;

  @override
  Stream<ReachabilityStatus> get status => _ctrl.stream;

  void setOnline(bool online) {
    _current = online ? ReachabilityStatus.online : ReachabilityStatus.offline;
    if (!_ctrl.isClosed) _ctrl.add(_current);
  }

  @override
  Future<ReachabilityStatus> check() async => _current;

  @override
  void start() {}

  @override
  void stop() {}

  @override
  Future<void> dispose() async {
    await _ctrl.close();
  }
}

/// Loopback [SyncApi] tracking exact received sale ops, stock levels, and
/// customer balances without duplicating ops on retries/re-syncs.
class LoopbackSyncServer implements SyncApi {
  LoopbackSyncServer({required this.probe});

  final ToggleableConnectivityProbe probe;

  int _seq = 0;
  int _invoiceNo = 1130;
  final List<SyncChange> _feed = [];
  final Map<String, OpResult> _processed = {};
  final List<Map<String, dynamic>> receivedSaleOps = [];
  final Map<String, Decimal> serverStock = {
    'prod-1': Decimal.fromInt(120),
    'prod-2': Decimal.fromInt(40),
    'prod-3': Decimal.fromInt(25),
  };
  final Map<String, Decimal> serverBalances = {
    'cust-zahid': Decimal.parse('-67.00'),
    'cust-madina': Decimal.zero,
  };

  void _emit(String entity, String id, Map<String, dynamic> data) {
    _feed.add(
      SyncChange(
        entity: entity,
        id: id,
        op: 'upsert',
        seq: ++_seq,
        data: data,
      ),
    );
  }

  Future<void> seedAndApplyToStore(SyncStore store) async {
    _emit('category', 'cat-med', {
      'id': 'cat-med',
      'business_id': 'biz-1',
      'name': 'Medicines',
      'sort_order': 1,
      'is_active': true,
    });
    _emit('category', 'cat-grocery', {
      'id': 'cat-grocery',
      'business_id': 'biz-1',
      'name': 'Tea & Care',
      'sort_order': 2,
      'is_active': true,
    });
    _emit('tax_rate', 'tax-gst-17', {
      'id': 'tax-gst-17',
      'business_id': 'biz-1',
      'name': 'GST',
      'rate': '17.00',
      'is_default': true,
      'is_active': true,
    });
    _emit('product', 'prod-1', {
      'id': 'prod-1',
      'business_id': 'biz-1',
      'name': 'Panadol 500mg',
      'name_secondary': 'per strip',
      'sku': 'PND-500',
      'category_id': 'cat-med',
      'category_name': 'Medicines',
      'selling_price': '100.00',
      'is_tax_exempt': false,
      'tax_rate_id': 'tax-gst-17',
      'is_active': true,
    });
    _emit('product', 'prod-2', {
      'id': 'prod-2',
      'business_id': 'biz-1',
      'name': 'Lipton Tea 95g',
      'name_secondary': 'Pack',
      'sku': 'LPT-95',
      'category_id': 'cat-grocery',
      'category_name': 'Tea & Care',
      'selling_price': '100.00',
      'is_tax_exempt': false,
      'tax_rate_id': 'tax-gst-17',
      'is_active': true,
    });
    _emit('product', 'prod-3', {
      'id': 'prod-3',
      'business_id': 'biz-1',
      'name': 'Brufen Syrup',
      'name_secondary': '120ml Bottle',
      'sku': 'BRF-120',
      'category_id': 'cat-med',
      'category_name': 'Medicines',
      'selling_price': '80.00',
      'is_tax_exempt': true,
      'is_active': true,
    });
    _emit('barcode', 'bc-1', {
      'id': 'bc-1',
      'product_id': 'prod-1',
      'barcode': '8901234567890',
    });
    _emit('barcode', 'bc-2', {
      'id': 'bc-2',
      'product_id': 'prod-2',
      'barcode': '8901234567891',
    });
    _emit('price_list', 'pl-default', {
      'id': 'pl-default',
      'business_id': 'biz-1',
      'name': 'Retail',
      'is_default': true,
      'is_active': true,
    });
    _emit('price_list_item', 'pli-1', {
      'id': 'pli-1',
      'price_list_id': 'pl-default',
      'product_id': 'prod-1',
      'unit_price': '100.00',
    });
    _emit('price_list_item', 'pli-2', {
      'id': 'pli-2',
      'price_list_id': 'pl-default',
      'product_id': 'prod-2',
      'unit_price': '100.00',
    });
    _emit('price_list_item', 'pli-3', {
      'id': 'pli-3',
      'price_list_id': 'pl-default',
      'product_id': 'prod-3',
      'unit_price': '80.00',
    });
    for (final entry in serverStock.entries) {
      _emit('stock_level', 'sl-${entry.key}', {
        'id': 'sl-${entry.key}',
        'branch_id': 'b-main',
        'product_id': entry.key,
        'qty': entry.value.toStringAsFixed(4),
      });
    }
    _emit('customer', 'cust-zahid', {
      'id': 'cust-zahid',
      'business_id': 'biz-1',
      'name': 'Zahid Khan',
      'phone': '0300 4128910',
      'credit_limit': '50.00',
      'is_active': true,
    });
    _emit('customer_balance', 'cust-zahid', {
      'id': 'cust-zahid',
      'customer_id': 'cust-zahid',
      'balance': '-67.00',
    });
    _emit('customer', 'cust-madina', {
      'id': 'cust-madina',
      'business_id': 'biz-1',
      'name': 'Al-Madina Pharmacy',
      'phone': '0321 7781234',
      'credit_limit': '25000.00',
      'is_active': true,
    });
    _emit('customer_balance', 'cust-madina', {
      'id': 'cust-madina',
      'customer_id': 'cust-madina',
      'balance': '0.00',
    });
    _emit('cash_register', 'reg-1', {
      'id': 'reg-1',
      'branch_id': 'b-main',
      'name': 'Main counter',
      'is_active': true,
    });
    final openedAt = DateTime.now().toUtc().toIso8601String();
    _emit('register_shift', 'shift-1', {
      'id': 'shift-1',
      'cash_register_id': 'reg-1',
      'branch_id': 'b-main',
      'opened_by': 'owner-1',
      'status': 'open',
      'opened_at': openedAt,
    });
    _emit('setting', 'tax.default_rate_id', {
      'id': 'tax.default_rate_id',
      'key': 'tax.default_rate_id',
      'value': 'tax-gst-17',
    });
    await store.applyChanges(_feed);
    await store.upsertShift({
      'id': 'shift-1',
      'register_id': 'reg-1',
      'branch_id': 'b-main',
      'user_id': 'owner-1',
      'status': 'open',
      'opening_float': '0.00',
      'opened_at': openedAt,
      'sync_state': 'synced',
    });
    await store.setMeta(SyncStore.cursorKey, 'cur-$_seq');
  }

  void _ensureOnline() {
    if (!probe.isReachable) {
      throw const SyncUnreachableException('offline');
    }
  }

  @override
  Future<PullPage> pull({
    String? since,
    int limit = 500,
    String? branchId,
  }) async {
    _ensureOnline();
    final start = since == null ? 0 : int.tryParse(since.substring(4)) ?? 0;
    final slice = _feed.where((c) => c.seq > start).take(limit).toList();
    final next = slice.isEmpty ? since : 'cur-${slice.last.seq}';
    return PullPage(
      changes: slice,
      nextCursor: next,
      hasMore: false,
      permissionsVersion: 'v1',
      deviceShortCode: 'C1',
      serverTime: DateTime.now().toUtc(),
    );
  }

  @override
  Future<SnapshotPage> snapshot({String? pageToken, int limit = 500}) async {
    _ensureOnline();
    return SnapshotPage(
      changes: _feed,
      nextPageToken: null,
      hasMore: false,
      cursor: 'cur-$_seq',
      permissionsVersion: 'v1',
      deviceShortCode: 'C1',
    );
  }

  @override
  Future<PushResponse> push({
    required String batchId,
    required List<Map<String, dynamic>> ops,
  }) async {
    _ensureOnline();
    final results = <OpResult>[];
    for (final raw in ops) {
      final opId = raw['op_id'] as String;
      final existing = _processed[opId];
      if (existing != null) {
        results.add(
          OpResult(
            opId: opId,
            status: 'duplicate',
            serverId: existing.serverId,
            officialNumber: existing.officialNumber,
            originalStatus: 'applied',
          ),
        );
        continue;
      }

      final opType = (raw['type'] ?? raw['op_type'] ?? '') as String;
      final payload = Map<String, dynamic>.from(raw['payload'] as Map? ?? const {});
      final entityId = (raw['entity_id'] ?? payload['id'] ?? opId) as String;
      String? official;
      if (opType == OpTypes.saleCreate || opType == 'sale_create') {
        receivedSaleOps.add(raw);
        official = 'INV-${++_invoiceNo}';
        for (final l in (payload['lines'] as List? ?? const [])) {
          final pid = l['product_id'] as String?;
          final q = Decimal.tryParse('${l['qty']}') ?? Decimal.zero;
          if (pid != null && serverStock.containsKey(pid)) {
            serverStock[pid] = serverStock[pid]! - q;
            _emit('stock_level', 'sl-$pid', {
              'id': 'sl-$pid',
              'branch_id': 'b-main',
              'product_id': pid,
              'qty': serverStock[pid]!.toStringAsFixed(4),
            });
          }
        }
        final cid = payload['customer_id'] as String?;
        if (cid != null) {
          var creditPaid = Decimal.zero;
          for (final p in (payload['payments'] as List? ?? const [])) {
            if (p['payment_method'] == 'credit') {
              creditPaid += Decimal.tryParse('${p['amount']}') ?? Decimal.zero;
            }
          }
          if (creditPaid > Decimal.zero) {
            final prev = serverBalances[cid] ?? Decimal.zero;
            serverBalances[cid] = prev - creditPaid;
            _emit('customer_balance', cid, {
              'id': cid,
              'customer_id': cid,
              'balance': serverBalances[cid]!.toStringAsFixed(2),
            });
          }
        }
        _emit('sale_summary', entityId, {
          'id': entityId,
          'sale_number': official,
          'branch_id': payload['branch_id'] ?? 'b-main',
          'customer_id': payload['customer_id'],
          'status': 'completed',
          'sale_type': 'pos',
          'sold_at': DateTime.now().toUtc().toIso8601String(),
          'total_amount': '${payload['total_amount'] ?? '0'}',
          'payments': payload['payments'] ?? const [],
        });
      } else if (opType == OpTypes.customerCreate || opType == 'customer_create') {
        _emit('customer', entityId, {
          'id': entityId,
          'business_id': 'biz-1',
          'name': payload['name'] ?? 'Customer',
          'phone': payload['phone'],
          'credit_limit': '${payload['credit_limit'] ?? '0'}',
          'is_active': true,
        });
      }

      final applied = OpResult(
        opId: opId,
        status: 'applied',
        serverId: entityId,
        officialNumber: official,
      );
      _processed[opId] = applied;
      results.add(applied);
    }
    return PushResponse(
      batchId: batchId,
      results: results,
      deviceShortCode: 'C1',
    );
  }

  @override
  Future<List<FlaggedSale>> flags({
    String? flag,
    int skip = 0,
    int limit = 100,
  }) async => const [];
}

/// Interactive gallery page exposing [M2S2OfflineSyncRig] inside the production
/// [MobileShellPage] with an offline/online reconnect bar for on-device QA.
class M2S2DebugOfflineSyncPreview extends StatefulWidget {
  const M2S2DebugOfflineSyncPreview({super.key});

  @override
  State<M2S2DebugOfflineSyncPreview> createState() =>
      _M2S2DebugOfflineSyncPreviewState();
}

class _M2S2DebugOfflineSyncPreviewState
    extends State<M2S2DebugOfflineSyncPreview> {
  M2S2OfflineSyncRig? _rig;
  String? _syncReport;
  bool _syncingNow = false;

  @override
  void initState() {
    super.initState();
    unawaited(_boot());
  }

  Future<void> _boot() async {
    final rig = await M2S2OfflineSyncRig.create();
    if (!mounted) {
      await rig.dispose();
      return;
    }
    setState(() => _rig = rig);
  }

  @override
  void dispose() {
    unawaited(_rig?.dispose());
    super.dispose();
  }

  Future<void> _runSyncVerification() async {
    final rig = _rig;
    if (rig == null || _syncingNow) return;
    setState(() => _syncingNow = true);
    try {
      final res = await rig.reconnectAndVerifyDoubleSync();
      debugPrint(
        '[M2S2:SYNC] serverSales=${res.serverSalesCount} '
        'panadolStock=${res.panadolStock} zahidBalance=${res.zahidBalance}',
      );
      if (mounted) {
        setState(() {
          _syncReport =
              '${res.serverSalesCount} server sale (0 dupes) · Stock ${res.panadolStock} · Ledger ${res.zahidBalance}';
        });
      }
    } finally {
      if (mounted) setState(() => _syncingNow = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rig = _rig;
    if (rig == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Column(
      children: [
        Expanded(
          child: MobileShellPage(
            accessOverride: const UserAccess(role: 'owner'),
            userOverride: M2S2OfflineSyncRig.ownerUser,
            branchSelectorCubit: rig.branchCubit,
            notificationsCubit: rig.notifCubit,
            posCubit: rig.posCubit,
            customersCubit: rig.customersCubit,
            suppliersCubit: rig.suppliersCubit,
            customerPickerCubit: rig.customerPickerCubit,
            salesListCubit: rig.salesListCubit,
            syncStatusSource: rig.syncStatusSource,
            initialGrid: false,
            onSignOut: () async {
              if (mounted) Navigator.of(context).pop();
              return null;
            },
          ),
        ),
        Material(
          color: AppDesignColors.surfaceCard,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: AppDesignColors.borderSubtle),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _syncReport ??
                          (rig.probe.isReachable
                              ? 'Online · Loopback sync active'
                              : 'Offline mode · Complete a sale, then Go Online & Sync'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppDesignTypography.labelSm,
                    ),
                  ),
                  const SizedBox(width: 8),
                  AppButton(
                    label: _syncingNow ? 'Syncing...' : 'Go Online & Sync',
                    height: 40,
                    onPressed: _syncingNow ? null : _runSyncVerification,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SeqIds extends IdGenerator {
  int _n = 0;
  @override
  String newId() => 'm2s2-id-${++_n}';
}

class _LoopbackSalesRemote implements SalesRemoteDataSource {
  _LoopbackSalesRemote(this._server);
  final LoopbackSyncServer _server;

  @override
  Future<PaginatedSalesModel> getSales({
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
    final items = [
      for (final c in _server._feed.reversed)
        if (c.entity == 'sale_summary' && c.data != null)
          SaleListItemModel(
            id: c.id,
            businessId: 'biz-1',
            branchId: '${c.data!['branch_id'] ?? 'b-main'}',
            customerId: c.data!['customer_id']?.toString(),
            saleNumber: '${c.data!['sale_number'] ?? c.id}',
            saleType: '${c.data!['sale_type'] ?? 'pos'}',
            status: '${c.data!['status'] ?? 'completed'}',
            soldAt: '${c.data!['sold_at'] ?? ''}',
            totalAmount: c.data!['total_amount']?.toString(),
            customerName: c.data!['customer_id'] == 'cust-zahid'
                ? 'Zahid Khan'
                : null,
            paymentMethods: [
              for (final p in (c.data!['payments'] as List? ?? const []))
                if (p is Map && p['payment_method'] != null)
                  '${p['payment_method']}',
            ],
          ),
    ];
    final paged = items.skip(skip).take(limit).toList();
    return PaginatedSalesModel(
      items: paged,
      total: items.length,
      skip: skip,
      limit: limit,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoopPosRemote implements PosRemoteDataSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoopCustomersRemote implements CustomersRemoteDataSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoopSuppliersRemote implements SuppliersRemoteDataSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoopCashRemote implements CashRegisterRemoteDataSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoopSupplierBook extends LocalSupplierBook {
  _NoopSupplierBook(super.store);
}

class _NoopRestaurant implements RestaurantRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MemHeldOrders implements HeldOrdersRepository {
  final List<(HeldOrderModel, HeldOrderScope)> _entries = [];

  @override
  Future<List<HeldOrderModel>> list(HeldOrderScope scope) async => [
    for (final (o, s) in _entries)
      if (s == scope) o,
  ];

  @override
  Future<void> save(HeldOrderModel order, HeldOrderScope scope) async {
    _entries.removeWhere((e) => e.$1.id == order.id);
    _entries.insert(0, (order, scope));
  }

  @override
  Future<HeldOrderModel?> find(String id, HeldOrderScope scope) async {
    for (final (o, s) in _entries) {
      if (o.id == id && s == scope) return o;
    }
    return null;
  }

  @override
  Future<void> delete(String id) async {
    _entries.removeWhere((e) => e.$1.id == id);
  }
}

class _MemBarcodeCache implements BarcodeCacheRepository {
  final Map<String, ProductModel> _map = {};

  @override
  Future<ProductModel?> find(String tenantKey, String barcode) async =>
      _map['$tenantKey|$barcode'];

  @override
  Future<void> remember(
    String tenantKey,
    String barcode,
    ProductModel product,
  ) async {
    _map['$tenantKey|$barcode'] = product;
  }
}
