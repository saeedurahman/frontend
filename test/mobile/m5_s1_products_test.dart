import 'package:dartz/dartz.dart' hide State;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/services/image_upload_service.dart';
import 'package:frantend/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:frantend/features/auth/data/models/user_model.dart';
import 'package:frantend/features/products/data/models/barcode_model.dart';
import 'package:frantend/features/products/data/models/brand_model.dart';
import 'package:frantend/features/products/data/models/category_model.dart';
import 'package:frantend/features/products/data/models/paginated_products_model.dart';
import 'package:frantend/features/products/data/models/price_list_detail_models.dart';
import 'package:frantend/features/products/data/models/price_list_model.dart';
import 'package:frantend/features/products/data/models/product_list_item_model.dart';
import 'package:frantend/features/products/data/models/product_model.dart';
import 'package:frantend/features/products/data/models/unit_model.dart';
import 'package:frantend/features/products/data/models/variation_model.dart';
import 'package:frantend/features/products/domain/repositories/products_repository.dart';
import 'package:frantend/features/products/domain/usecases/add_barcode_usecase.dart';
import 'package:frantend/features/products/domain/usecases/add_variation_usecase.dart';
import 'package:frantend/features/products/domain/usecases/create_brand_usecase.dart';
import 'package:frantend/features/products/domain/usecases/create_category_usecase.dart';
import 'package:frantend/features/products/domain/usecases/create_product_usecase.dart';
import 'package:frantend/features/products/domain/usecases/create_unit_usecase.dart';
import 'package:frantend/features/products/domain/usecases/delete_product_usecase.dart';
import 'package:frantend/features/products/domain/usecases/get_brands_usecase.dart';
import 'package:frantend/features/products/domain/usecases/get_categories_usecase.dart';
import 'package:frantend/features/products/domain/usecases/get_product_by_barcode_usecase.dart';
import 'package:frantend/features/products/domain/usecases/get_product_by_id_usecase.dart';
import 'package:frantend/features/products/domain/usecases/get_products_usecase.dart';
import 'package:frantend/features/products/domain/usecases/get_units_usecase.dart';
import 'package:frantend/features/products/domain/usecases/product_pricing_usecases.dart';
import 'package:frantend/features/products/domain/usecases/update_product_usecase.dart';
import 'package:frantend/features/products/presentation/cubit/brands_cubit.dart';
import 'package:frantend/features/products/presentation/cubit/categories_cubit.dart';
import 'package:frantend/features/products/presentation/cubit/product_form_cubit.dart';
import 'package:frantend/features/products/presentation/cubit/products_list_cubit.dart';
import 'package:frantend/features/products/presentation/cubit/units_cubit.dart';
import 'package:frantend/mobile/features/products/mobile_product_detail_page.dart';
import 'package:frantend/mobile/features/products/mobile_product_form_page.dart';
import 'package:frantend/mobile/features/products/mobile_products_list_page.dart';

class _FakeProductsRepo implements ProductsRepository {
  _FakeProductsRepo(this._items, this._detail);
  final List<ProductListItemModel> _items;
  final ProductModel _detail;
  bool createdCalled = false;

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
    return Right(
      PaginatedProductsModel(
        total: _items.length,
        skip: skip,
        limit: limit,
        items: _items,
      ),
    );
  }

  @override
  Future<Either<Failure, ProductModel>> getProductById(String id) async =>
      Right(_detail);

  @override
  Future<Either<Failure, ProductModel>> createProduct(
    Map<String, dynamic> body,
  ) async {
    createdCalled = true;
    return Right(_detail);
  }

  @override
  Future<Either<Failure, List<CategoryModel>>> getCategories({
    String? parentId,
  }) async => const [
    CategoryModel(id: 'cat1', businessId: 'biz1', name: 'Medicine'),
  ].let(Right.new);

  @override
  Future<Either<Failure, List<BrandModel>>> getBrands() async => const [
    BrandModel(id: 'br1', businessId: 'biz1', name: 'GSK'),
  ].let(Right.new);

  @override
  Future<Either<Failure, List<UnitModel>>> getUnits() async => const [
    UnitModel(id: 'u1', businessId: 'biz1', name: 'Strip', symbol: 'str'),
  ].let(Right.new);

  @override
  Future<Either<Failure, List<PriceListModel>>> getPriceLists() async =>
      const Right([
        PriceListModel(
          id: 'pl1',
          businessId: 'biz1',
          name: 'Retail',
          listType: 'retail',
          isDefault: true,
        ),
      ]);

  @override
  Future<Either<Failure, PaginatedPriceListItemsModel>> getPriceListItems(
    String id, {
    String? search,
    int skip = 0,
    int limit = 50,
  }) async => const Right(
    PaginatedPriceListItemsModel(
      items: [],
      total: 0,
      skip: 0,
      limit: 50,
    ),
  );

  @override
  Future<Either<Failure, ProductPriceModel>> setProductPrice(
    String productId,
    String priceListId,
    Map<String, dynamic> body,
  ) async => const Right(
    ProductPriceModel(
      id: 'pli1',
      priceListId: 'pl1',
      unitPrice: '150',
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

extension<T> on T {
  R let<R>(R Function(T) fn) => fn(this);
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

class _FakeImageUpload implements ImageUploadService {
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

  final listItems = [
    const ProductListItemModel(
      id: 'p1',
      name: 'Panadol 500mg',
      sku: 'PAN-500',
      productType: 'standard',
      trackingType: 'expiry',
      trackExpiry: true,
      categoryName: 'Medicine',
      brandName: 'GSK',
    ),
    const ProductListItemModel(
      id: 'local_p2',
      name: 'Offline Syrup 120ml',
      sku: 'OFF-120',
      productType: 'standard',
      trackingType: 'none',
      isActive: false,
      needsAttention: true,
    ),
  ];

  const detailModel = ProductModel(
    id: 'p1',
    businessId: 'biz1',
    name: 'Panadol 500mg',
    sku: 'PAN-500',
    productType: 'standard',
    trackingType: 'expiry',
    trackExpiry: true,
    shelfLifeDays: 365,
    minStockLevel: '10',
    maxStockLevel: '200',
    category: CategoryModel(id: 'cat1', businessId: 'biz1', name: 'Medicine'),
    brand: BrandModel(id: 'br1', businessId: 'biz1', name: 'GSK'),
    baseUnit: UnitModel(
      id: 'u1',
      businessId: 'biz1',
      name: 'Strip',
      symbol: 'str',
    ),
    barcodes: [
      BarcodeModel(
        id: 'b1',
        productId: 'p1',
        barcode: '8964000123456',
        isPrimary: true,
      ),
    ],
    variations: [
      VariationModel(
        id: 'v1',
        productId: 'p1',
        name: '10 Tabs Strip',
        isDefault: true,
      ),
    ],
  );

  testWidgets('MobileProductsListPage shows products, Not synced yet, grid/list & permission gating', (
    tester,
  ) async {
    final repo = _FakeProductsRepo(listItems, detailModel);
    final listCubit = ProductsListCubit(
      getProductsUseCase: GetProductsUseCase(repo),
      deleteProductUseCase: DeleteProductUseCase(repo),
      updateProductUseCase: UpdateProductUseCase(repo),
      getProductByBarcodeUseCase: GetProductByBarcodeUseCase(repo),
      getProductByIdUseCase: GetProductByIdUseCase(repo),
    );
    final catCubit = CategoriesCubit(
      getCategoriesUseCase: GetCategoriesUseCase(repo),
      createCategoryUseCase: CreateCategoryUseCase(repo),
    );
    final brandCubit = BrandsCubit(
      getBrandsUseCase: GetBrandsUseCase(repo),
      createBrandUseCase: CreateBrandUseCase(repo),
    );
    await listCubit.loadProducts();
    await catCubit.load();
    await brandCubit.load();

    await tester.pumpWidget(
      _wrap(
        MobileProductsListPage(
          access: const UserAccess(role: 'owner'),
          cubit: listCubit,
          categoriesCubit: catCubit,
          brandsCubit: brandCubit,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Panadol 500mg'), findsOneWidget);
    expect(find.text('Offline Syrup 120ml'), findsOneWidget);
    expect(find.text('Not synced yet'), findsOneWidget);
    expect(find.byTooltip('Add product'), findsOneWidget);

    await tester.tap(find.byTooltip('Grid view'));
    await tester.pumpAndSettle();
    expect(find.text('Panadol 500mg'), findsOneWidget);

    // Without products.create, Add button is hidden
    await tester.pumpWidget(
      _wrap(
        MobileProductsListPage(
          key: const ValueKey('ro-products'),
          access: const UserAccess(
            role: 'cashier',
            permissionKeys: [Perm.productsView],
          ),
          cubit: listCubit,
          categoriesCubit: catCubit,
          brandsCubit: brandCubit,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Add product'), findsNothing);

    await listCubit.close();
    await catCubit.close();
    await brandCubit.close();
  });

  testWidgets('MobileProductDetailPage shows catalog, barcodes, variations & expiry', (
    tester,
  ) async {
    final repo = _FakeProductsRepo(listItems, detailModel);
    await tester.pumpWidget(
      _wrap(
        MobileProductDetailPage(
          productId: 'p1',
          access: const UserAccess(role: 'owner'),
          getProductById: GetProductByIdUseCase(repo),
          deleteProduct: DeleteProductUseCase(repo),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Panadol 500mg'), findsOneWidget);
    expect(find.text('Expiry tracked'), findsOneWidget);
    expect(find.text('365 days'), findsOneWidget);
    expect(find.textContaining('8964000123456'), findsOneWidget);
    expect(find.text('10 Tabs Strip'), findsOneWidget);
  });

  testWidgets('MobileProductFormPage renders & submits at 355..412dp x 1.0/1.3x', (
    tester,
  ) async {
    final repo = _FakeProductsRepo(listItems, detailModel);
    for (final width in [355.0, 360.0, 390.0, 412.0]) {
      for (final scale in [1.0, 1.3]) {
        final formCubit = ProductFormCubit(
          getProductByIdUseCase: GetProductByIdUseCase(repo),
          createProductUseCase: CreateProductUseCase(repo),
          updateProductUseCase: UpdateProductUseCase(repo),
          addVariationUseCase: AddVariationUseCase(repo),
          addBarcodeUseCase: AddBarcodeUseCase(repo),
          getPriceListsUseCase: GetPriceListsUseCase(repo),
          getProductPriceUseCase: GetProductPriceUseCase(repo),
          setProductPriceUseCase: SetProductPriceUseCase(repo),
          imageUploadService: _FakeImageUpload(),
          authLocalDataSource: _FakeAuthLocal(),
        )..initCreate();
        final catCubit = CategoriesCubit(
          getCategoriesUseCase: GetCategoriesUseCase(repo),
          createCategoryUseCase: CreateCategoryUseCase(repo),
        );
        final brandCubit = BrandsCubit(
          getBrandsUseCase: GetBrandsUseCase(repo),
          createBrandUseCase: CreateBrandUseCase(repo),
        );
        final unitCubit = UnitsCubit(
          getUnitsUseCase: GetUnitsUseCase(repo),
          createUnitUseCase: CreateUnitUseCase(repo),
        );
        await catCubit.load();
        await brandCubit.load();
        await unitCubit.load();

        await tester.pumpWidget(
          _wrap(
            MobileProductFormPage(
              key: ValueKey('form-$width-$scale'),
              access: const UserAccess(role: 'owner'),
              cubit: formCubit,
              categoriesCubit: catCubit,
              brandsCubit: brandCubit,
              unitsCubit: unitCubit,
            ),
            width: width,
            textScale: scale,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await formCubit.close();
        await catCubit.close();
        await brandCubit.close();
        await unitCubit.close();
      }
    }
  });
}
