import 'dart:async';
import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/connectivity/connectivity_probe.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/platform/file_share_service.dart';
import 'package:frantend/features/inventory/data/expiry_report.dart';
import 'package:frantend/features/inventory/data/models/stock_model.dart';
import 'package:frantend/features/inventory/domain/repositories/inventory_repository.dart';
import 'package:frantend/features/inventory/domain/usecases/inventory_usecases.dart';
import 'package:frantend/features/inventory/presentation/cubit/inventory_stock_cubit.dart';
import 'package:frantend/features/inventory/presentation/cubit/inventory_stock_state.dart';
import 'package:frantend/features/products/data/models/product_list_item_model.dart';
import 'package:frantend/features/purchases/data/models/purchase_order_model.dart';
import 'package:frantend/features/purchases/presentation/cubit/purchase_order_detail_cubit.dart';
import 'package:frantend/features/purchases/presentation/cubit/purchase_order_detail_state.dart';
import 'package:frantend/features/purchases/presentation/cubit/purchase_orders_list_cubit.dart';
import 'package:frantend/features/purchases/presentation/cubit/purchase_orders_list_state.dart';
import 'package:frantend/features/purchases/presentation/services/purchase_order_pdf_service.dart';
import 'package:frantend/features/suppliers/data/models/supplier_model.dart';
import 'package:frantend/features/suppliers/domain/repositories/suppliers_repository.dart';
import 'package:frantend/features/suppliers/domain/usecases/supplier_usecases.dart';
import 'package:frantend/features/suppliers/presentation/cubit/supplier_form_cubit.dart';
import 'package:frantend/features/suppliers/presentation/cubit/suppliers_list_cubit.dart';
import 'package:frantend/features/suppliers/presentation/cubit/suppliers_list_state.dart';
import 'package:frantend/mobile/features/inventory/mobile_inventory_page.dart';
import 'package:frantend/mobile/features/purchases/mobile_purchase_order_detail_page.dart';
import 'package:frantend/mobile/features/purchases/mobile_purchase_orders_page.dart';
import 'package:frantend/mobile/features/suppliers/mobile_supplier_form_page.dart';
import 'package:frantend/mobile/features/suppliers/mobile_suppliers_list_page.dart';

class _TestInventoryStockCubit extends Cubit<InventoryStockState>
    implements InventoryStockCubit {
  _TestInventoryStockCubit(super.initialState);

  @override
  Future<void> load() async {}

  @override
  Future<void> refresh() async {}

  @override
  void search(String query) {}

  @override
  void toggleOutOfStock(bool value) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeInventoryRepo implements InventoryRepository {
  bool adjustCalled = false;

  @override
  Future<Either<Failure, StockAdjustmentModel>> createAdjustment(
    Map<String, dynamic> body,
  ) async {
    adjustCalled = true;
    return Right(
      StockAdjustmentModel(
        id: 'adj-1',
        branchId: '${body['branch_id'] ?? 'br1'}',
        adjustmentNumber: 'ADJ-1',
        reason: '${body['reason'] ?? 'count_correction'}',
        adjustedAt: '2026-12-02T10:00:00Z',
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestPoListCubit extends Cubit<PurchaseOrdersListState>
    implements PurchaseOrdersListCubit {
  _TestPoListCubit(super.initialState);

  @override
  Future<void> load() async {}

  @override
  void filterByStatus(String? status) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestPoDetailCubit extends Cubit<PurchaseOrderDetailState>
    implements PurchaseOrderDetailCubit {
  _TestPoDetailCubit(super.initialState);

  @override
  Future<void> load(String orderId) async {}

  @override
  Future<String?> updateStatus(String status) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePoPdfService implements PurchaseOrderPdfService {
  @override
  Future<Uint8List> pdfBytes(PurchaseOrderModel order) async =>
      Uint8List.fromList([1, 2, 3, 4]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeShareService implements FileShareService {
  bool shared = false;

  @override
  Future<SharedFile> share(String fileName, Uint8List bytes, {String? text}) async {
    shared = true;
    return const SharedFile(shared: true);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestSuppliersListCubit extends Cubit<SuppliersListState>
    implements SuppliersListCubit {
  _TestSuppliersListCubit(super.initialState);

  @override
  Future<void> load() async {}

  @override
  Future<void> refresh() async {}

  @override
  void search(String query) {}

  @override
  void setBalanceFilter(dynamic filter) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSupplierFormUseCases {
  static SupplierFormCubit createOfflineReady({required void Function() onCreate}) {
    final repo = _FakeSuppliersRepo(onCreate);
    return SupplierFormCubit(
      getSupplierUseCase: GetSupplierUseCase(repo),
      createSupplierUseCase: CreateSupplierUseCase(repo),
      updateSupplierUseCase: UpdateSupplierUseCase(repo),
    )..initCreate();
  }
}

class _FakeSuppliersRepo implements SuppliersRepository {
  _FakeSuppliersRepo(this.onCreate);
  final void Function() onCreate;

  @override
  Future<Either<Failure, SupplierModel>> createSupplier(
    Map<String, dynamic> body,
  ) async {
    onCreate();
    return Right(
      SupplierModel(
        id: 'sup-local-1',
        businessId: 'biz-1',
        name: body['name'] as String,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _OfflineProbe implements ConnectivityProbe {
  @override
  ReachabilityStatus get current => ReachabilityStatus.offline;

  @override
  bool get isReachable => false;

  @override
  Stream<ReachabilityStatus> get status =>
      Stream.value(ReachabilityStatus.offline);

  @override
  Future<ReachabilityStatus> check() async => ReachabilityStatus.offline;

  @override
  void start() {}

  @override
  void stop() {}

  @override
  void dispose() {}
}

Widget _wrap(Widget child, {double width = 390, double textScale = 1.0}) {
  return MaterialApp(
    theme: AppMobileTheme.light,
    home: MediaQuery(
      data: MediaQueryData(
        size: Size(width, 844),
        textScaler: TextScaler.linear(textScale),
      ),
      child: child,
    ),
  );
}

void main() {
  testWidgets('MobileInventoryPage shows Stock, Low stock, Expiry FEFO and Adjust sheet', (
    tester,
  ) async {
    const row = StockDisplayRow(
      product: ProductListItemModel(
        id: 'p1',
        businessId: 'b1',
        name: 'Panadol 500mg',
        sku: 'PAN-500',
        productType: 'physical',
        trackingType: 'none',
        isActive: true,
      ),
      balance: StockBalanceModel(
        productId: 'p1',
        branchId: 'br1',
        currentQty: '4',
      ),
      unitName: 'Strip',
      minStockLevel: '10',
    );
    final invCubit = _TestInventoryStockCubit(
      const InventoryStockState.loaded(
        allRows: [row],
        filteredRows: [row],
        branchId: 'br1',
      ),
    );
    final fakeRepo = _FakeInventoryRepo();

    for (final width in [355.0, 360.0, 390.0, 412.0]) {
      for (final scale in [1.0, 1.3]) {
        await tester.pumpWidget(
          _wrap(
            MobileInventoryPage(
              key: ValueKey('inv-$width-$scale'),
              access: const UserAccess(role: 'owner'),
              stockCubit: invCubit,
              createAdjustment: CreateStockAdjustmentUseCase(fakeRepo),
              expiryLoader: ({required int withinDays, String? branchId}) async =>
                  const ExpiryReport(
                asOf: '2026-12-02',
                withinDays: 30,
                expired: [],
                nearExpiry: [
                  ExpiryRow(
                    product: 'Amoxil',
                    variation: null,
                    sku: 'AMX-1',
                    branch: 'Main',
                    batchNo: 'B-99',
                    expiryDate: '2026-12-20',
                    daysToExpiry: 18,
                    qty: '12',
                    costPerUnit: '50',
                    value: '600',
                  ),
                ],
                totals: ExpiryTotals(nearExpiryQty: '12', nearExpiryValue: '600'),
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

    await tester.tap(find.text('Expiry'));
    await tester.pumpAndSettle();
    expect(find.text('Amoxil'), findsOneWidget);
    expect(find.text('18d left'), findsOneWidget);

    await tester.tap(find.text('Stock'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adjust'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextField),
      ).first,
      '5',
    );
    await tester.ensureVisible(find.text('Save adjustment'));
    await tester.tap(find.text('Save adjustment'));
    await tester.pumpAndSettle();
    expect(fakeRepo.adjustCalled, isTrue);

    await invCubit.close();
  });

  testWidgets('MobilePurchaseOrdersPage & DetailPage share PO PDF cleanly', (
    tester,
  ) async {
    const po = PurchaseOrderModel(
      id: 'po-1',
      businessId: 'b1',
      branchId: 'br1',
      supplierId: 's1',
      poNumber: 'PO-1042',
      status: PurchaseOrderStatus.ordered,
      supplier: SupplierModel(id: 's1', businessId: 'b1', name: 'Medisource'),
      lines: [
        PurchaseLineModel(
          id: 'l1',
          businessId: 'b1',
          purchaseOrderId: 'po-1',
          productId: 'p1',
          orderedQty: '10',
          receivedQty: '0',
          qtyRemaining: '10',
          costPerUnit: '120',
          productName: 'Panadol',
        ),
      ],
    );

    final listCubit = _TestPoListCubit(
      const PurchaseOrdersListState.loaded(
        allOrders: [po],
        filteredOrders: [po],
        suppliers: [],
      ),
    );
    await tester.pumpWidget(
      _wrap(
        MobilePurchaseOrdersPage(
          access: const UserAccess(role: 'owner'),
          cubit: listCubit,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('PO-1042'), findsOneWidget);

    final detailCubit = _TestPoDetailCubit(
      const PurchaseOrderDetailState.loaded(order: po),
    );
    final shareSvc = _FakeShareService();
    await tester.pumpWidget(
      _wrap(
        MobilePurchaseOrderDetailPage(
          orderId: 'po-1',
          access: const UserAccess(role: 'owner'),
          cubit: detailCubit,
          pdfService: _FakePoPdfService(),
          shareService: shareSvc,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Share PO PDF'));
    await tester.tap(find.text('Share PO PDF'));
    await tester.pumpAndSettle();
    expect(shareSvc.shared, isTrue);

    await listCubit.close();
    await detailCubit.close();
  });

  testWidgets('MobileSuppliersListPage & FormPage support offline create & 355..412dp x 1.3x', (
    tester,
  ) async {
    final supCubit = _TestSuppliersListCubit(
      const SuppliersListState.loaded(
        allItems: [
          SupplierListRow(
            supplier: SupplierModel(
              id: 's1',
              businessId: 'b1',
              name: 'Karachi Pharma',
              phone: '03001234567',
            ),
            balance: '4500',
          ),
        ],
        filteredItems: [
          SupplierListRow(
            supplier: SupplierModel(
              id: 's1',
              businessId: 'b1',
              name: 'Karachi Pharma',
              phone: '03001234567',
            ),
            balance: '4500',
          ),
        ],
      ),
    );

    for (final width in [355.0, 360.0, 390.0, 412.0]) {
      for (final scale in [1.0, 1.3]) {
        await tester.pumpWidget(
          _wrap(
            MobileSuppliersListPage(
              key: ValueKey('sup-$width-$scale'),
              access: const UserAccess(role: 'owner'),
              cubit: supCubit,
            ),
            width: width,
            textScale: scale,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    }

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    var created = false;
    final formCubit = _FakeSupplierFormUseCases.createOfflineReady(
      onCreate: () => created = true,
    );
    await tester.pumpWidget(
      _wrap(
        MobileSupplierFormPage(
          cubit: formCubit,
          connectivityProbe: _OfflineProbe(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Offline'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Lahore Meds');
    await tester.ensureVisible(find.text('Save supplier'));
    await tester.tap(find.text('Save supplier'));
    await tester.pumpAndSettle();
    expect(created, isTrue);

    await supCubit.close();
    await formCubit.close();
  });
}
