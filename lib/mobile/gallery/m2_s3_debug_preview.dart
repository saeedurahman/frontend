import 'package:dartz/dartz.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/failures.dart';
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
import 'package:frantend/mobile/widgets/widgets.dart';

/// Debug-only launcher for M2-S3 sheets (Receipt Preview, Returns, Pay
/// Supplier, Receive Payment) for on-device QA. Never exposed in release.
class M2S3DebugPreview extends StatelessWidget {
  const M2S3DebugPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final sale = ReceiptSamples.sale(synced: false);
    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      appBar: AppBar(title: const Text('M2-S3 Debug QA')),
      body: ListView(
        padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
        children: [
          AppButton(
            label: 'Receipt Preview & Share',
            onPressed: () => MobileReceiptPreviewSheet.show(
              context,
              sale: sale,
            ),
          ),
          const SizedBox(height: AppDesignSpacing.sm),
          AppButton(
            label: 'Process Return Sheet',
            variant: AppButtonVariant.secondary,
            onPressed: () {
              final cubit = ProcessReturnCubit(
                getSaleByIdUseCase: GetSaleByIdUseCase(_DbgSalesRepo(sale)),
                getCustomerUseCase: GetCustomerUseCase(_DbgCustomersRepo()),
                createSaleReturnUseCase:
                    CreateSaleReturnUseCase(_DbgReturnsRepo()),
                getMyActiveShiftUseCase:
                    GetMyActiveShiftUseCase(_DbgCashRepo()),
                authLocalDataSource: _DbgAuthLocal(),
                shiftGuard: _DbgShiftGuard(),
              );
              MobileReturnSheet.show(
                context,
                saleId: sale.id,
                saleNumber: sale.saleNumber,
                cubit: cubit,
              );
            },
          ),
          const SizedBox(height: AppDesignSpacing.sm),
          AppButton(
            label: 'Pay Supplier Sheet',
            variant: AppButtonVariant.secondary,
            onPressed: () async {
              final cubit = SupplierPaymentCubit(
                GetSupplierBalanceUseCase(_DbgSuppliersRepo()),
                GetSupplierUseCase(_DbgSuppliersRepo()),
                PaySupplierUseCase(_DbgSuppliersRepo()),
                _DbgShiftGuard(),
                _DbgBranchResolver(),
                _DbgLastSourceStore(),
                KhataEvents(),
              );
              await cubit.init(
                supplierId: 'sup-1',
                supplierName: 'Al-Noor Pharma',
              );
              if (!context.mounted) return;
              await MobilePaySupplierSheet.show(
                context,
                supplierId: 'sup-1',
                supplierName: 'Al-Noor Pharma',
                cubit: cubit,
              );
            },
          ),
          const SizedBox(height: AppDesignSpacing.sm),
          AppButton(
            label: 'Receive Payment Sheet',
            variant: AppButtonVariant.secondary,
            onPressed: () async {
              final cubit = CustomerLedgerCubit(
                getCustomerUseCase: GetCustomerUseCase(_DbgCustomersRepo()),
                getCustomerBalanceUseCase:
                    GetCustomerBalanceUseCase(_DbgCustomersRepo()),
                getCustomerLedgerUseCase:
                    GetCustomerLedgerUseCase(_DbgCustomersRepo()),
                recordCustomerPaymentUseCase:
                    RecordCustomerPaymentUseCase(_DbgCustomersRepo()),
                reverseCustomerPaymentUseCase:
                    ReverseCustomerPaymentUseCase(_DbgCustomersRepo()),
                shiftGuard: _DbgShiftGuard(),
                branchResolver: _DbgBranchResolver(),
                khataEvents: KhataEvents(),
              );
              await cubit.load('cust-1');
              if (!context.mounted) return;
              await MobileReceivePaymentSheet.show(
                context,
                customerId: 'cust-1',
                customerName: 'Zahid Medical',
                cubit: cubit,
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DbgAuthLocal implements AuthLocalDataSource {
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

class _DbgSalesRepo implements SalesRepository {
  _DbgSalesRepo(this.sale);
  final SaleResponseModel sale;
  @override
  Future<Either<Failure, SaleResponseModel>> getSaleById(String id) async =>
      Right(sale);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DbgReturnsRepo implements ReturnsRepository {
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

class _DbgCashRepo implements CashRegisterRepository {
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

class _DbgCustomersRepo implements CustomersRepository {
  @override
  Future<Either<Failure, CustomerModel>> getCustomer(String id) async =>
      Right(
        CustomerModel.fromJson({
          'id': id,
          'business_id': 'b1',
          'name': 'Zahid Medical',
          'phone': '+923001112233',
        }),
      );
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

class _DbgSuppliersRepo implements SuppliersRepository {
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

class _DbgBranchResolver implements ActiveBranchResolver {
  @override
  Future<String?> resolve() async => 'br1';
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DbgShiftGuard implements ShiftGuard {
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

class _DbgLastSourceStore implements LastPaymentSourceStore {
  @override
  PaymentSource? read() => null;
  @override
  Future<void> write(PaymentSource source) async {}
}
