import 'package:dartz/dartz.dart' hide State;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/features/products/data/models/price_list_detail_models.dart';
import 'package:frantend/features/products/data/models/price_list_model.dart';
import 'package:frantend/features/products/domain/repositories/products_repository.dart';
import 'package:frantend/features/products/presentation/cubit/price_lists_cubit.dart';
import 'package:frantend/mobile/features/products/mobile_price_lists_page.dart';

/// One list, one item stored the way the server sends it ("1.0000").
class _PriceRepo implements ProductsRepository {
  final saved = <List<Map<String, dynamic>>>[];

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
          unitPrice: '35.0000',
          minQty: '1.0000',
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
  ) async {
    saved.add(items);
    return const Right(
      BulkPriceResponseModel(total: 1, created: 0, updated: 1, unchanged: 0),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// A TECNO KL7-like screen: 360 x 760 dp at 3x, a 24 dp status bar.
const _dpr = 3.0;
const _screen = Size(360, 760);
const _statusBar = 24.0;
const _keyboard = 300.0;

void _phone(WidgetTester tester, {required bool keyboard}) {
  tester.view.devicePixelRatio = _dpr;
  tester.view.physicalSize = _screen * _dpr;
  tester.view.padding = const FakeViewPadding(top: _statusBar * _dpr);
  tester.view.viewInsets = FakeViewPadding(
    bottom: keyboard ? _keyboard * _dpr : 0,
  );
}

Future<PriceListsCubit> _open(WidgetTester tester, _PriceRepo repo) async {
  addTearDown(tester.view.reset);
  _phone(tester, keyboard: false);
  final cubit = PriceListsCubit(productsRepository: repo);
  await cubit.loadPriceLists();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppMobileTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MobilePriceListsPage(
        access: const UserAccess(role: 'owner'),
        cubit: cubit,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return cubit;
}

void main() {
  testWidgets('the minimum quantity reads "1", not "1.0000"', (tester) async {
    final cubit = await _open(tester, _PriceRepo());

    expect(find.textContaining('Min qty: 1'), findsOneWidget);
    expect(find.textContaining('1.0000'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await cubit.close();
  });

  testWidgets(
    'with the keyboard open the price sheet stays below the status bar and '
    '"Save price" is reachable and saves',
    (tester) async {
      final repo = _PriceRepo();
      final cubit = await _open(tester, repo);

      await tester.tap(find.text('Panadol 500mg'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('price-item-sheet')), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('price-item-min-qty')))
            .controller!
            .text,
        '1',
      );

      // The keyboard comes up for the price field.
      await tester.tap(find.byKey(const Key('price-item-price')));
      _phone(tester, keyboard: true);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('price-item-price')), '40');
      await tester.pumpAndSettle();

      final sheet = tester.getRect(find.byKey(const Key('price-item-sheet')));
      expect(sheet.top, greaterThanOrEqualTo(_statusBar),
          reason: 'the title must not sit under the status bar');
      expect(sheet.height, lessThan(_screen.height - _statusBar - _keyboard + 1),
          reason: 'the sheet hugs its content above the keyboard');

      final save = find.byKey(const Key('price-item-save'));
      final button = tester.getRect(save);
      expect(button.bottom, lessThanOrEqualTo(_screen.height - _keyboard),
          reason: '"Save price" sits above the keyboard');
      expect(button.top, greaterThanOrEqualTo(_statusBar));

      // A real tap (hit-tested), not a callback invocation.
      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('price-item-sheet')), findsNothing);
      expect(repo.saved, hasLength(1));
      expect(repo.saved.single.single['price'], '40');
      expect(repo.saved.single.single['min_qty'], '1');
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await cubit.close();
    },
  );

  testWidgets('a tall sheet scrolls instead of hiding the button', (
    tester,
  ) async {
    final cubit = await _open(tester, _PriceRepo());
    await tester.tap(find.text('Panadol 500mg'));
    await tester.pumpAndSettle();

    // A large text size with the keyboard up leaves little room.
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    _phone(tester, keyboard: true);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'no overflow');

    final save = find.byKey(const Key('price-item-save'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    final button = tester.getRect(save);
    expect(button.bottom, lessThanOrEqualTo(_screen.height - _keyboard + 0.5));

    await tester.pumpWidget(const SizedBox.shrink());
    await cubit.close();
  });
}
