// BLK-M9-02: batch + expiry on the phone's Quick Add purchase line, and the
// credit sale detail showing what is really paid and due.
import 'package:dartz/dartz.dart' hide State;
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/identity/id_generator.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:frantend/features/auth/data/models/user_model.dart';
import 'package:frantend/features/cash_register/domain/usecases/cash_register_usecases.dart';
import 'package:frantend/features/customers/data/models/customer_model.dart';
import 'package:frantend/features/customers/domain/usecases/customer_usecases.dart';
import 'package:frantend/features/products/data/models/product_model.dart';
import 'package:frantend/features/products/domain/usecases/get_product_by_id_usecase.dart';
import 'package:frantend/features/quick_add/domain/barcode_normalizer.dart';
import 'package:frantend/features/quick_add/domain/quick_add_flow.dart';
import 'package:frantend/features/quick_add/domain/quick_add_models.dart';
import 'package:frantend/features/quick_add/domain/quick_add_repository.dart';
import 'package:frantend/features/quick_add/domain/quick_add_row.dart';
import 'package:frantend/features/quick_add/domain/quick_add_settings.dart';
import 'package:frantend/features/quick_add/presentation/cubit/quick_add_cubit.dart';
import 'package:frantend/features/sales/data/models/sale_response_model.dart';
import 'package:frantend/features/sales/domain/repositories/sales_repository.dart';
import 'package:frantend/features/sales/domain/usecases/sales_usecases.dart';
import 'package:frantend/features/sales/presentation/cubit/sale_detail_cubit.dart';
import 'package:frantend/mobile/features/products/mobile_quick_add_page.dart';
import 'package:frantend/mobile/features/sales/mobile_sale_detail_page.dart';
import 'package:intl/intl.dart';

// ── Quick Add fakes ─────────────────────────────────────────────────────

const _medicine = '8964000123456'; // tracks expiry
const _diapers = '8964000999999'; // does not

class _SeqIds extends IdGenerator {
  int _n = 0;
  @override
  String newId() => 'id-${++_n}';
}

class _MemDraftStore implements QuickAddDraftStore {
  QuickAddDraft? draft;
  @override
  Future<void> clear() async => draft = null;
  @override
  Future<QuickAddDraft?> load() async => draft;
  @override
  Future<void> save(QuickAddDraft d) async => draft = d;
}

class _FakeQuickAddRepo implements QuickAddRepository {
  _FakeQuickAddRepo({this.online = true, this.requireBatch = false});

  final bool online;
  final bool requireBatch;
  QuickAddRequest? submitted;

  @override
  bool get isOnline => online;
  @override
  Stream<bool> get onlineChanges => const Stream.empty();
  @override
  String? get branchId => 'b1';
  @override
  Future<QuickAddSettings> settings() async =>
      QuickAddSettings(requireBatch: requireBatch);
  @override
  Stream<QuickAddSettings> get settingsChanges => const Stream.empty();
  @override
  Future<QuickAddOptions> options() async => const QuickAddOptions(
        suppliers: [PickOption('sup1', 'Al-Noor Pharma')],
      );

  @override
  Future<KnownProduct?> findLocal(NormalizedBarcode barcode) async {
    if (barcode.canonical == _medicine) {
      return KnownProduct(
        id: 'p1',
        name: 'Panadol 500mg',
        costPrice: Decimal.parse('25'),
        salePrice: Decimal.parse('35'),
        trackExpiry: true,
      );
    }
    if (barcode.canonical == _diapers) {
      return KnownProduct(
        id: 'p2',
        name: 'Baby Diapers',
        costPrice: Decimal.parse('1800'),
        salePrice: Decimal.parse('2100'),
      );
    }
    return null;
  }

  @override
  Future<ProductLookup?> lookupRemote(
    NormalizedBarcode barcode, {
    Duration timeout = const Duration(milliseconds: 1500),
  }) async => null;

  @override
  Future<Either<Failure, QuickAddResponse>> submit(
    QuickAddRequest request, {
    required String idempotencyKey,
  }) async {
    submitted = request;
    return Right(
      QuickAddResponse(
        created: 0,
        updated: request.rows.length,
        failed: 0,
        lines: [
          for (final r in request.rows)
            QuickAddLineResult(
              clientLineId: r.id,
              outcome: LineOutcome.updated,
            ),
        ],
      ),
    );
  }

  @override
  Future<void> writeThrough(
    QuickAddRequest request,
    QuickAddResponse response,
  ) async {}
}

// ── Sale detail fakes ───────────────────────────────────────────────────

class _FakeSalesRepo implements SalesRepository {
  _FakeSalesRepo(this.sale);
  final SaleResponseModel sale;

  @override
  Future<Either<Failure, SaleResponseModel>> getSaleById(String id) async =>
      Right(sale);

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
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

SaleResponseModel _sale(List<(String, String)> payments) => SaleResponseModel(
      id: 's1',
      branchId: 'b1',
      saleNumber: 'INV-20261204-0002',
      saleType: 'pos',
      saleStatus: 'completed',
      soldAt: DateTime(2026, 12, 4, 15).toIso8601String(),
      subtotal: '120',
      totalDiscount: '0',
      totalTax: '0',
      totalAmount: '120',
      lines: const [
        SaleLineModel(
          id: 'l1',
          productId: 'p1',
          productName: 'Panadol 500mg',
          qty: '4',
          unitPrice: '30',
          lineTotal: '120',
        ),
      ],
      payments: [
        for (var i = 0; i < payments.length; i++)
          SalePaymentModel(
            id: 'pay$i',
            paymentMethod: payments[i].$1,
            amount: payments[i].$2,
          ),
      ],
    );

// ── helpers ─────────────────────────────────────────────────────────────

Widget _wrap(
  Widget child, {
  double width = 390,
  double height = 844,
  double textScale = 1.0,
  double keyboard = 0,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: Size(width, height),
      textScaler: TextScaler.linear(textScale),
      viewInsets: EdgeInsets.only(bottom: keyboard),
    ),
    child: MaterialApp(
      theme: AppMobileTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

Future<QuickAddCubit> _startCubit(
  _FakeQuickAddRepo repo, {
  _MemDraftStore? drafts,
}) async {
  final cubit = QuickAddCubit(
    repository: repo,
    draftStore: drafts ?? _MemDraftStore(),
    ids: _SeqIds(),
  );
  await cubit.start();
  cubit.setMode(QuickAddMode.purchase);
  cubit.setSupplier('sup1', 'Al-Noor Pharma');
  return cubit;
}

Future<void> _pumpQuickAdd(
  WidgetTester tester,
  QuickAddCubit cubit, {
  double width = 390,
  double height = 844,
  double textScale = 1.0,
  double keyboard = 0,
}) async {
  await tester.pumpWidget(
    _wrap(
      MobileQuickAddPage(
        access: const UserAccess(role: 'owner'),
        cubit: cubit,
        showCamera: false,
      ),
      width: width,
      height: height,
      textScale: textScale,
      keyboard: keyboard,
    ),
  );
  await tester.pump();
}

Future<void> _scanBoth(QuickAddCubit cubit, WidgetTester tester) async {
  await cubit.scan(_medicine);
  await cubit.scan(_diapers);
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _dispose(WidgetTester tester, QuickAddCubit cubit) async {
  await tester.pumpWidget(const SizedBox.shrink());
  // close() cancels stream subscriptions; do not block tearDown on it.
  cubit.close();
}

Finder _expiryField() => find.byWidgetPredicate(
      (w) => w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('qa-expiry-'),
    );

Finder _batchField() => find.byWidgetPredicate(
      (w) => w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('qa-batch-'),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Quick Add purchase: batch + expiry (BLK-M9-02)', () {
    testWidgets('fields only on the expiry-tracked line; required before Save',
        (tester) async {
      final repo = _FakeQuickAddRepo();
      final cubit = await _startCubit(repo);
      await _pumpQuickAdd(tester, cubit);
      await _scanBoth(cubit, tester);

      expect(find.text('Panadol 500mg'), findsOneWidget);
      expect(find.text('Baby Diapers'), findsOneWidget);
      // One batch + one expiry field: the medicine's. Diapers have none.
      expect(_batchField(), findsOneWidget);
      expect(_expiryField(), findsOneWidget);
      expect(find.text('Batch no.'), findsOneWidget);
      expect(find.text('Expiry date *'), findsOneWidget);

      await tester.ensureVisible(find.text('Save all (2)'));
      await tester.tap(find.text('Save all (2)'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(repo.submitted, isNull);
      expect(find.text('Type the expiry date'), findsOneWidget);
      expect(find.byKey(const Key('qa-banner')), findsOneWidget);

      await _dispose(tester, cubit);
    });

    testWidgets('date picker + batch go out in the desktop payload',
        (tester) async {
      final repo = _FakeQuickAddRepo();
      final cubit = await _startCubit(repo);
      await _pumpQuickAdd(tester, cubit);
      await _scanBoth(cubit, tester);

      await tester.ensureVisible(_batchField());
      await tester.enterText(_batchField(), 'B2412');
      await tester.pump();
      await tester.ensureVisible(_expiryField());
      await tester.pumpAndSettle();
      await tester.tap(_expiryField());
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      // The keyboard does not come back for the batch field after picking.
      expect(FocusManager.instance.primaryFocus is FocusScopeNode, isTrue);

      final medicine = cubit.state.rows.firstWhere((r) => r.name == 'Panadol 500mg');
      expect(medicine.batchNo, 'B2412');
      expect(medicine.expiry, isNotNull);
      final now = DateTime.now();
      expect(medicine.expiry!.isBefore(DateTime(now.year, now.month, now.day)), isFalse);
      // The chosen date is shown on the line.
      expect(
        find.text(DateFormat('dd MMM yy').format(medicine.expiry!)),
        findsOneWidget,
      );

      await tester.ensureVisible(find.text('Save all (2)'));
      await tester.tap(find.text('Save all (2)'));
      await tester.pump(const Duration(milliseconds: 300));

      final request = repo.submitted;
      expect(request, isNotNull);
      expect(request!.mode, QuickAddMode.purchase);
      final lines = {for (final r in request.rows) r.name: quickAddLineJson(r)};
      expect(lines['Panadol 500mg']!['track_expiry'], isTrue);
      expect(lines['Panadol 500mg']!['batch_no'], 'B2412');
      expect(lines['Panadol 500mg']!['expiry_date'], isoDate(medicine.expiry));
      expect(lines['Baby Diapers']!.containsKey('batch_no'), isFalse);
      expect(lines['Baby Diapers']!.containsKey('expiry_date'), isFalse);
      // The earlier "Please fix the red items" is gone once all lines saved.
      expect(cubit.state.feedback, isNull);

      await tester.pumpAndSettle();
      await _dispose(tester, cubit);
    });

    testWidgets('"batch required" setting shows a required batch on every line',
        (tester) async {
      final repo = _FakeQuickAddRepo(requireBatch: true);
      final cubit = await _startCubit(repo);
      await _pumpQuickAdd(tester, cubit);
      await _scanBoth(cubit, tester);

      expect(find.text('Batch no. *'), findsNWidgets(2));
      expect(_expiryField(), findsOneWidget);

      await _dispose(tester, cubit);
    });

    testWidgets('offline: Save keeps the draft (batch + expiry) on the phone',
        (tester) async {
      final repo = _FakeQuickAddRepo(online: false);
      final drafts = _MemDraftStore();
      final cubit = await _startCubit(repo, drafts: drafts);
      await _pumpQuickAdd(tester, cubit);
      await _scanBoth(cubit, tester);

      final id = cubit.state.rows.firstWhere((r) => r.name == 'Panadol 500mg').id;
      cubit.setText(id, QuickAddField.batch, 'B2412');
      cubit.setExpiry(id, DateTime(2028, 6, 30));
      await tester.pump();

      await tester.ensureVisible(find.text('Save all (2)'));
      await tester.tap(find.text('Save all (2)'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(repo.submitted, isNull);
      expect(find.textContaining('Your list is safe on this device'), findsOneWidget);
      final saved = drafts.draft!.rows.firstWhere((r) => r.name == 'Panadol 500mg');
      expect(saved.batchNo, 'B2412');
      expect(saved.expiry, DateTime(2028, 6, 30));

      await _dispose(tester, cubit);
    });

    testWidgets('no RenderFlex overflow at 355..412 dp x 1.0/1.3, keyboard up',
        (tester) async {
      for (final width in const [355.0, 360.0, 390.0, 412.0]) {
        for (final scale in const [1.0, 1.3]) {
          for (final keyboard in const [0.0, 280.0]) {
            final repo = _FakeQuickAddRepo(requireBatch: true);
            final cubit = await _startCubit(repo);
            await _pumpQuickAdd(
              tester,
              cubit,
              width: width,
              height: 640,
              textScale: scale,
              keyboard: keyboard,
            );
            await _scanBoth(cubit, tester);
            cubit.validateAll(); // red errors under the fields too
            await tester.pump();
            expect(
              tester.takeException(),
              isNull,
              reason: '${width}dp x$scale keyboard=$keyboard',
            );
            expect(find.text('Save all (2)'), findsOneWidget);
            await _dispose(tester, cubit);
          }
        }
      }
    });
  });

  group('Credit sale detail', () {
    Future<SaleDetailCubit> pumpDetail(
      WidgetTester tester,
      SaleResponseModel sale, {
      double width = 390,
      double textScale = 1.0,
    }) async {
      final cubit = SaleDetailCubit(
        getSaleByIdUseCase: GetSaleByIdUseCase(_FakeSalesRepo(sale)),
        cancelSaleUseCase: CancelSaleUseCase(_FakeSalesRepo(sale)),
        voidSaleUseCase: VoidSaleUseCase(_FakeSalesRepo(sale)),
        getCustomerUseCase: _FakeGetCustomer(),
        getProductByIdUseCase: _FakeGetProduct(),
        getRegisterShiftByIdUseCase: _FakeGetShift(),
        authLocalDataSource: _FakeAuthLocal(),
      );
      await cubit.load('s1');
      await tester.pumpWidget(
        _wrap(
          MobileSaleDetailPage(saleId: 's1', cubit: cubit),
          width: width,
          height: 640,
          textScale: textScale,
        ),
      );
      await tester.pumpAndSettle();
      return cubit;
    }

    testWidgets('full Udhaar: Credit, due Rs. 120, paid Rs. 0', (tester) async {
      final cubit = await pumpDetail(tester, _sale([('credit', '120.00')]));

      expect(find.text('Credit'), findsOneWidget);
      // "Paid" is only the totals row label now, never the status chip.
      expect(find.text('Paid'), findsOneWidget);
      expect(find.byKey(const Key('sale-detail-due')), findsOneWidget);
      expect(find.text('Due Rs. 120'), findsOneWidget);
      expect(find.text('Rs. 0'), findsOneWidget); // Paid
      expect(find.text('Udhaar (on khata)'), findsNWidgets(2));
      await tester.scrollUntilVisible(find.text('Balance due'), 100);
      expect(find.text('Balance due'), findsOneWidget);

      await cubit.close();
    });

    testWidgets('partial: cash Rs. 50 paid, Rs. 70 due', (tester) async {
      final cubit = await pumpDetail(
        tester,
        _sale([('cash', '50.00'), ('credit', '70.00')]),
      );

      expect(find.text('Credit'), findsOneWidget);
      expect(find.text('Due Rs. 70'), findsOneWidget);
      expect(find.text('Cash'), findsOneWidget);
      expect(find.text('Rs. 50'), findsNWidgets(2)); // payment row + Paid
      expect(find.text('Rs. 70'), findsNWidgets(3)); // Udhaar row x2 + due

      await cubit.close();
    });

    testWidgets('cash sale still says Paid', (tester) async {
      final cubit = await pumpDetail(tester, _sale([('cash', '120.00')]));

      expect(find.text('Paid'), findsNWidgets(2)); // chip + totals row
      expect(find.byKey(const Key('sale-detail-due')), findsNothing);
      expect(find.text('Balance due'), findsNothing);

      await cubit.close();
    });

    testWidgets('no overflow at 355..412 dp x 1.0/1.3', (tester) async {
      for (final width in const [355.0, 360.0, 390.0, 412.0]) {
        for (final scale in const [1.0, 1.3]) {
          final cubit = await pumpDetail(
            tester,
            _sale([('cash', '50.00'), ('credit', '70.00')]),
            width: width,
            textScale: scale,
          );
          expect(tester.takeException(), isNull, reason: '${width}dp x$scale');
          await cubit.close();
        }
      }
    });
  });
}
