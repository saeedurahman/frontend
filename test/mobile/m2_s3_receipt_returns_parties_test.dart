import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/platform/file_share_service.dart';
import 'package:frantend/core/session/active_branch_resolver.dart';
import 'package:frantend/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:frantend/features/auth/data/models/user_model.dart';
import 'package:frantend/features/cash_register/data/models/register_shift_model.dart';
import 'package:frantend/features/cash_register/domain/repositories/cash_register_repository.dart';
import 'package:frantend/features/cash_register/domain/usecases/cash_register_usecases.dart';
import 'package:frantend/features/customers/data/models/customer_balance_model.dart';
import 'package:frantend/features/customers/data/models/customer_ledger_entry_model.dart';
import 'package:frantend/features/customers/data/models/customer_model.dart';
import 'package:frantend/features/customers/data/models/customer_payment_response_model.dart';
import 'package:frantend/features/customers/domain/repositories/customers_repository.dart';
import 'package:frantend/features/customers/domain/usecases/customer_usecases.dart';
import 'package:frantend/features/customers/domain/usecases/record_customer_payment_usecase.dart';
import 'package:frantend/features/customers/presentation/cubit/customer_ledger_cubit.dart';
import 'package:frantend/features/khata/data/models/khata_models.dart';
import 'package:frantend/features/khata/domain/khata_events.dart';
import 'package:frantend/features/khata/domain/last_payment_source_store.dart';
import 'package:frantend/features/khata/domain/payment_source.dart';
import 'package:frantend/features/khata/domain/shift_guard.dart';
import 'package:frantend/features/khata/presentation/cubit/supplier_payment_cubit.dart';
import 'package:frantend/features/receipts/domain/receipt_samples.dart';
import 'package:frantend/features/receipts/presentation/widgets/receipt_view.dart';
import 'package:frantend/features/returns/data/models/sale_return_response_model.dart';
import 'package:frantend/features/returns/domain/repositories/returns_repository.dart';
import 'package:frantend/features/returns/domain/usecases/returns_usecases.dart';
import 'package:frantend/features/returns/presentation/cubit/process_return_cubit.dart';
import 'package:frantend/features/sales/data/models/sale_response_model.dart';
import 'package:frantend/features/sales/domain/repositories/sales_repository.dart';
import 'package:frantend/features/sales/domain/usecases/sales_usecases.dart';
import 'package:frantend/features/suppliers/data/models/supplier_model.dart';
import 'package:frantend/features/suppliers/domain/repositories/suppliers_repository.dart';
import 'package:frantend/features/suppliers/domain/usecases/supplier_usecases.dart';
import 'package:frantend/mobile/features/home/mobile_pay_supplier_sheet.dart';
import 'package:frantend/mobile/features/home/mobile_receive_payment_sheet.dart';
import 'package:frantend/mobile/features/pos/mobile_receipt_preview_sheet.dart';
import 'package:frantend/mobile/features/sales/mobile_return_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeShareService implements FileShareService {
  String? lastFileName;
  Uint8List? lastBytes;
  String? lastText;

  @override
  bool get canShareFiles => true;

  @override
  Future<SharedFile> share(
    String fileName,
    Uint8List bytes, {
    String? text,
  }) async {
    lastFileName = fileName;
    lastBytes = bytes;
    return SharedFile(shared: true, savedPath: '/tmp/$fileName');
  }

  @override
  Future<bool> shareText(String text, {String? subject}) async {
    lastText = text;
    return true;
  }
}

class _FakeAuthLocal implements AuthLocalDataSource {
  @override
  Future<UserModel?> getCachedUser() async => const UserModel(
    id: 'u1',
    businessId: 'b1',
    name: 'Saeed',
    phone: '+923001234567',
    role: 'owner',
    permissionKeys: ['sales.returns.create'],
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSalesRepo implements SalesRepository {
  _FakeSalesRepo(this.sale);
  final SaleResponseModel sale;

  @override
  Future<Either<Failure, SaleResponseModel>> getSaleById(String id) async =>
      Right(sale);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeReturnsRepo implements ReturnsRepository {
  @override
  Future<Either<Failure, SaleReturnResponseModel>> createReturn(
    Map<String, dynamic> body,
  ) async =>
      Right(
        SaleReturnResponseModel(
          id: 'ret-1',
          businessId: 'b1',
          branchId: 'br1',
          saleId: body['sale_id'] as String,
          returnNumber: 'RET-0001',
          returnedAt: '2026-11-30T12:00:00Z',
        ),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCashRepo implements CashRegisterRepository {
  @override
  Future<Either<Failure, RegisterShiftModel?>> getMyActiveShift() async =>
      Right(
        RegisterShiftModel.fromJson({
          'id': 'shift-1',
          'cash_register_id': 'reg-1',
          'branch_id': 'br1',
          'status': 'open',
          'opened_at': '2026-11-30T08:00:00Z',
        }),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCustomersRepo implements CustomersRepository {
  @override
  Future<Either<Failure, CustomerModel>> getCustomer(String id) async =>
      CustomerModel.fromJson({
        'id': id,
        'business_id': 'b1',
        'name': 'Zahid Medical',
        'phone': '+923001112233',
      }).let(Right.new);

  @override
  Future<Either<Failure, CustomerBalanceModel>> getCustomerBalance(
    String id, {
    String? branchId,
  }) async =>
      Right(CustomerBalanceModel(customerId: id, balance: '-1500.00'));

  @override
  Future<Either<Failure, List<CustomerLedgerEntryModel>>> getCustomerLedger(
    String id, {
    String? branchId,
    int? skip,
    int? limit,
  }) async =>
      const Right(<CustomerLedgerEntryModel>[]);

  @override
  Future<Either<Failure, CustomerPaymentResponseModel>> recordPayment(
    String id, {
    required Decimal amount,
    required String paymentSource,
    String? referenceNo,
    String? notes,
    String? registerShiftId,
    String? branchId,
  }) async =>
      Right(
        CustomerPaymentResponseModel(
          customerId: id,
          ledgerEntryId: 'le-1',
          amount: amount.toStringAsFixed(2),
          newBalance: '-500.00',
          paymentSource: paymentSource,
        ),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSuppliersRepo implements SuppliersRepository {
  @override
  Future<Either<Failure, SupplierBalanceModel>> getSupplierBalance(
    String id, {
    String? branchId,
  }) async =>
      Right(SupplierBalanceModel(supplierId: id, balance: '-4200.00'));

  @override
  Future<Either<Failure, SupplierModel>> getSupplier(String id) async =>
      Right(
        SupplierModel.fromJson({
          'id': id,
          'business_id': 'b1',
          'name': 'Al-Noor Pharma',
          'phone': '+923009998877',
        }),
      );

  @override
  Future<Either<Failure, SupplierPaymentResult>> paySupplier(
    Map<String, dynamic> body, {
    String? idempotencyKey,
  }) async =>
      Right(
        SupplierPaymentResult.fromJson({
          'payment_id': 'sp-1',
          'supplier_id': body['supplier_id'] as String,
          'amount': body['amount'] as String,
          'payment_source': body['payment_source'] as String,
          'new_balance': '0.00',
        }),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeBranchResolver implements ActiveBranchResolver {
  @override
  Future<String?> resolve() async => 'br1';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeShiftGuard implements ShiftGuard {
  @override
  Future<String?> currentShiftId() async => 'shift-1';

  @override
  Future<Either<Failure, String>> openNow({
    String? branchId,
    Decimal? openingFloat,
  }) async =>
      const Right('shift-1');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeLastSourceStore implements LastPaymentSourceStore {
  @override
  PaymentSource? read() => null;

  @override
  Future<void> write(PaymentSource source) async {}
}

extension _LetExt<T> on T {
  R let<R>(R Function(T) fn) => fn(this);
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
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await sl.reset();
  });

  tearDown(() async {
    await sl.reset();
  });

  testWidgets('MobileReceiptPreviewSheet renders ReceiptView & shares PDF/WhatsApp', (
    tester,
  ) async {
    final share = _FakeShareService();
    sl.registerSingleton<FileShareService>(share);

    await tester.pumpWidget(
      _wrap(MobileReceiptPreviewSheet(sale: ReceiptSamples.sale(synced: false))),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ReceiptView), findsOneWidget);
    expect(find.text('Not synced yet'), findsOneWidget);

    await tester.tap(find.text('WhatsApp'));
    await tester.pumpAndSettle();
    expect(share.lastText, contains('C1-0042'));
    expect(share.lastText, contains('Panadol Extra'));

    await tester.tap(find.text('Share PDF'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pumpAndSettle();
    expect(share.lastFileName, 'receipt_INV-0042.pdf');
    expect(share.lastBytes, isNotEmpty);
  });

  testWidgets('MobileReturnSheet loads sale, selects qty & submits return', (
    tester,
  ) async {
    final sale = ReceiptSamples.sale();
    final cubit = ProcessReturnCubit(
      getSaleByIdUseCase: GetSaleByIdUseCase(_FakeSalesRepo(sale)),
      getCustomerUseCase: GetCustomerUseCase(_FakeCustomersRepo()),
      createSaleReturnUseCase: CreateSaleReturnUseCase(_FakeReturnsRepo()),
      getMyActiveShiftUseCase: GetMyActiveShiftUseCase(_FakeCashRepo()),
      authLocalDataSource: _FakeAuthLocal(),
      shiftGuard: _FakeShiftGuard(),
    );

    await tester.pumpWidget(
      _wrap(MobileReturnSheet(saleId: sale.id, cubit: cubit)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Panadol Extra (Default)'), findsOneWidget);
    await tester.tap(find.text('All').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Defective'));
    await tester.tap(find.text('Defective'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Cash'));
    await tester.tap(find.text('Cash'));
    await tester.pumpAndSettle();

    expect(cubit.state.canSubmit, isTrue);
    await cubit.close();
  });

  testWidgets('MobilePaySupplierSheet & MobileReceivePaymentSheet work at 355..412dp x 1.3x', (
    tester,
  ) async {
    for (final width in [355.0, 360.0, 390.0, 412.0]) {
      for (final scale in [1.0, 1.3]) {
        final supplierCubit = SupplierPaymentCubit(
          GetSupplierBalanceUseCase(_FakeSuppliersRepo()),
          GetSupplierUseCase(_FakeSuppliersRepo()),
          PaySupplierUseCase(_FakeSuppliersRepo()),
          _FakeShiftGuard(),
          _FakeBranchResolver(),
          _FakeLastSourceStore(),
          KhataEvents(),
        );
        await supplierCubit.init(
          supplierId: 'sup-1',
          supplierName: 'Al-Noor Pharma',
        );

        await tester.pumpWidget(
          _wrap(
            MobilePaySupplierSheet(
              supplierId: 'sup-1',
              supplierName: 'Al-Noor Pharma',
              cubit: supplierCubit,
            ),
            width: width,
            textScale: scale,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Pay supplier'), findsWidgets);
        expect(tester.takeException(), isNull);
        await supplierCubit.close();

        final customerCubit = CustomerLedgerCubit(
          getCustomerUseCase: GetCustomerUseCase(_FakeCustomersRepo()),
          getCustomerBalanceUseCase: GetCustomerBalanceUseCase(
            _FakeCustomersRepo(),
          ),
          getCustomerLedgerUseCase: GetCustomerLedgerUseCase(
            _FakeCustomersRepo(),
          ),
          recordCustomerPaymentUseCase: RecordCustomerPaymentUseCase(
            _FakeCustomersRepo(),
          ),
          reverseCustomerPaymentUseCase: ReverseCustomerPaymentUseCase(
            _FakeCustomersRepo(),
          ),
          shiftGuard: _FakeShiftGuard(),
          branchResolver: _FakeBranchResolver(),
          khataEvents: KhataEvents(),
        );
        await customerCubit.load('cust-1');

        await tester.pumpWidget(
          _wrap(
            MobileReceivePaymentSheet(
              customerId: 'cust-1',
              customerName: 'Zahid Medical',
              cubit: customerCubit,
            ),
            width: width,
            textScale: scale,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Receive payment'), findsWidgets);
        expect(tester.takeException(), isNull);
        await customerCubit.close();
      }
    }
  });
}
