import 'dart:async';
import 'package:dartz/dartz.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/data_changes/data_change_bus.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/tax/tax_settings.dart';
import 'package:frantend/core/connectivity/connectivity_probe.dart';
import 'package:frantend/core/identity/id_generator.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:frantend/features/auth/data/models/user_model.dart';
import 'package:frantend/features/cash_register/domain/usecases/cash_register_usecases.dart';
import 'package:frantend/features/customers/domain/usecases/customer_usecases.dart'
    as customers_uc;
import 'package:frantend/features/inventory/data/models/stock_model.dart';
import 'package:frantend/features/inventory/domain/usecases/inventory_usecases.dart';
import 'package:frantend/features/customers/data/models/customer_balance_model.dart';
import 'package:frantend/features/pos/data/models/cart_item_model.dart';
import 'package:frantend/features/pos/data/models/customer_model.dart';
import 'package:frantend/features/pos/data/models/discount_scheme_model.dart';
import 'package:frantend/features/products/data/models/category_model.dart';
import 'package:frantend/features/products/data/models/paginated_products_model.dart';
import 'package:frantend/features/settings/data/models/app_setting_model.dart';
import 'package:frantend/features/pos/data/models/held_order_model.dart';
import 'package:frantend/features/pos/data/models/held_order_storage_mapper.dart';
import 'package:frantend/features/pos/data/models/payment_line_model.dart';
import 'package:frantend/features/pos/data/models/register_shift_model.dart';
import 'package:frantend/features/pos/data/models/sale_response_model.dart';
import 'package:frantend/features/khata/domain/khata_text.dart';
import 'package:frantend/features/pos/domain/errors/pos_errors.dart';
import 'package:frantend/features/pos/domain/repositories/barcode_cache_repository.dart';
import 'package:frantend/features/pos/domain/repositories/held_orders_repository.dart';
import 'package:frantend/features/pos/domain/usecases/pos_local_usecases.dart';
import 'package:frantend/features/pos/domain/usecases/pos_usecases.dart';
import 'package:frantend/features/products/data/models/product_model.dart';
import 'package:frantend/features/pos/presentation/cubit/pos_cubit.dart';
import 'package:frantend/features/products/domain/usecases/get_categories_usecase.dart';
import 'package:frantend/features/products/domain/usecases/get_product_by_id_usecase.dart';
import 'package:frantend/features/products/domain/usecases/get_products_usecase.dart';
import 'package:frantend/features/restaurant/domain/usecases/restaurant_usecases.dart';
import 'package:frantend/features/settings/data/models/tax_rate_model.dart';
import 'package:frantend/features/settings/domain/usecases/settings_usecases.dart';
import 'package:frantend/mobile/features/pos/mobile_payment_sheet.dart';

class _Products extends Fake implements GetProductsUseCase {
  @override
  Future<Either<Failure, PaginatedProductsModel>> call({
    String? categoryId,
    String? brandId,
    bool? isActive,
    String? search,
    bool? needsAttention,
    int skip = 0,
    int limit = 50,
  }) async => const Right(PaginatedProductsModel(total: 0, skip: 0, limit: 60));
}

class _Categories extends Fake implements GetCategoriesUseCase {
  @override
  Future<Either<Failure, List<CategoryModel>>> call({String? parentId}) async =>
      const Right([]);
}

class _ProductById extends Fake implements GetProductByIdUseCase {}

class _Barcode extends Fake implements LookupBarcodeUseCase {}

class _Price extends Fake implements GetProductPriceUseCase {
  Decimal? price;
  bool fail = false;

  @override
  Future<Either<Failure, Decimal?>> call(
    String p,
    String? v, {
    Decimal? qty,
    String? priceListId,
    String? customerId,
  }) async => fail ? const Left(ServerFailure('x')) : Right(price);
}

class _CreateSale extends Fake implements CreateSaleUseCase {
  final bodies = <Map<String, dynamic>>[];
  bool fail = false;
  Failure? failWith;

  @override
  Future<Either<Failure, SaleResponseModel>> call(
    Map<String, dynamic> body,
  ) async {
    bodies.add(body);
    if (failWith != null) return Left(failWith!);
    if (fail) return const Left(ServerFailure('boom'));
    return Right(
      SaleResponseModel(
        id: body['id'] as String,
        branchId: 'b1',
        saleType: 'pos',
        saleStatus: 'completed',
      ),
    );
  }
}

class _MyShift extends Fake implements GetMyActiveShiftUseCase {
  RegisterShiftModel? shift;

  @override
  Future<Either<Failure, RegisterShiftModel?>> call() async => Right(shift);
}

class _OpenShift extends Fake implements OpenShiftUseCase {
  Either<Failure, RegisterShiftModel> result = const Left(
    ServerFailure('Register is already in use'),
  );

  @override
  Future<Either<Failure, RegisterShiftModel>> call(
    Map<String, dynamic> body,
  ) async => result;
}

class _Summary extends Fake implements GetShiftSummaryUseCase {
  @override
  Future<Either<Failure, ShiftSummaryModel>> call(String shiftId) async =>
      const Left(ServerFailure('no summary'));
}

class _Registers extends Fake implements GetRegistersUseCase {
  @override
  Future<Either<Failure, List<CashRegisterModel>>> call({
    String? branchId,
  }) async =>
      const Right([CashRegisterModel(id: 'r1', branchId: 'b1', name: 'Main')]);
}

class _CreateRegister extends Fake implements CreateRegisterUseCase {}

class _Stock extends Fake implements GetStockBalanceUseCase {}

class _Stocks extends Fake implements GetStockBalancesUseCase {
  @override
  Future<Either<Failure, List<StockBalanceModel>>> call({
    required String branchId,
    List<String>? productIds,
  }) async => const Right([]);
}

class _Tax extends Fake implements GetTaxRatesUseCase {
  List<TaxRateModel> rates = [];

  @override
  Future<Either<Failure, List<TaxRateModel>>> call() async => Right(rates);
}

class _Settings extends Fake implements GetSettingsUseCase {
  @override
  Future<Either<Failure, List<AppSettingModel>>> call({
    String? branchId,
  }) async => const Right([]);
}

class _Schemes extends Fake implements GetDiscountSchemesUseCase {
  @override
  Future<Either<Failure, List<DiscountSchemeModel>>> call() async =>
      const Right([]);
}

class _Preview extends Fake implements PreviewSalePriceUseCase {}

class _OpenTab extends Fake implements OpenTabUseCase {}

class _AddLines extends Fake implements AddTabLinesUseCase {}

class _Fire extends Fake implements FireTabUseCase {}

class _Bill extends Fake implements RequestTabBillUseCase {}

class _Complete extends Fake implements CompleteTabUseCase {}

class _GetTab extends Fake implements GetTabSaleUseCase {}

class _Kot extends Fake implements GetKotOrdersByTableUseCase {}

class _Auth extends Fake implements AuthLocalDataSource {
  @override
  Future<UserModel?> getCachedUser() async => const UserModel(
    id: 'u1',
    name: 'Cashier',
    role: 'cashier',
    businessId: 't1',
    branchId: 'b1',
    permissionKeys: ['sales.create', 'shifts.open'],
  );
}

class _MemoryHeldRepo implements HeldOrdersRepository {
  final rows = <String, (HeldOrderModel, HeldOrderScope?)>{};

  @override
  Future<void> save(HeldOrderModel order, HeldOrderScope scope) async {
    rows[order.id] = (order, scope);
  }

  @override
  Future<List<HeldOrderModel>> list(HeldOrderScope scope) async => [
    for (final r in rows.values)
      if (r.$2 == scope) r.$1,
  ];

  @override
  Future<HeldOrderModel?> find(String id, HeldOrderScope scope) async {
    final r = rows[id];
    return r != null && r.$2 == scope ? r.$1 : null;
  }

  @override
  Future<void> delete(String id) async => rows.remove(id);
}

class _MemoryBarcodeCache implements BarcodeCacheRepository {
  @override
  Future<ProductModel?> find(String tenantKey, String barcode) async => null;

  @override
  Future<void> remember(String t, String b, ProductModel p) async {}
}

class _GetCustomer extends Fake implements customers_uc.GetCustomerUseCase {
  @override
  Future<Either<Failure, CustomerModel>> call(String id) async =>
      const Left(ServerFailure('offline'));
}

class _GetBalance extends Fake
    implements customers_uc.GetCustomerBalanceUseCase {
  @override
  Future<Either<Failure, CustomerBalanceModel>> call(
    String customerId, {
    String? branchId,
  }) async => const Left(ServerFailure('offline'));
}

class _Rig {
  _Rig() {
    cubit = PosCubit(
      getProductsUseCase: _Products(),
      getCategoriesUseCase: _Categories(),
      getProductByIdUseCase: _ProductById(),
      getProductPriceUseCase: price,
      createSaleUseCase: createSale,
      getMyActiveShiftUseCase: myShift,
      openShiftUseCase: openShift,
      getShiftSummaryUseCase: _Summary(),
      getRegistersUseCase: _Registers(),
      createRegisterUseCase: _CreateRegister(),
      getStockBalanceUseCase: _Stock(),
      getStockBalancesUseCase: _Stocks(),
      getTaxRatesUseCase: tax,
      getSettingsUseCase: _Settings(),
      getDiscountSchemesUseCase: _Schemes(),
      previewSalePriceUseCase: _Preview(),
      openTabUseCase: _OpenTab(),
      addTabLinesUseCase: _AddLines(),
      fireTabUseCase: _Fire(),
      requestTabBillUseCase: _Bill(),
      completeTabUseCase: _Complete(),
      getTabSaleUseCase: _GetTab(),
      getKotOrdersByTableUseCase: _Kot(),
      resolvePosSession: ResolvePosSessionUseCase(
        _Auth(),
        FixedConnectivityProbe(),
      ),
      heldOrdersUseCases: HeldOrdersUseCases(held, price, UuidIdGenerator()),
      resolveBarcodeUseCase: ResolveBarcodeUseCase(
        _MemoryBarcodeCache(),
        _Barcode(),
        _ProductById(),
      ),
      saleAttempts: SaleAttemptTracker(UuidIdGenerator()),
      getCustomerUseCase: _GetCustomer(),
      getCustomerBalanceUseCase: _GetBalance(),
      taxSettingsChanges: taxChanges.stream,
      dataChanges: bus,
    );
  }

  final bus = DataChangeBus();
  final taxChanges = StreamController<TaxSettings>.broadcast();
  final price = _Price();
  final createSale = _CreateSale();
  final myShift = _MyShift();
  final openShift = _OpenShift();
  final tax = _Tax();
  final held = _MemoryHeldRepo();
  late final PosCubit cubit;
}

const _shift = RegisterShiftModel(id: 's1', cashRegisterId: 'r1');

CartItemModel _item({String id = 'p1', String price = '100'}) => CartItemModel(
  productId: id,
  productName: 'Item $id',
  unitPrice: Decimal.parse(price),
  qty: Decimal.one,
);

PaymentLineModel _cash(String v) => PaymentLineModel(
  paymentMethod: PaymentMethods.cash,
  amount: Decimal.parse(v),
);

void main() {
  late _Rig rig;

  test('tax settings change bumps taxRevision and re-prices lines', () async {
    rig.myShift.shift = _shift;
    await rig.cubit.init();
    rig.cubit.addItemsForTest([_item()]);
    final before = rig.cubit.state.taxRevision;
    rig.taxChanges.add(const TaxSettings(includeTax: true));
    await Future<void>.delayed(Duration.zero);
    expect(rig.cubit.state.taxRevision, greaterThan(before));
  });


  setUp(() => rig = _Rig());
  tearDown(() async {
    await rig.cubit.close();
    await rig.taxChanges.close();
  });

  Future<void> start({bool withShift = true}) async {
    rig.myShift.shift = withShift ? _shift : null;
    await rig.cubit.init();
    rig.cubit.addItemsForTest([_item()]);
  }

  group('shift gate', () {
    test('submitSale hard-fails with no active shift', () async {
      await start(withShift: false);
      await expectLater(
        rig.cubit.submitSale([_cash('100')]),
        throwsA(isA<ShiftRequiredException>()),
      );
      expect(rig.createSale.bodies, isEmpty);
    });

    test('submitSale works once a shift is open', () async {
      await start();
      final sale = await rig.cubit.submitSale([_cash('100')]);
      expect(sale.saleStatus, 'completed');
      expect(rig.createSale.bodies.single['register_shift_id'], 's1');
    });

    test('no_open_shift from the server drops the stale shift', () async {
      await start();
      // The device still shows a shift; the server knows it was closed.
      rig.createSale.failWith = const ServerFailure('words', 'no_open_shift');
      await expectLater(
        rig.cubit.submitSale([_cash('100')]),
        throwsA(isA<ShiftRequiredException>().having(
          (e) => e.message,
          'message',
          ShiftRequiredException.needsShift,
        )),
      );
      expect(rig.cubit.state.activeShift, isNull);
      expect(rig.cubit.state.isSubmittingSale, isFalse);
      expect(rig.cubit.state.cartItems, hasLength(1), reason: 'cart kept');
    });

    test("shift_not_yours looks up the user's own shift", () async {
      await start();
      rig.createSale.failWith =
          const PermissionDeniedFailure('words', 'shift_not_yours');
      rig.myShift.shift =
          const RegisterShiftModel(id: 'mine', cashRegisterId: 'r1');
      await expectLater(
        rig.cubit.submitSale([_cash('100')]),
        throwsA(isA<ShiftRequiredException>().having(
          (e) => e.message,
          'message',
          ShiftRequiredException.notYours,
        )),
      );
      expect(rig.cubit.state.activeShift?.id, 'mine');
      expect(rig.cubit.state.isSubmittingSale, isFalse);

      rig.createSale.failWith = null;
      await rig.cubit.submitSale([_cash('100')]);
      expect(rig.createSale.bodies.last['register_shift_id'], 'mine');
    });

    test('openShift surfaces the real server failure', () async {
      await start(withShift: false);
      final ok = await rig.cubit.openShift(Decimal.zero, null);
      expect(ok, isFalse);
      expect(rig.cubit.state.openShiftError, 'Register is already in use');
    });

    test('a successful openShift clears the error', () async {
      await start(withShift: false);
      await rig.cubit.openShift(Decimal.zero, null);
      rig.openShift.result = const Right(_shift);
      final ok = await rig.cubit.openShift(Decimal.zero, null);
      expect(ok, isTrue);
      expect(rig.cubit.state.openShiftError, isNull);
      expect(rig.cubit.state.activeShift?.id, 's1');
    });

    // BLK-M9-01: the server already had a shift open for this user (demo
    // seed, another device): opening returns it and the sale goes on in it,
    // on that shift's counter.
    test('an adopted server shift becomes the shift, on its counter', () async {
      await start(withShift: false);
      rig.openShift.result = const Right(
        RegisterShiftModel(id: 'srv-shift', cashRegisterId: 'r9'),
      );
      expect(await rig.cubit.openShift(Decimal.zero, null), isTrue);
      expect(rig.cubit.state.activeShift?.id, 'srv-shift');
      expect(rig.cubit.state.selectedRegisterId, 'r9');
      await rig.cubit.submitSale([_cash('100')]);
      expect(rig.createSale.bodies.single['register_shift_id'], 'srv-shift');
    });

    test('shift data changing (a pull, an adoption) updates the till quietly',
        () async {
      await start(withShift: false);
      expect(rig.cubit.state.activeShift, isNull);
      rig.myShift.shift =
          const RegisterShiftModel(id: 'srv-shift', cashRegisterId: 'r1');
      rig.bus.publish({DataTopic.shifts});
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(rig.cubit.state.activeShift?.id, 'srv-shift');
      expect(rig.cubit.state.isCheckingShift, isFalse);

      // Closed elsewhere: the till drops it.
      rig.myShift.shift = null;
      rig.bus.publish({DataTopic.shifts});
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(rig.cubit.state.activeShift, isNull);
    });

    Widget sheet(UserAccess access) => MaterialApp(
          theme: AppMobileTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: MobilePaymentSheet(posCubit: rig.cubit, userAccess: access),
          ),
        );

    testWidgets('the payment sheet shows why Open shift failed', (tester) async {
      await tester.runAsync(() => start(withShift: false));
      await tester.pumpWidget(sheet(const UserAccess(role: 'owner')));
      await tester.pump();
      expect(find.byKey(const ValueKey('open-shift-error')), findsNothing);

      await tester.tap(find.text('Open shift'));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      expect(find.text('Register is already in use'), findsOneWidget);
      expect(rig.cubit.state.activeShift, isNull);
    });

    testWidgets('without the permission the sheet says so', (tester) async {
      await tester.runAsync(() => start(withShift: false));
      await tester.pumpWidget(sheet(const UserAccess(
        role: 'cashier',
        permissionKeys: ['sales.create'],
      )));
      await tester.pump();
      expect(find.text(ShiftPolicy.noPermission), findsOneWidget);
    });
  });

  group('payments and retries', () {
    test(
      'payments that do not match the total are refused client-side',
      () async {
        await start();
        await expectLater(
          rig.cubit.submitSale([_cash('99')]),
          throwsA(isA<PaymentMismatchException>()),
        );
        expect(rig.createSale.bodies, isEmpty);
      },
    );

    test('re-tapping after a failure re-sends the SAME sale id', () async {
      await start();
      rig.createSale.fail = true;
      await expectLater(rig.cubit.submitSale([_cash('100')]), throwsException);
      await expectLater(rig.cubit.submitSale([_cash('100')]), throwsException);
      expect(rig.createSale.bodies, hasLength(2));
      expect(rig.createSale.bodies[0]['id'], rig.createSale.bodies[1]['id']);
    });

    test('a different cart after a failure gets a NEW sale id', () async {
      await start();
      rig.createSale.fail = true;
      await expectLater(rig.cubit.submitSale([_cash('100')]), throwsException);
      rig.cubit.addItemsForTest([_item(id: 'p2', price: '50')]);
      await expectLater(rig.cubit.submitSale([_cash('150')]), throwsException);
      expect(
        rig.createSale.bodies[0]['id'],
        isNot(rig.createSale.bodies[1]['id']),
      );
    });

    test('after success the next sale gets a new id', () async {
      await start();
      await rig.cubit.submitSale([_cash('100')]);
      rig.cubit.addItemsForTest([_item()]);
      await rig.cubit.submitSale([_cash('100')]);
      expect(
        rig.createSale.bodies[0]['id'],
        isNot(rig.createSale.bodies[1]['id']),
      );
    });
  });

  group('under-paid and credit sales', () {
    const customer = CustomerModel(
      id: 'c1',
      businessId: 'biz',
      name: 'Ali',
      creditLimit: '500',
    );

    PaymentLineModel credit(String v) => PaymentLineModel(
      paymentMethod: PaymentMethods.credit,
      amount: Decimal.parse(v),
    );

    test('no customer: less than the total never reaches the server', () async {
      await start();
      await expectLater(
        rig.cubit.submitSale([_cash('40')]),
        throwsA(
          isA<PaymentMismatchException>().having(
            (e) => e.message,
            'message',
            contains('less than'),
          ),
        ),
      );
      expect(rig.createSale.bodies, isEmpty);
    });

    test('with a customer: less than the total is still refused up front',
        () async {
      await start();
      await rig.cubit.selectCustomer(customer);
      await expectLater(
        rig.cubit.submitSale([_cash('40')]),
        throwsA(isA<PaymentMismatchException>()),
      );
      expect(rig.createSale.bodies, isEmpty);
    });

    test('the server refusing for the limit becomes a credit-limit exception',
        () async {
      await start();
      await rig.cubit.selectCustomer(customer);
      rig.createSale.failWith = const ServerFailure(
        'words',
        'credit_limit_exceeded',
      );
      await expectLater(
        rig.cubit.submitSale([_cash('40'), credit('60')]),
        throwsA(isA<CreditLimitExceededException>()),
      );
      expect(rig.createSale.bodies, hasLength(1));
      expect(rig.cubit.state.isSubmittingSale, isFalse);
    });

    test('"Allow anyway" resends the SAME sale with credit_override', () async {
      await start();
      await rig.cubit.selectCustomer(customer);
      rig.createSale.failWith = const ServerFailure(
        'Credit limit exceeded',
        'credit_limit_exceeded',
      );
      final payments = [_cash('40'), credit('60')];
      await expectLater(
        rig.cubit.submitSale(payments),
        throwsA(isA<CreditLimitExceededException>()),
      );

      rig.createSale.failWith = null;
      final sale = await rig.cubit.submitSale(payments, creditOverride: true);
      expect(sale.saleStatus, 'completed');

      final first = rig.createSale.bodies.first;
      final second = rig.createSale.bodies.last;
      expect(first.containsKey('credit_override'), isFalse);
      expect(second['credit_override'], isTrue);
      expect(second['id'], first['id']);
      expect(
        {...second}..remove('credit_override'),
        first,
        reason: 'nothing else changes: the credit part is sent again',
      );
      expect(second['payments'], hasLength(2));
    });

    test('an under-paid sale is refused even with the override', () async {
      await start();
      await rig.cubit.selectCustomer(customer);
      await expectLater(
        rig.cubit.submitSale([_cash('40')], creditOverride: true),
        throwsA(isA<PaymentMismatchException>()),
      );
      expect(rig.createSale.bodies, isEmpty);
    });

    test('the server refusing the override says so in plain words', () async {
      await start();
      await rig.cubit.selectCustomer(customer);
      rig.createSale.failWith = const PermissionDeniedFailure(
        'raw',
        'credit_override_forbidden',
      );
      await expectLater(
        rig.cubit.submitSale(
          [_cash('40'), credit('60')],
          creditOverride: true,
        ),
        throwsA(
          isA<PaymentMismatchException>().having(
            (e) => e.message,
            'message',
            KhataText.creditOverrideForbidden,
          ),
        ),
      );
    });

    test('the server "payment is less than total" gets plain words', () async {
      await start();
      rig.createSale.failWith = const ValidationFailure(
        'payment is less than total',
      );
      await expectLater(
        rig.cubit.submitSale([_cash('100')]),
        throwsA(
          isA<PaymentMismatchException>().having(
            (e) => e.message,
            'message',
            KhataText.underpaidNoCustomer,
          ),
        ),
      );
    });

    test('credit tender without a customer gets plain words', () async {
      await start();
      rig.createSale.failWith = const ValidationFailure(
        'customer_id is required for credit payments',
      );
      await expectLater(
        rig.cubit.submitSale([_cash('100')]),
        throwsA(
          isA<PaymentMismatchException>().having(
            (e) => e.message,
            'message',
            KhataText.underpaidNeedsCustomer,
          ),
        ),
      );
    });

    test('other server errors keep their own message', () async {
      await start();
      rig.createSale.failWith = const ServerFailure('boom');
      await expectLater(
        rig.cubit.submitSale([_cash('100')]),
        throwsA(isNot(isA<CreditLimitExceededException>())),
      );
    });
  });

  group('tax editing', () {
    test(
      'a cashier without override/tax permission cannot change line tax',
      () async {
        await start();
        rig.cubit.updateLineTaxRate(
          0,
          const TaxRateModel(id: 't', businessId: 'b', name: 'GST', rate: '17'),
        );
        expect(rig.cubit.state.cartItems.first.taxRateId, isNull);
      },
    );
  });

  group('held orders', () {
    test('labels are unique', () {
      final now = DateTime(2026, 1, 1, 14, 5, 9);
      expect(
        PosCubitCartMixin.uniqueHeldLabel(null, now, const []),
        'Order 14:05:09',
      );
      expect(
        PosCubitCartMixin.uniqueHeldLabel(null, now, const ['Order 14:05:09']),
        'Order 14:05:09 (2)',
      );
      expect(
        PosCubitCartMixin.uniqueHeldLabel('Table', now, const [
          'table',
          'Table (2)',
        ]),
        'Table (3)',
      );
    });

    test('held orders are scoped to tenant + branch + user', () async {
      await start();
      expect(await rig.cubit.holdCurrentSale(), isTrue);
      expect(rig.cubit.state.heldOrders, hasLength(1));

      // An order parked by another cashier/branch/tenant is invisible.
      final other = rig.cubit.state.heldOrders.single;
      rig.held.rows['x'] = (
        other.copyWith(id: 'x'),
        const HeldOrderScope(tenantId: 't1', branchId: 'b1', userId: 'u2'),
      );
      rig.held.rows['y'] = (
        other.copyWith(id: 'y'),
        const HeldOrderScope(tenantId: 't2', branchId: 'b1', userId: 'u1'),
      );
      await rig.cubit.loadHeldOrders();
      expect(
        rig.cubit.state.heldOrders.map((o) => o.id),
        isNot(containsAll(['x', 'y'])),
      );
      final result = await rig.cubit.resumeHeldOrder('x');
      expect(result.resumed, isFalse);
    });

    test('resume refreshes prices and reports the change', () async {
      await start();
      await rig.cubit.holdCurrentSale();
      rig.price.price = Decimal.parse('120');
      final id = rig.cubit.state.heldOrders.single.id;

      final result = await rig.cubit.resumeHeldOrder(id);

      expect(result.resumed, isTrue);
      expect(result.hasChanges, isTrue);
      expect(result.changes.single, contains('100.00 -> 120.00'));
      expect(rig.cubit.state.cartItems.single.unitPrice, Decimal.parse('120'));
    });

    test('resume keeps manual prices and warns when refresh fails', () async {
      await start();
      rig.cubit.addItemsForTest([
        _item(id: 'm', price: '10').copyWith(priceManual: true),
      ]);
      await rig.cubit.holdCurrentSale();
      rig.price.fail = true;
      final result = await rig.cubit.resumeHeldOrder(
        rig.cubit.state.heldOrders.single.id,
      );
      expect(rig.cubit.state.cartItems.last.unitPrice, Decimal.parse('10'));
      expect(result.changes.join(), contains('could not be refreshed'));
    });
  });
}
