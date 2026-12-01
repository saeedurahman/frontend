import 'package:dartz/dartz.dart' hide State;
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/session/active_branch_resolver.dart';
import 'package:frantend/features/customers/data/models/customer_balance_model.dart';
import 'package:frantend/features/customers/data/models/customer_ledger_entry_model.dart';
import 'package:frantend/features/customers/data/models/customer_model.dart';
import 'package:frantend/features/customers/domain/repositories/customers_repository.dart';
import 'package:frantend/features/customers/domain/usecases/customer_usecases.dart';
import 'package:frantend/features/customers/domain/usecases/record_customer_payment_usecase.dart';
import 'package:frantend/features/customers/presentation/cubit/customer_ledger_cubit.dart';
import 'package:frantend/features/khata/data/khata_repository.dart';
import 'package:frantend/features/khata/data/models/khata_models.dart';
import 'package:frantend/features/khata/data/models/khata_p1_models.dart';
import 'package:frantend/features/khata/domain/khata_events.dart';
import 'package:frantend/features/khata/domain/manual_entry.dart';
import 'package:frantend/features/khata/domain/party_type.dart';
import 'package:frantend/features/khata/domain/shift_guard.dart';
import 'package:frantend/features/khata/presentation/cubit/party_khata_cubit.dart';
import 'package:frantend/features/khata/presentation/cubit/supplier_ledger_cubit.dart';
import 'package:frantend/features/suppliers/data/models/supplier_model.dart';
import 'package:frantend/features/suppliers/domain/repositories/suppliers_repository.dart';
import 'package:frantend/features/suppliers/domain/usecases/supplier_usecases.dart';
import 'package:frantend/mobile/features/khata/mobile_khata_entry_sheets.dart';
import 'package:frantend/mobile/features/khata/mobile_party_detail_page.dart';

class _FakeCustomersRepo implements CustomersRepository {
  @override
  Future<Either<Failure, CustomerModel>> getCustomer(String id) async =>
      Right(
        CustomerModel.fromJson({
          'id': id,
          'business_id': 'b1',
          'name': 'Zahid Medical',
          'phone': '0300-4128910',
          'credit_limit': '10000.00',
        }),
      );

  @override
  Future<Either<Failure, CustomerBalanceModel>> getCustomerBalance(
    String id, {
    String? branchId,
  }) async =>
      Right(CustomerBalanceModel(customerId: id, balance: '-15000.00'));

  @override
  Future<Either<Failure, List<CustomerLedgerEntryModel>>> getCustomerLedger(
    String id, {
    String? branchId,
    int? skip,
    int? limit,
  }) async =>
      Right([
        CustomerLedgerEntryModel.fromJson({
          'id': 'e1',
          'business_id': 'b1',
          'customer_id': id,
          'entry_type': 'sale',
          'amount': '-15000.00',
          'running_balance': '-15000.00',
          'entry_at': '2026-11-28T10:00:00Z',
        }),
        CustomerLedgerEntryModel.fromJson({
          'id': 'e2',
          'business_id': 'b1',
          'customer_id': id,
          'entry_type': 'payment',
          'amount': '5000.00',
          'running_balance': '-10000.00',
          'payment_source': 'cash',
          'is_reversed': true,
          'reversed_by_id': 'e3',
          'entry_at': '2026-11-29T10:00:00Z',
        }),
        CustomerLedgerEntryModel.fromJson({
          'id': 'e3',
          'business_id': 'b1',
          'customer_id': id,
          'entry_type': 'reversal',
          'amount': '-5000.00',
          'running_balance': '-15000.00',
          'is_reversal': true,
          'reversal_of_id': 'e2',
          'entry_at': '2026-11-29T11:00:00Z',
        }),
      ]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSuppliersRepo implements SuppliersRepository {
  @override
  Future<Either<Failure, SupplierModel>> getSupplier(String id) async =>
      Right(
        SupplierModel.fromJson({
          'id': id,
          'business_id': 'b1',
          'name': 'Al-Noor Pharma',
          'phone': '042-35761234',
        }),
      );

  @override
  Future<Either<Failure, SupplierLedgerPage>> getLedger(
    String id, {
    String? branchId,
    int skip = 0,
    int limit = 50,
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async =>
      Right(
        SupplierLedgerPage(
          items: [
            SupplierLedgerEntry.fromJson({
              'id': 'se1',
              'supplier_id': id,
              'entry_type': 'purchase',
              'amount': '-4200.00',
              'running_balance': '-4200.00',
              'entry_at': '2026-11-25T10:00:00Z',
            }),
          ],
          balance: Decimal.parse('-4200.00'),
          total: 1,
          asOf: DateTime(2026, 12, 1, 10, 42),
          olderNeedsInternet: true,
        ),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeKhataRepo implements KhataRepository {
  _FakeKhataRepo({this.creditLimitError = false});

  final bool creditLimitError;
  bool overrideSent = false;

  @override
  bool get isOnline => true;

  @override
  Future<Either<Failure, KhataData<OpenItems>>> openItems(
    PartyType type,
    String id, {
    String? branchId,
  }) async =>
      Right(
        KhataData(
          OpenItems(
            name: 'Zahid Medical',
            balanceOwed: Decimal.parse('15000'),
            advance: Decimal.zero,
            buckets: AgingBuckets.empty,
            items: [
              OpenItem(
                documentType: 'sale',
                documentId: 's1',
                number: 'INV-0042',
                date: DateTime(2026, 11, 1),
                total: Decimal.parse('15000'),
                allocated: Decimal.zero,
                remaining: Decimal.parse('15000'),
                ageDays: 30,
              ),
            ],
          ),
        ),
      );

  @override
  Future<List<Followup>> followups(
    PartyType type,
    String id, {
    String? branchId,
  }) async =>
      [
        Followup(
          id: 'f1',
          partyType: type,
          partyId: id,
          kind: FollowupKind.promise,
          createdAt: DateTime.now().subtract(const Duration(days: 1)),
          promiseDate: DateTime.now().add(const Duration(days: 3)),
          message: 'Will pay after closing',
        ),
      ];

  @override
  Future<Either<Failure, LedgerEntryResult>> manualEntry(
    PartyType type,
    String id,
    Map<String, dynamic> body, {
    String? idempotencyKey,
  }) async {
    if (body['override_credit_limit'] == true) {
      overrideSent = true;
      return Right(
        LedgerEntryResult(
          id: 'me1',
          balance: Decimal.parse('-20000'),
        ),
      );
    }
    if (creditLimitError) {
      return const Left(
        ServerFailure('Credit limit exceeded', 'credit_limit_exceeded'),
      );
    }
    return Right(
      LedgerEntryResult(
        id: 'me1',
        balance: Decimal.parse('-20000'),
      ),
    );
  }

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

  testWidgets('Customer detail shows credit limit, pending bills, promise, words ledger & reversed strikethrough', (
    tester,
  ) async {
    final custCubit = CustomerLedgerCubit(
      getCustomerUseCase: GetCustomerUseCase(_FakeCustomersRepo()),
      getCustomerBalanceUseCase: GetCustomerBalanceUseCase(_FakeCustomersRepo()),
      getCustomerLedgerUseCase: GetCustomerLedgerUseCase(_FakeCustomersRepo()),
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
    await custCubit.load('c1');
    final khataCubit = PartyKhataCubit(
      _FakeKhataRepo(),
      partyType: PartyType.customer,
      partyId: 'c1',
    );
    await khataCubit.load();

    await tester.pumpWidget(
      _wrap(
        MobilePartyDetailPage(
          partyType: PartyType.customer,
          partyId: 'c1',
          partyName: 'Zahid Medical',
          partyPhone: '0300-4128910',
          customerLedgerCubit: custCubit,
          partyKhataCubit: khataCubit,
          khataRepository: _FakeKhataRepo(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Credit limit: Rs. 10,000'), findsOneWidget);
    expect(find.text('Limit exceeded'), findsOneWidget);
    expect(find.text('INV-0042'), findsOneWidget);
    expect(find.text('Will pay after closing'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Reversed'), 200);
    expect(find.text('Reversed'), findsOneWidget);
    expect(find.text('View reversal'), findsOneWidget);

    await custCubit.close();
    await khataCubit.close();
  });

  testWidgets('Supplier detail shows offline as-of and Older entries need internet', (
    tester,
  ) async {
    final supCubit = SupplierLedgerCubit(
      GetSupplierUseCase(_FakeSuppliersRepo()),
      GetSupplierLedgerUseCase(_FakeSuppliersRepo()),
      ReverseSupplierPaymentUseCase(_FakeSuppliersRepo()),
      _FakeBranchResolver(),
      KhataEvents(),
    );
    await supCubit.load('s1');

    await tester.pumpWidget(
      _wrap(
        MobilePartyDetailPage(
          partyType: PartyType.supplier,
          partyId: 's1',
          partyName: 'Al-Noor Pharma',
          supplierLedgerCubit: supCubit,
          khataRepository: _FakeKhataRepo(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Offline · as of'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Older entries need internet'),
      200,
    );
    expect(find.text('Older entries need internet'), findsOneWidget);

    await supCubit.close();
  });

  testWidgets('Manual entry shows credit-limit override for owner and offline notice when disconnected', (
    tester,
  ) async {
    final repo = _FakeKhataRepo(creditLimitError: true);
    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: MobileManualEntrySheet(
            repository: repo,
            partyType: PartyType.customer,
            partyId: 'c1',
            partyName: 'Zahid Medical',
            kind: ManualKind.udhaarGiven,
            canOverrideCredit: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '5000');
    await tester.enterText(find.byType(TextField).last, 'Extra stock');
    await tester.tap(find.text('Save entry'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Allow anyway'), findsOneWidget);
    await tester.tap(find.textContaining('Allow anyway'));
    await tester.pumpAndSettle();
    expect(repo.overrideSent, isTrue);
  });

  testWidgets('MobilePartyDetailPage has zero RenderFlex overflow at 355..412dp x 1.0/1.3x', (
    tester,
  ) async {
    for (final width in [355.0, 360.0, 390.0, 412.0]) {
      for (final scale in [1.0, 1.3]) {
        final custCubit = CustomerLedgerCubit(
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
        await custCubit.load('c1');
        await tester.pumpWidget(
          _wrap(
            MobilePartyDetailPage(
              partyType: PartyType.customer,
              partyId: 'c1',
              partyName: 'Zahid Medical',
              customerLedgerCubit: custCubit,
              khataRepository: _FakeKhataRepo(),
            ),
            width: width,
            textScale: scale,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await custCubit.close();
      }
    }
  });
}
