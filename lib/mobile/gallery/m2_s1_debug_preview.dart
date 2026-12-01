import 'package:dartz/dartz.dart' show Either, Left, Right;
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:frantend/core/connectivity/connectivity_probe.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/identity/id_generator.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/sync/sync_status.dart';
import 'package:frantend/features/auth/data/models/user_model.dart';
import 'package:frantend/features/branches/domain/usecases/branches_usecases.dart';
import 'package:frantend/features/branches/presentation/cubit/branch_selector_cubit.dart';
import 'package:frantend/features/cash_register/data/models/cash_register_model.dart';
import 'package:frantend/features/cash_register/data/models/register_shift_model.dart';
import 'package:frantend/features/cash_register/data/models/shift_summary_model.dart';
import 'package:frantend/features/cash_register/domain/repositories/cash_register_repository.dart';
import 'package:frantend/features/cash_register/domain/usecases/cash_register_usecases.dart';
import 'package:frantend/features/customers/data/models/customer_balance_model.dart';
import 'package:frantend/features/customers/data/models/customer_model.dart'
    as cust;
import 'package:frantend/features/customers/domain/repositories/customers_repository.dart';
import 'package:frantend/features/customers/domain/usecases/customer_usecases.dart'
    as customers_uc;
import 'package:frantend/features/customers/presentation/cubit/customers_list_cubit.dart';
import 'package:frantend/features/inventory/data/models/stock_model.dart';
import 'package:frantend/features/inventory/domain/repositories/inventory_repository.dart';
import 'package:frantend/features/inventory/domain/usecases/inventory_usecases.dart';
import 'package:frantend/features/notifications/domain/usecases/notifications_usecases.dart';
import 'package:frantend/features/notifications/presentation/cubit/notifications_cubit.dart';
import 'package:frantend/features/pos/data/models/cart_item_model.dart';
import 'package:frantend/features/pos/data/models/discount_scheme_model.dart';
import 'package:frantend/features/pos/data/models/held_order_model.dart';
import 'package:frantend/features/pos/data/models/held_order_storage_mapper.dart';
import 'package:frantend/features/pos/domain/repositories/barcode_cache_repository.dart';
import 'package:frantend/features/pos/domain/repositories/held_orders_repository.dart';
import 'package:frantend/features/pos/domain/repositories/pos_repository.dart';
import 'package:frantend/features/pos/domain/usecases/pos_local_usecases.dart';
import 'package:frantend/features/pos/domain/usecases/pos_usecases.dart';
import 'package:frantend/features/pos/presentation/cubit/pos_cubit.dart';
import 'package:frantend/features/pos/presentation/cubit/pos_state.dart';
import 'package:frantend/features/sales/data/models/sale_response_model.dart';
import 'package:frantend/features/products/data/models/category_model.dart';
import 'package:frantend/features/products/data/models/paginated_products_model.dart';
import 'package:frantend/features/products/data/models/product_list_item_model.dart';
import 'package:frantend/features/products/data/models/product_model.dart';
import 'package:frantend/features/products/domain/repositories/products_repository.dart';
import 'package:frantend/features/products/domain/usecases/get_categories_usecase.dart';
import 'package:frantend/features/products/domain/usecases/get_product_by_id_usecase.dart';
import 'package:frantend/features/products/domain/usecases/get_products_usecase.dart';
import 'package:frantend/features/restaurant/domain/repositories/restaurant_repository.dart';
import 'package:frantend/features/restaurant/domain/usecases/restaurant_usecases.dart';
import 'package:frantend/features/settings/data/models/app_setting_model.dart';
import 'package:frantend/features/settings/data/models/tax_rate_model.dart';
import 'package:frantend/features/settings/domain/repositories/settings_repository.dart';
import 'package:frantend/features/settings/domain/usecases/settings_usecases.dart';
import 'package:frantend/features/suppliers/data/models/supplier_model.dart';
import 'package:frantend/features/suppliers/domain/repositories/suppliers_repository.dart';
import 'package:frantend/features/suppliers/domain/usecases/supplier_usecases.dart';
import 'package:frantend/features/suppliers/presentation/cubit/suppliers_list_cubit.dart';
import 'package:frantend/mobile/gallery/m1_s2_debug_preview.dart';
import 'package:frantend/mobile/shell/mobile_shell_page.dart';

/// Synchronous [PosCubit] subclass pre-populated on frame 1 for `kDebugMode`
/// gallery previews and widget/golden tests.
class PreviewPosCubit extends PosCubit {
  PreviewPosCubit({
    required super.getProductsUseCase,
    required super.getCategoriesUseCase,
    required super.getProductByIdUseCase,
    required super.getProductPriceUseCase,
    required super.createSaleUseCase,
    required super.getMyActiveShiftUseCase,
    required super.openShiftUseCase,
    required super.getShiftSummaryUseCase,
    required super.getRegistersUseCase,
    required super.createRegisterUseCase,
    required super.getStockBalanceUseCase,
    required super.getStockBalancesUseCase,
    required super.getTaxRatesUseCase,
    required super.getSettingsUseCase,
    required super.getDiscountSchemesUseCase,
    required super.previewSalePriceUseCase,
    required super.openTabUseCase,
    required super.addTabLinesUseCase,
    required super.fireTabUseCase,
    required super.requestTabBillUseCase,
    required super.completeTabUseCase,
    required super.getTabSaleUseCase,
    required super.getKotOrdersByTableUseCase,
    required super.resolvePosSession,
    required super.heldOrdersUseCases,
    required super.resolveBarcodeUseCase,
    required super.saleAttempts,
    required super.getCustomerUseCase,
    required super.getCustomerBalanceUseCase,
    required List<ProductListItemModel> initialProducts,
    required int totalProducts,
    required List<CategoryModel> initialCategories,
    required Map<String, String> initialPrices,
    required Map<String, String> initialStock,
    required RegisterShiftModel initialShift,
    required CashRegisterModel initialRegister,
    required List<CartItemModel> initialCart,
    required UserModel user,
  }) {
    emit(
      state.patch(
        userId: user.id,
        businessId: user.businessId ?? 'biz-1',
        branchId: user.branchId ?? 'b-main',
        businessName: user.businessSlug ?? 'Sehat Pharmacy',
        cashierName: user.name,
        canOpenShift: true,
        canCloseShift: true,
        isCheckingShift: false,
        activeShift: initialShift,
        registers: [initialRegister],
        selectedRegisterId: initialRegister.id,
        isLoadingProducts: false,
        products: initialProducts,
        productsTotal: totalProducts,
        hasMoreProducts: initialProducts.length < totalProducts,
        categories: initialCategories,
        priceCache: initialPrices,
        stockCache: initialStock,
        cartItems: initialCart,
      ),
    );
  }
}

/// Bundle of real cubits wired to in-memory preview repositories for
/// `kDebugMode` gallery previews and widget/golden tests.
class M2S1PreviewBundle {
  const M2S1PreviewBundle({
    required this.posCubit,
    required this.customersCubit,
    required this.suppliersCubit,
  });

  final PreviewPosCubit posCubit;
  final CustomersListCubit customersCubit;
  final SuppliersListCubit suppliersCubit;

  Future<void> dispose() async {
    await posCubit.close();
    await customersCubit.close();
    await suppliersCubit.close();
  }
}

/// Builds the M0/M1 6-item pharmacy preview with 3 cart items (Rs. 1,250).
PreviewPosCubit createM0PreviewPosCubit({UserModel? user}) =>
    createSeededPreviewPosCubit(totalCount: 6, seedCart: true, user: user);

/// Builds a [PreviewPosCubit] seeded with [totalCount] products (empty cart by default).
PreviewPosCubit createSeededPreviewPosCubit({
  int totalCount = 6,
  bool seedCart = false,
  UserModel? user,
}) => createM2S1PreviewBundleSync(
  itemCount: totalCount,
  seedCart: seedCart,
  user: user,
).posCubit;

/// Builds a real [CustomersListCubit] backed by sample preview customers.
CustomersListCubit createPreviewCustomersCubit() {
  final repo = _PreviewCustomersRepo();
  return CustomersListCubit(
    getCustomersUseCase: customers_uc.GetCustomersUseCase(repo),
    getCustomerBalanceUseCase: customers_uc.GetCustomerBalanceUseCase(repo),
    updateCustomerUseCase: customers_uc.UpdateCustomerUseCase(repo),
  );
}

/// Builds a real [SuppliersListCubit] backed by sample preview suppliers.
SuppliersListCubit createPreviewSuppliersCubit() {
  final repo = _PreviewSuppliersRepo();
  return SuppliersListCubit(
    getSuppliersUseCase: GetSuppliersUseCase(repo),
    getSupplierBalanceUseCase: GetSupplierBalanceUseCase(repo),
    updateSupplierUseCase: UpdateSupplierUseCase(repo),
    deleteSupplierUseCase: DeleteSupplierUseCase(repo),
    createSupplierUseCase: CreateSupplierUseCase(repo),
  );
}

/// Synchronous factory returning real [PosCubit], [CustomersListCubit], and
/// [SuppliersListCubit] backed by in-memory catalogs (6 items or 5,000 items).
M2S1PreviewBundle createM2S1PreviewBundleSync({
  int itemCount = 6,
  bool seedCart = false,
  UserModel? user,
}) {
  final effectiveUser =
      user ??
      const UserModel(
        id: 'owner-1',
        email: 'saeed@sehat.pk',
        name: 'Saeed Ahmed',
        role: 'owner',
        businessId: 'biz-1',
        branchId: 'b-main',
        businessSlug: 'Sehat Pharmacy',
      );
  final branchId = effectiveUser.branchId ?? 'b-main';

  const categories = [
    CategoryModel(id: 'cat-med', businessId: 'biz-1', name: 'Medicines'),
    CategoryModel(id: 'cat-baby', businessId: 'biz-1', name: 'Baby Care'),
    CategoryModel(id: 'cat-surg', businessId: 'biz-1', name: 'Surgical'),
    CategoryModel(id: 'cat-pers', businessId: 'biz-1', name: 'Personal Care'),
  ];

  final products = <ProductListItemModel>[];
  final priceMap = <String, Decimal>{};
  final stocks = <StockBalanceModel>[];
  final initialPriceCache = <String, String>{};
  final initialStockCache = <String, String>{};
  final token = PosCubitBase.priceTokenOf(null, null);

  if (itemCount <= 6) {
    const base = [
      (
        'prod-panadol',
        'Panadol Extra 500mg',
        'Strip of 10',
        'cat-med',
        'Medicines',
        45,
        120,
      ),
      (
        'prod-dettol',
        'Dettol Antiseptic',
        '250ml Bottle',
        'cat-pers',
        'Personal Care',
        320,
        35,
      ),
      (
        'prod-brufen',
        'Brufen Oral Syrup',
        '120ml Suspension',
        'cat-med',
        'Medicines',
        110,
        4,
      ),
      (
        'prod-disprin',
        'Disprin 300mg Soluble',
        'Strip of 10',
        'cat-med',
        'Medicines',
        35,
        200,
      ),
      (
        'prod-polyfax',
        'Polyfax Eye Ointment',
        '6g Tube',
        'cat-surg',
        'Surgical',
        85,
        42,
      ),
      (
        'prod-augmentin',
        'Augmentin 625mg',
        'Hospital Pack',
        'cat-med',
        'Medicines',
        12450,
        18,
      ),
    ];
    for (final row in base) {
      products.add(
        ProductListItemModel(
          id: row.$1,
          businessId: 'biz-1',
          name: row.$2,
          nameSecondary: row.$3,
          categoryId: row.$4,
          categoryName: row.$5,
          productType: 'standard',
          trackingType: 'quantity',
        ),
      );
      priceMap[row.$1] = Decimal.fromInt(row.$6);
      initialPriceCache['$token|${row.$1}'] = '${row.$6}';
      initialStockCache[row.$1] = '${row.$7}';
      stocks.add(
        StockBalanceModel(
          productId: row.$1,
          branchId: branchId,
          currentQty: '${row.$7}',
        ),
      );
    }
  } else {
    const names = [
      ('Panadol Extra', 'Strip of 10'),
      ('Brufen Syrup', '120ml Bottle'),
      ('Dettol Antiseptic', '250ml Bottle'),
      ('Polyfax Ointment', '6g Tube'),
      ('Calpol Suspension', '60ml Bottle'),
      ('Augmentin Box', 'Hospital Pack'),
    ];
    for (var i = 0; i < itemCount; i++) {
      final cat = categories[i % categories.length];
      final sample = names[i % names.length];
      final id = 'prod-${i + 1}';
      final priceVal = 45 + ((i * 35) % 900);
      final qtyVal = i % 11 == 0 ? 3 : 20 + (i % 150);
      products.add(
        ProductListItemModel(
          id: id,
          businessId: 'biz-1',
          name: '${sample.$1} #${i + 1}',
          nameSecondary: sample.$2,
          sku: 'SKU-${1000 + i}',
          categoryId: cat.id,
          categoryName: cat.name,
          productType: 'standard',
          trackingType: 'quantity',
        ),
      );
      priceMap[id] = Decimal.fromInt(priceVal);
      if (i < PosCubitBase.productPageSize) {
        initialPriceCache['$token|$id'] = '$priceVal';
        initialStockCache[id] = '$qtyVal';
      }
      stocks.add(
        StockBalanceModel(
          productId: id,
          branchId: branchId,
          currentQty: '$qtyVal',
        ),
      );
    }
  }

  final productsRepo = _PreviewProductsRepo(
    products,
    categories,
    effectiveUser,
  );
  final posRepo = _PreviewPosRepo(priceMap, branchId, products);
  final invRepo = _PreviewInventoryRepo(stocks);
  final cashRepo = _PreviewCashRepo(branchId);
  final settingsRepo = _PreviewSettingsRepo();
  final authLocal = DebugPreviewAuthLocal(effectiveUser);
  final probe = _OnlineConnectivityProbe();
  final noopRest = _NoopRestaurantRepo();
  final idGen = _PreviewIdGen();
  final priceUseCase = GetProductPriceUseCase(posRepo);
  final getProductById = GetProductByIdUseCase(productsRepo);

  final register = CashRegisterModel(
    id: 'reg-1',
    branchId: branchId,
    name: 'Main counter',
  );
  final shift = RegisterShiftModel(
    id: 'shift-1',
    cashRegisterId: 'reg-1',
    branchId: branchId,
    status: 'open',
  );
  // Seed 3 distinct items summing Rs. 1,250 for M0/M1 preview parity.
  final initialCart = seedCart && products.length >= 3
      ? [
          CartItemModel(
            productId: products[0].id,
            productName: products[0].name,
            unitPrice: Decimal.fromInt(45),
            qty: Decimal.one,
          ),
          CartItemModel(
            productId: products[1].id,
            productName: products[1].name,
            unitPrice: Decimal.fromInt(320),
            qty: Decimal.one,
          ),
          CartItemModel(
            productId: products[2].id,
            productName: products[2].name,
            unitPrice: Decimal.fromInt(885),
            qty: Decimal.one,
          ),
        ]
      : const <CartItemModel>[];

  final custRepo = _PreviewCustomersRepo();
  final posCubit = PreviewPosCubit(
    getProductsUseCase: GetProductsUseCase(productsRepo),
    getCategoriesUseCase: GetCategoriesUseCase(productsRepo),
    getProductByIdUseCase: getProductById,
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
      idGen,
    ),
    resolveBarcodeUseCase: ResolveBarcodeUseCase(
      _MemBarcodeCache(),
      LookupBarcodeUseCase(posRepo),
      getProductById,
    ),
    saleAttempts: SaleAttemptTracker(idGen),
    getCustomerUseCase: customers_uc.GetCustomerUseCase(custRepo),
    getCustomerBalanceUseCase: customers_uc.GetCustomerBalanceUseCase(custRepo),
    initialProducts: products.take(PosCubitBase.productPageSize).toList(),
    totalProducts: products.length,
    initialCategories: categories,
    initialPrices: initialPriceCache,
    initialStock: initialStockCache,
    initialShift: shift,
    initialRegister: register,
    initialCart: initialCart,
    user: effectiveUser,
  );

  return M2S1PreviewBundle(
    posCubit: posCubit,
    customersCubit: createPreviewCustomersCubit(),
    suppliersCubit: createPreviewSuppliersCubit(),
  );
}

/// Debug-only shell preview launching [MobileShellPage] with 5,000 products,
/// paginated scroll, real qty calculator -> cart, suppliers, and customers.
class M2S1Debug5kShellPreview extends StatefulWidget {
  const M2S1Debug5kShellPreview({super.key});

  @override
  State<M2S1Debug5kShellPreview> createState() =>
      _M2S1Debug5kShellPreviewState();
}

class _M2S1Debug5kShellPreviewState extends State<M2S1Debug5kShellPreview> {
  static const _ownerUser = UserModel(
    id: 'owner-1',
    email: 'saeed@sehat.pk',
    name: 'Saeed Ahmed',
    role: 'owner',
    businessId: 'biz-1',
    branchId: 'b-main',
    businessSlug: 'Sehat Pharmacy',
  );

  late final BranchSelectorCubit _branchCubit;
  late final NotificationsCubit _notifCubit;
  late final M2S1PreviewBundle _bundle = createM2S1PreviewBundleSync(
    itemCount: 5000,
    seedCart: false,
    user: _ownerUser,
  );

  @override
  void initState() {
    super.initState();
    _branchCubit = BranchSelectorCubit(
      BranchesUseCases(const DebugPreviewBranchesRepo(true)),
      DebugPreviewAuthLocal(_ownerUser),
    )..startSession();

    _notifCubit = NotificationsCubit(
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
      authLocalDataSource: DebugPreviewAuthLocal(_ownerUser),
    )..startSession();
  }

  @override
  void dispose() {
    _branchCubit.close();
    _notifCubit.close();
    _bundle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MobileShellPage(
      accessOverride: const UserAccess(role: 'owner'),
      userOverride: _ownerUser,
      branchSelectorCubit: _branchCubit,
      notificationsCubit: _notifCubit,
      posCubit: _bundle.posCubit,
      customersCubit: _bundle.customersCubit,
      suppliersCubit: _bundle.suppliersCubit,
      syncStatusSource: const StubSyncStatusSource(
        SyncStatus(isOnline: true, pending: 0),
      ),
      initialGrid: false,
      onSignOut: () async {
        if (mounted) Navigator.of(context).pop();
        return null;
      },
    );
  }
}

class _OnlineConnectivityProbe implements ConnectivityProbe {
  @override
  ReachabilityStatus get current => ReachabilityStatus.online;

  @override
  bool get isReachable => true;

  @override
  Future<ReachabilityStatus> check() async => ReachabilityStatus.online;

  @override
  void start() {}

  @override
  void stop() {}

  @override
  void dispose() {}

  @override
  Stream<ReachabilityStatus> get status => const Stream.empty();
}

class _PreviewIdGen extends IdGenerator {
  int _seq = 0;
  @override
  String newId() => 'preview-id-${++_seq}';
}

class _PreviewProductsRepo implements ProductsRepository {
  _PreviewProductsRepo(this._items, this._categories, this._user);
  final List<ProductListItemModel> _items;
  final List<CategoryModel> _categories;
  final UserModel _user;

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
    final q = search?.trim().toLowerCase() ?? '';
    final filtered = _items.where((p) {
      if (categoryId != null && p.categoryId != categoryId) return false;
      if (q.isNotEmpty &&
          !p.name.toLowerCase().contains(q) &&
          !(p.sku?.toLowerCase().contains(q) ?? false)) {
        return false;
      }
      return true;
    }).toList();
    final slice = filtered.skip(skip).take(limit).toList();
    return Right(
      PaginatedProductsModel(
        items: slice,
        total: filtered.length,
        skip: skip,
        limit: limit,
      ),
    );
  }

  @override
  Future<Either<Failure, List<CategoryModel>>> getCategories({
    String? parentId,
  }) async => Right(_categories);

  @override
  Future<Either<Failure, ProductModel>> getProductById(String id) async {
    final item = _items.firstWhere(
      (e) => e.id == id,
      orElse: () => _items.first,
    );
    return Right(
      ProductModel(
        id: item.id,
        businessId: _user.businessId ?? 'biz-1',
        name: item.name,
        sku: item.sku,
        imageUrl: item.imageUrl,
        productType: item.productType,
        trackingType: item.trackingType,
        isTaxExempt: item.isTaxExempt,
        taxRateId: item.taxRateId,
        nameSecondary: item.nameSecondary,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PreviewPosRepo implements PosRepository {
  _PreviewPosRepo(this._prices, this._branchId, this._items);
  final Map<String, Decimal> _prices;
  final String _branchId;
  final List<ProductListItemModel> _items;
  int _counter = 0;

  @override
  Future<Either<Failure, List<CashRegisterModel>>> getRegisters({
    String? branchId,
  }) async => Right([
    CashRegisterModel(
      id: 'reg-1',
      branchId: branchId ?? _branchId,
      name: 'Main counter',
    ),
  ]);

  @override
  Future<Either<Failure, ProductModel>> getProductByBarcode(
    String barcode,
  ) async {
    final trimmed = barcode.trim();
    ProductListItemModel? match;
    if (trimmed == '8901234567890' && _items.isNotEmpty) {
      match = _items[0];
    } else if (trimmed == '8901234567891' && _items.length > 1) {
      match = _items[1];
    } else {
      for (final p in _items) {
        if ((p.sku ?? '').toLowerCase() == trimmed.toLowerCase()) {
          match = p;
          break;
        }
      }
    }
    if (match == null) {
      return const Left(NotFoundFailure('Barcode not found'));
    }
    return Right(
      ProductModel(
        id: match.id,
        businessId: 'biz-1',
        name: match.name,
        sku: match.sku,
        imageUrl: match.imageUrl,
        productType: match.productType,
        trackingType: match.trackingType,
        isTaxExempt: match.isTaxExempt,
        taxRateId: match.taxRateId,
        nameSecondary: match.nameSecondary,
      ),
    );
  }

  @override
  Future<Either<Failure, SaleResponseModel>> createSale(
    Map<String, dynamic> body,
  ) async {
    _counter++;
    final lines = (body['lines'] as List? ?? const []);
    final payments = (body['payments'] as List? ?? const []);
    var total = Decimal.zero;
    for (final l in lines) {
      final qty = Decimal.tryParse('${l['qty']}') ?? Decimal.one;
      final unit = Decimal.tryParse('${l['unit_price']}') ?? Decimal.zero;
      total += qty * unit;
    }
    return Right(
      SaleResponseModel(
        id: 'preview-sale-$_counter',
        saleNumber: 'D001-${_counter.toString().padLeft(4, '0')}',
        branchId: _branchId,
        saleType: 'pos',
        saleStatus: 'completed',
        totalAmount: total.toStringAsFixed(2),
        offline: true,
        payments: [
          for (var i = 0; i < payments.length; i++)
            SalePaymentModel(
              id: 'p-$i',
              paymentMethod: '${payments[i]['payment_method']}',
              amount: '${payments[i]['amount']}',
              tenderedAmount: payments[i]['tendered_amount']?.toString(),
            ),
        ],
      ),
    );
  }

  @override
  Future<Either<Failure, Decimal?>> getProductPrice(
    String productId,
    String? variationId, {
    Decimal? qty,
    String? priceListId,
    String? customerId,
  }) async => Right(_prices[productId] ?? Decimal.fromInt(100));

  @override
  Future<Either<Failure, List<DiscountSchemeModel>>>
  getDiscountSchemes() async => const Right([]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PreviewInventoryRepo implements InventoryRepository {
  _PreviewInventoryRepo(this._balances);
  final List<StockBalanceModel> _balances;

  @override
  Future<Either<Failure, List<StockBalanceModel>>> getStockBalances({
    required String branchId,
    List<String>? productIds,
  }) async => Right(_balances);

  @override
  Future<Either<Failure, StockBalanceModel>> getStockBalance({
    required String branchId,
    required String productId,
    String? variationId,
  }) async {
    return Right(
      _balances.firstWhere(
        (b) => b.productId == productId,
        orElse: () => StockBalanceModel(
          productId: productId,
          branchId: branchId,
          currentQty: '50',
        ),
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PreviewCashRepo implements CashRegisterRepository {
  _PreviewCashRepo(this._branchId);
  final String _branchId;

  @override
  Future<Either<Failure, List<CashRegisterModel>>> getRegisters({
    String? branchId,
  }) async => Right([
    CashRegisterModel(
      id: 'reg-1',
      branchId: branchId ?? _branchId,
      name: 'Main counter',
    ),
  ]);

  @override
  Future<Either<Failure, RegisterShiftModel?>> getMyActiveShift() async =>
      Right(
        RegisterShiftModel(
          id: 'shift-1',
          cashRegisterId: 'reg-1',
          branchId: _branchId,
          status: 'open',
        ),
      );

  @override
  Future<Either<Failure, ShiftSummaryModel>> getShiftSummary(
    String shiftId,
  ) async => const Right(ShiftSummaryModel(shiftId: 'shift-1'));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PreviewSettingsRepo implements SettingsRepository {
  @override
  Future<Either<Failure, List<TaxRateModel>>> getTaxRates() async =>
      const Right([]);

  @override
  Future<Either<Failure, List<AppSettingModel>>> getSettings({
    String? branchId,
  }) async => const Right([]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PreviewCustomersRepo implements CustomersRepository {
  static const _customers = [
    cust.CustomerModel(
      id: 'cust-1',
      businessId: 'biz-1',
      name: 'Zahid Khan',
      phone: '0300 4128910',
      city: 'Lahore',
      creditLimit: '5000',
    ),
    cust.CustomerModel(
      id: 'cust-2',
      businessId: 'biz-1',
      name: 'Al-Madina Pharmacy',
      phone: '0321 7781234',
      city: 'Gulberg III',
      creditLimit: '25000',
    ),
  ];

  @override
  Future<Either<Failure, List<cust.CustomerModel>>> getCustomers({
    String? search,
  }) async {
    final q = search?.trim().toLowerCase() ?? '';
    if (q.isEmpty) return const Right(_customers);
    return Right(
      _customers.where((c) => c.name.toLowerCase().contains(q)).toList(),
    );
  }

  @override
  Future<Either<Failure, CustomerBalanceModel>> getCustomerBalance(
    String customerId, {
    String? branchId,
  }) async => Right(
    CustomerBalanceModel(
      customerId: customerId,
      balance: customerId == 'cust-1' ? '14500' : '670',
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PreviewSuppliersRepo implements SuppliersRepository {
  static const _suppliers = [
    SupplierModel(
      id: 'sup-1',
      businessId: 'biz-1',
      name: 'Getz Pharma Distributors',
      phone: '042 35781200',
      city: 'Lahore',
    ),
    SupplierModel(
      id: 'sup-2',
      businessId: 'biz-1',
      name: 'Martin Dow Supply',
      phone: '0301 8459921',
      city: 'Mall Road',
    ),
  ];

  @override
  Future<Either<Failure, List<SupplierModel>>> getSuppliers() async =>
      const Right(_suppliers);

  @override
  Future<Either<Failure, SupplierBalanceModel>> getSupplierBalance(
    String supplierId, {
    String? branchId,
  }) async => Right(
    SupplierBalanceModel(
      supplierId: supplierId,
      balance: supplierId == 'sup-1' ? '48200' : '12500',
    ),
  );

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
  @override
  Future<ProductModel?> find(String tenantKey, String barcode) async => null;

  @override
  Future<void> remember(String t, String b, ProductModel p) async {}
}

class _NoopRestaurantRepo implements RestaurantRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
