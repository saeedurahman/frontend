import 'dart:typed_data';

import 'package:dartz/dartz.dart' hide State;
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/identity/id_generator.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/platform/file_saver_service.dart';
import 'package:frantend/features/product_import/data/import_file_picker.dart';
import 'package:frantend/features/product_import/domain/import_models.dart';
import 'package:frantend/features/product_import/domain/import_repository.dart';
import 'package:frantend/features/product_import/presentation/cubit/product_import_cubit.dart';
import 'package:frantend/features/products/data/models/price_list_detail_models.dart';
import 'package:frantend/features/products/data/models/price_list_model.dart';
import 'package:frantend/features/products/domain/repositories/products_repository.dart';
import 'package:frantend/features/products/presentation/cubit/price_lists_cubit.dart';
import 'package:frantend/features/quick_add/domain/barcode_normalizer.dart';
import 'package:frantend/features/quick_add/domain/quick_add_models.dart';
import 'package:frantend/features/quick_add/domain/quick_add_repository.dart';
import 'package:frantend/features/quick_add/domain/quick_add_settings.dart';
import 'package:frantend/features/quick_add/presentation/cubit/quick_add_cubit.dart';
import 'package:frantend/mobile/features/products/mobile_price_lists_page.dart';
import 'package:frantend/mobile/features/products/mobile_product_import_page.dart';
import 'package:frantend/mobile/features/products/mobile_quick_add_page.dart';

class _SeqIds extends IdGenerator {
  int _n = 0;
  @override
  String newId() => 'id-${++_n}';
}

class _MemDraftStore implements QuickAddDraftStore {
  QuickAddDraft? _draft;
  @override
  Future<void> clear() async => _draft = null;
  @override
  Future<QuickAddDraft?> load() async => _draft;
  @override
  Future<void> save(QuickAddDraft draft) async => _draft = draft;
}

class _FakeQuickAddRepo implements QuickAddRepository {
  bool savedCalled = false;

  @override
  bool get isOnline => true;

  @override
  Stream<bool> get onlineChanges => const Stream.empty();

  @override
  String? get branchId => 'b1';

  @override
  Future<QuickAddSettings> settings() async => QuickAddSettings();

  @override
  Stream<QuickAddSettings> get settingsChanges => const Stream.empty();

  @override
  Future<QuickAddOptions> options() async => const QuickAddOptions(
    suppliers: [PickOption('sup1', 'Al-Noor Pharma')],
  );

  @override
  Future<KnownProduct?> findLocal(NormalizedBarcode barcode) async {
    if (barcode.canonical == '8964000123456') {
      return KnownProduct(
        id: 'p1',
        name: 'Panadol 500mg',
        costPrice: Decimal.parse('25'),
        salePrice: Decimal.parse('35'),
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
    savedCalled = true;
    return Right(
      QuickAddResponse(
        created: request.rows.length,
        updated: 0,
        failed: 0,
        lines: [
          for (final r in request.rows)
            QuickAddLineResult(
              clientLineId: r.id,
              outcome: LineOutcome.created,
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

class _FakeImportRepo implements ProductImportRepository {
  bool undoCalled = false;
  bool appliedOnce = false;

  @override
  bool get isOnline => true;

  @override
  Stream<bool> get onlineChanges => const Stream.empty();

  @override
  String? get branchId => 'b1';

  @override
  Future<ImportPickOptions> options() async => const ImportPickOptions(
    categories: [PickOption('c1', 'Medicine')],
    units: [PickOption('u1', 'Strip')],
  );

  @override
  Future<Either<Failure, List<ImportBatch>>> batches() async => Right([
    if (appliedOnce)
      ImportBatch(
        id: 'batch-1',
        filename: 'catalog.csv',
        status: ImportBatchStatus.active,
        createdCount: 3,
        updatedCount: 1,
        canUndo: !undoCalled,
      ),
  ]);

  @override
  Future<Either<Failure, ImportReport>> run(
    ImportFile file,
    ImportOptions options, {
    required bool dryRun,
  }) async {
    if (!dryRun) appliedOnce = true;
    return Right(
      ImportReport(
        dryRun: dryRun,
        summary: const ImportSummary(create: 3, update: 1, errors: 0),
        batchId: dryRun ? null : 'batch-1',
      ),
    );
  }

  @override
  Future<void> refreshCatalog() async {}

  @override
  Future<Either<Failure, UndoResult>> undo(String batchId) async {
    undoCalled = true;
    return const Right(UndoResult(productsRemoved: 3, productsRestored: 1));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFileSaver implements FileSaverService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeImportPicker extends ImportFilePicker {
  _FakeImportPicker() : super(_FakeFileSaver());

  @override
  Future<PickedFile?> pick() async => PickedOk(
    ImportFile(
      name: 'catalog.csv',
      bytes: Uint8List.fromList('name,price\nPanadol,35\n'.codeUnits),
      kind: ImportFileKind.csv,
    ),
  );
}

class _FakePriceRepo implements ProductsRepository {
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
      items: [
        PriceListItemDetailModel(
          id: 'i1',
          priceListId: 'pl1',
          productId: 'p1',
          productName: 'Panadol 500mg',
          unitPrice: '35',
          minQty: '1',
        ),
      ],
      total: 1,
      skip: 0,
      limit: 50,
    ),
  );

  @override
  Future<Either<Failure, BulkPriceResponseModel>> bulkUpsertPriceItems(
    String id,
    List<Map<String, dynamic>> items,
  ) async => const Right(
    BulkPriceResponseModel(total: 1, created: 0, updated: 1, unchanged: 0),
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

  testWidgets('MobileQuickAddPage scans known & unknown barcodes and saves all', (
    tester,
  ) async {
    final repo = _FakeQuickAddRepo();
    final cubit = QuickAddCubit(
      repository: repo,
      draftStore: _MemDraftStore(),
      ids: _SeqIds(),
    );
    await cubit.start();

    await tester.pumpWidget(
      _wrap(
        MobileQuickAddPage(
          access: const UserAccess(role: 'owner'),
          cubit: cubit,
          showCamera: false,
        ),
      ),
    );
    await tester.pump();

    // Known barcode
    await tester.enterText(find.byType(TextField).first, '8964000123456');
    await tester.tap(find.text('Add'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Known'), findsOneWidget);
    expect(find.text('Panadol 500mg'), findsOneWidget);

    // Unknown barcode -> asks for name
    await tester.enterText(find.byType(TextField).first, '1234567890123');
    await tester.tap(find.text('Add'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Needs name'), findsOneWidget);

    await tester.enterText(
      find.byWidgetPredicate(
        (w) => w is TextFormField && w.key.toString().contains('needsName'),
      ),
      'Brufen Syrup',
    );
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('Save all (2)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(repo.savedCalled, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    // QuickAddCubit.close() cancels stream subscriptions; do not block test tearDown.
    cubit.close();
  });

  testWidgets('MobileProductImportPage picks file, reviews, applies, and undoes within 24h', (
    tester,
  ) async {
    final repo = _FakeImportRepo();
    final cubit = ProductImportCubit(repository: repo);
    await cubit.start();

    await tester.pumpWidget(
      _wrap(
        MobileProductImportPage(
          cubit: cubit,
          filePicker: _FakeImportPicker(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Choose file'));
    await tester.pumpAndSettle();
    expect(find.text('3 new · 1 updates · 0 problems'), findsOneWidget);

    final importBtn = find.text('Import products').first;
    await tester.ensureVisible(importBtn);
    await tester.tap(importBtn);
    await tester.pumpAndSettle();
    expect(find.text('Import complete'), findsOneWidget);

    await tester.ensureVisible(find.text('Undo import (24h)'));
    await tester.tap(find.text('Undo import (24h)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('3 products removed'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    cubit.close();
  });

  testWidgets('MobilePriceListsPage displays lists & items and fits 355..412dp x 1.3x', (
    tester,
  ) async {
    final repo = _FakePriceRepo();
    final cubit = PriceListsCubit(productsRepository: repo);
    await cubit.loadPriceLists();

    for (final width in [355.0, 360.0, 390.0, 412.0]) {
      for (final scale in [1.0, 1.3]) {
        await tester.pumpWidget(
          _wrap(
            MobilePriceListsPage(
              key: ValueKey('pl-$width-$scale'),
              access: const UserAccess(role: 'owner'),
              cubit: cubit,
            ),
            width: width,
            textScale: scale,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Panadol 500mg'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    }

    await tester.pumpWidget(const SizedBox.shrink());
    cubit.close();
  });
}
