import 'package:dartz/dartz.dart' hide State;
import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:frantend/features/auth/data/models/user_model.dart';
import 'package:frantend/features/products/data/models/product_model.dart';
import 'package:frantend/features/products/domain/usecases/get_product_by_id_usecase.dart';
import 'package:frantend/features/sales/data/models/paginated_sales_model.dart';
import 'package:frantend/features/sales/data/models/sale_list_item_model.dart';
import 'package:frantend/features/sales/data/models/sale_response_model.dart';
import 'package:frantend/features/sales/domain/repositories/sales_repository.dart';
import 'package:frantend/features/sales/domain/usecases/sales_usecases.dart';
import 'package:frantend/features/sales/presentation/cubit/sales_list_cubit.dart';
import 'package:frantend/mobile/features/sales/mobile_sales_tab_view.dart';

/// Non-release 10,000-row `--profile` benchmark host for `MobileSalesTabView`.
class MobileSalesBenchPage extends StatefulWidget {
  const MobileSalesBenchPage({super.key});

  @override
  State<MobileSalesBenchPage> createState() => _MobileSalesBenchPageState();
}

class _MobileSalesBenchPageState extends State<MobileSalesBenchPage> {
  late final SalesListCubit _cubit;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final items = List.generate(
      10000,
      (i) => SaleListItemModel(
        id: 'bench-$i',
        businessId: 'biz1',
        branchId: 'b1',
        saleNumber: 'INV-${20000 + i}',
        saleType: i % 5 == 0 ? 'credit' : 'retail',
        status: i % 7 == 0 ? 'partially_paid' : 'completed',
        soldAt: now.subtract(Duration(hours: i ~/ 5)).toIso8601String(),
        totalAmount: '${450 + (i % 20) * 50}',
        totalPaid: i % 7 == 0 ? '200' : '${450 + (i % 20) * 50}',
        balanceDue: i % 7 == 0 ? '250' : '0',
        customerName: i % 3 == 0 ? 'Zahid Medical' : 'Walk-in customer',
        cashierName: 'Saeed',
        paymentMethods: const ['cash'],
      ),
    );
    final repo = _BenchSalesRepo(items);
    _cubit = SalesListCubit(
      getSalesUseCase: GetSalesUseCase(repo),
      getSaleByIdUseCase: GetSaleByIdUseCase(repo),
      getProductByIdUseCase: _BenchGetProduct(),
      authLocalDataSource: _BenchAuthLocal(),
    );
    _cubit.init().then((_) {
      if (mounted) _cubit.setPageSize(10000);
    });
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      body: SafeArea(
        child: MobileSalesTabView(cubit: _cubit, autoInit: false),
      ),
    );
  }
}

class _BenchSalesRepo implements SalesRepository {
  _BenchSalesRepo(this._items);
  final List<SaleListItemModel> _items;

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
        skip: 0,
        limit: _items.length,
      ),
    );
  }

  @override
  Future<Either<Failure, SaleResponseModel>> getSaleById(String id) async =>
      const Left(ServerFailure('bench', '404'));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _BenchGetProduct implements GetProductByIdUseCase {
  @override
  Future<Either<Failure, ProductModel>> call(String id) async =>
      const Left(ServerFailure('bench', '404'));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _BenchAuthLocal implements AuthLocalDataSource {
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
