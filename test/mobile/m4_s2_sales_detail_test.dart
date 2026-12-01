import 'package:dartz/dartz.dart' hide State;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:frantend/features/auth/data/models/user_model.dart';
import 'package:frantend/features/cash_register/data/models/register_shift_model.dart';
import 'package:frantend/features/cash_register/domain/usecases/cash_register_usecases.dart';
import 'package:frantend/features/customers/data/models/customer_model.dart';
import 'package:frantend/features/customers/domain/usecases/customer_usecases.dart';
import 'package:frantend/features/products/data/models/product_model.dart';
import 'package:frantend/features/products/domain/usecases/get_product_by_id_usecase.dart';
import 'package:frantend/features/sales/data/models/paginated_sales_model.dart';
import 'package:frantend/features/sales/data/models/sale_list_item_model.dart';
import 'package:frantend/features/sales/data/models/sale_response_model.dart';
import 'package:frantend/features/sales/domain/repositories/sales_repository.dart';
import 'package:frantend/features/sales/domain/usecases/sales_usecases.dart';
import 'package:frantend/features/sales/presentation/cubit/sale_detail_cubit.dart';
import 'package:frantend/features/sales/presentation/cubit/sales_list_cubit.dart';
import 'package:frantend/mobile/features/sales/mobile_sale_detail_page.dart';
import 'package:frantend/mobile/features/sales/mobile_sales_controller.dart';
import 'package:frantend/mobile/features/sales/mobile_sales_tab_view.dart';

class _FakeSalesRepo implements SalesRepository {
  _FakeSalesRepo(this._items, this._sale);
  final List<SaleListItemModel> _items;
  final SaleResponseModel _sale;
  bool voidCalled = false;

  @override
  Future<Either<Failure, PaginatedSalesModel>> getSales({
    String? branchId,
    String? customerId,
    String? saleType,
    String? status,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? search,
    int skip = 0,
    int limit = 20,
  }) async {
    return Right(
      PaginatedSalesModel(
        items: _items,
        total: _items.length,
        skip: skip,
        limit: limit,
      ),
    );
  }

  @override
  Future<Either<Failure, SaleResponseModel>> getSaleById(String id) async =>
      Right(_sale);

  @override
  Future<Either<Failure, SaleResponseModel>> voidSale(String id) async {
    voidCalled = true;
    return Right(_sale.copyWith(saleStatus: 'voided'));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthLocal implements AuthLocalDataSource {
  @override
  Future<UserModel?> getCachedUser() async => const UserModel(
    id: 'u1',
    name: 'Saeed',
    phone: '03001234567',
    role: 'owner',
    businessId: 'biz1',
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeGetProduct implements GetProductByIdUseCase {
  @override
  Future<Either<Failure, ProductModel>> call(String id) async =>
      const Left(ServerFailure('skip', '404'));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeGetCustomer implements GetCustomerUseCase {
  @override
  Future<Either<Failure, CustomerModel>> call(String id) async =>
      const Left(ServerFailure('skip', '404'));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeGetShift implements GetRegisterShiftByIdUseCase {
  _FakeGetShift({this.open = true});
  final bool open;

  @override
  Future<Either<Failure, RegisterShiftModel>> call(String id) async =>
      Right(
        RegisterShiftModel(
          id: id,
          cashRegisterId: 'reg1',
          branchId: 'b1',
          status: open ? 'open' : 'closed',
          openingFloat: '5000',
        ),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrap(
  Widget child, {
  double width = 390,
  double height = 844,
  double textScale = 1.0,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: Size(width, height),
      textScaler: TextScaler.linear(textScale),
    ),
    child: MaterialApp(
      theme: AppMobileTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime.now();
  final yesterday = now.subtract(const Duration(days: 1));
  final sampleItems = [
    SaleListItemModel(
      id: 's1',
      businessId: 'biz1',
      branchId: 'b1',
      saleNumber: 'INV-1001',
      saleType: 'retail',
      status: 'completed',
      soldAt: now.toIso8601String(),
      totalAmount: '1500',
      totalPaid: '1500',
      balanceDue: '0',
      customerName: 'Ali Khan',
      cashierName: 'Saeed',
      paymentMethods: const ['cash'],
    ),
    SaleListItemModel(
      id: 'local_temp_1',
      businessId: 'biz1',
      branchId: 'b1',
      saleNumber: 'OFF-001',
      saleType: 'retail',
      status: 'completed',
      soldAt: now.toIso8601String(),
      totalAmount: '450',
      totalPaid: '450',
      balanceDue: '0',
      customerName: 'Walk-in',
      paymentMethods: const ['cash'],
    ),
    SaleListItemModel(
      id: 's2',
      businessId: 'biz1',
      branchId: 'b1',
      saleNumber: 'INV-1000',
      saleType: 'credit',
      status: 'partially_paid',
      soldAt: yesterday.toIso8601String(),
      totalAmount: '3000',
      totalPaid: '1000',
      balanceDue: '2000',
      customerName: 'Zahid Medical',
      cashierName: 'Bilal',
      paymentMethods: const ['cash', 'credit'],
    ),
  ];

  final sampleSale = SaleResponseModel(
    id: 's1',
    branchId: 'b1',
    registerShiftId: 'sh1',
    saleNumber: 'INV-1001',
    saleType: 'retail',
    saleStatus: 'completed',
    soldAt: now.toIso8601String(),
    subtotal: '1500',
    totalDiscount: '0',
    totalTax: '0',
    totalAmount: '1500',
    totalPaid: '1500',
    lines: const [
      SaleLineModel(
        id: 'l1',
        productId: 'p1',
        productName: 'Panadol 500mg',
        qty: '3',
        unitPrice: '500',
        lineTotal: '1500',
      ),
    ],
    payments: const [
      SalePaymentModel(
        id: 'pay1',
        paymentMethod: 'cash',
        amount: '1500',
      ),
    ],
  );

  testWidgets('MobileSalesTabView groups by day, filters chips, and exports', (
    tester,
  ) async {
    final repo = _FakeSalesRepo(sampleItems, sampleSale);
    final cubit = SalesListCubit(
      getSalesUseCase: GetSalesUseCase(repo),
      getSaleByIdUseCase: GetSaleByIdUseCase(repo),
      getProductByIdUseCase: _FakeGetProduct(),
      authLocalDataSource: _FakeAuthLocal(),
    );
    await cubit.init();

    String? exportedFormat;
    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: MobileSalesTabView(
            cubit: cubit,
            autoInit: false,
            onExportOverride: (fmt, _) async => exportedFormat = fmt,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.text('INV-1001'), findsOneWidget);
    expect(find.text('INV-1000'), findsOneWidget);

    await tester.tap(find.text('Partial').first);
    await tester.pumpAndSettle();
    expect(find.text('INV-1000'), findsOneWidget);
    expect(find.text('INV-1001'), findsNothing);

    await tester.tap(find.byTooltip('Export sales'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share Excel (.xlsx)'));
    await tester.pumpAndSettle();
    expect(exportedFormat, 'xlsx');

    await cubit.close();
  });

  testWidgets('MobileSaleDetailPage shows items, payments, and shift-gated void', (
    tester,
  ) async {
    final repo = _FakeSalesRepo(sampleItems, sampleSale);
    final cubit = SaleDetailCubit(
      getSaleByIdUseCase: GetSaleByIdUseCase(repo),
      cancelSaleUseCase: CancelSaleUseCase(repo),
      voidSaleUseCase: VoidSaleUseCase(repo),
      getCustomerUseCase: _FakeGetCustomer(),
      getProductByIdUseCase: _FakeGetProduct(),
      getRegisterShiftByIdUseCase: _FakeGetShift(open: true),
      authLocalDataSource: _FakeAuthLocal(),
    );
    await cubit.load('s1');

    await tester.pumpWidget(
      _wrap(MobileSaleDetailPage(saleId: 's1', cubit: cubit)),
    );
    await tester.pumpAndSettle();

    expect(find.text('INV-1001'), findsOneWidget);
    expect(find.text('Panadol 500mg'), findsOneWidget);
    expect(find.text('Receipt & Share'), findsOneWidget);
    expect(find.text('Void sale'), findsOneWidget);

    await tester.tap(find.text('Void sale'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Void sale').last);
    await tester.pumpAndSettle();
    expect(repo.voidCalled, isTrue);

    await cubit.close();
  });

  test('MobileSalesLogic.groupByDay handles 10,000 rows cleanly', () {
    final many = List.generate(
      10000,
      (i) => SaleListItemModel(
        id: 's-$i',
        businessId: 'biz1',
        branchId: 'b1',
        saleNumber: 'INV-${10000 + i}',
        saleType: 'retail',
        status: 'completed',
        soldAt: now.subtract(Duration(hours: i ~/ 5)).toIso8601String(),
        totalAmount: '500',
        totalPaid: '500',
        balanceDue: '0',
      ),
    );
    final grouped = MobileSalesLogic.groupByDay(many, now: now);
    expect(grouped.length, greaterThan(10000));
  });

  testWidgets('MobileSalesTabView has zero RenderFlex overflow at 355..412dp x 1.0/1.3x', (
    tester,
  ) async {
    final repo = _FakeSalesRepo(sampleItems, sampleSale);
    final cubit = SalesListCubit(
      getSalesUseCase: GetSalesUseCase(repo),
      getSaleByIdUseCase: GetSaleByIdUseCase(repo),
      getProductByIdUseCase: _FakeGetProduct(),
      authLocalDataSource: _FakeAuthLocal(),
    );
    await cubit.init();

    for (final width in [355.0, 360.0, 390.0, 412.0]) {
      for (final scale in [1.0, 1.3]) {
        await tester.pumpWidget(
          _wrap(
            Scaffold(
              body: MobileSalesTabView(
                key: ValueKey('sales-$width-$scale'),
                cubit: cubit,
                autoInit: false,
              ),
            ),
            width: width,
            textScale: scale,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    }

    await cubit.close();
  });
}
