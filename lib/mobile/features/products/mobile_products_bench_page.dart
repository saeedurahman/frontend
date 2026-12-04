import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/features/products/data/models/product_list_item_model.dart';
import 'package:frantend/features/products/presentation/cubit/brands_cubit.dart';
import 'package:frantend/features/products/presentation/cubit/brands_state.dart';
import 'package:frantend/features/products/presentation/cubit/categories_cubit.dart';
import 'package:frantend/features/products/presentation/cubit/categories_state.dart';
import 'package:frantend/features/products/presentation/cubit/products_list_cubit.dart';
import 'package:frantend/features/products/presentation/cubit/products_list_state.dart';
import 'package:frantend/mobile/features/products/mobile_products_list_page.dart';

class _BenchProductsCubit extends Cubit<ProductsListState>
    implements ProductsListCubit {
  _BenchProductsCubit(super.initialState);

  @override
  Future<void> loadProducts({bool reset = true}) async {}

  @override
  Future<void> loadMore() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _BenchCategoriesCubit extends Cubit<CategoriesState>
    implements CategoriesCubit {
  _BenchCategoriesCubit() : super(const CategoriesState.loaded([]));

  @override
  Future<void> load() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _BenchBrandsCubit extends Cubit<BrandsState> implements BrandsCubit {
  _BenchBrandsCubit() : super(const BrandsState.loaded([]));

  @override
  Future<void> load() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Non-release 5,000-product scroll benchmark harness for M5-S3 (`PRODUCTS_BENCH=true`).
class MobileProductsBenchPage extends StatefulWidget {
  const MobileProductsBenchPage({super.key});

  @override
  State<MobileProductsBenchPage> createState() => _MobileProductsBenchPageState();
}

class _MobileProductsBenchPageState extends State<MobileProductsBenchPage> {
  late final _BenchProductsCubit _cubit = _BenchProductsCubit(
    ProductsListState.loaded(
      items: List.generate(
        5000,
        (i) => ProductListItemModel(
          id: 'p-$i',
          businessId: 'bench',
          name: 'Product Item #${i + 1}',
          sku: 'SKU-${10000 + i}',
          productType: 'physical',
          trackingType: 'none',
          isActive: true,
        ),
      ),
      total: 5000,
      skip: 0,
      limit: 5000,
    ),
  );
  late final _BenchCategoriesCubit _catCubit = _BenchCategoriesCubit();
  late final _BenchBrandsCubit _brandCubit = _BenchBrandsCubit();

  @override
  void dispose() {
    _cubit.close();
    _catCubit.close();
    _brandCubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MobileProductsListPage(
      access: const UserAccess(role: 'owner'),
      cubit: _cubit,
      categoriesCubit: _catCubit,
      brandsCubit: _brandCubit,
    );
  }
}
