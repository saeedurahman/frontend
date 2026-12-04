import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/storage/preferences_storage.dart';
import 'package:frantend/core/sync/sync_engine.dart';
import 'package:frantend/core/sync/sync_models.dart';
import 'package:frantend/core/sync/sync_store.dart';
import 'package:frantend/mobile/features/home/mobile_home_view.dart';
import 'package:frantend/mobile/gallery/m2_s1_debug_preview.dart';
import 'package:frantend/mobile/shell/mobile_access_map.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../sync/sync_rig.dart';

const _order = [
  'settings',
  'category',
  'product',
  'price_list_item',
  'customer',
  'stock_level',
  'sale_summary',
  'supplier',
];

SyncChange _row(String entity) => SyncChange(
  entity: entity,
  id: '$entity-1',
  op: 'upsert',
  seq: 1,
  data: {'id': '$entity-1'},
);

/// The preview cubit, with a branch that has no products (yet).
PreviewPosCubit _emptyCatalog() {
  final cubit = createSeededPreviewPosCubit(totalCount: 0);
  // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
  cubit.emit(cubit.state.copyWith(
    catalog: cubit.state.catalog.copyWith(
      products: const [],
      isLoadingProducts: false,
    ),
  ));
  return cubit;
}

void main() {
  late SyncRig rig;

  setUp(() {
    rig = SyncRig();
    sl.registerSingleton<SyncEngine>(rig.engine);
  });

  tearDown(() async {
    await sl.unregister<SyncEngine>();
    await rig.dispose();
  });

  testWidgets(
    'an empty Home says "Preparing your shop…" until the catalog has '
    'arrived, then shows the real empty state without a Refresh',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = PreferencesStorage(await SharedPreferences.getInstance());
      final posCubit = _emptyCatalog();
      final customers = createPreviewCustomersCubit();
      final suppliers = createPreviewSuppliersCubit();
      addTearDown(() async {
        await posCubit.close();
        await customers.close();
        await suppliers.close();
      });

      // First sign-in: the first page is still on its way.
      await tester.runAsync(rig.engine.refreshState);
      expect(rig.engine.state.catalogReady, isFalse);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppMobileTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: MobileHomeContent(
              permittedModes: MobileHomeMode.values,
              posCubit: posCubit,
              customersCubit: customers,
              suppliersCubit: suppliers,
              autoInitCubits: false,
              preferences: prefs,
              counterName: 'Main counter',
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('preparing-shop')), findsOneWidget);
      expect(find.text('Preparing your shop…'), findsOneWidget);
      expect(find.byKey(const Key('home-no-products')), findsNothing);
      expect(find.text('No products in this branch yet.'), findsNothing);

      // Products are in but customers and stock are not: still preparing.
      await tester.runAsync(() async {
        await rig.store.noteSnapshotProgress(_order, [_row('product')]);
        await rig.engine.refreshState();
      });
      await tester.pump();
      expect(find.byKey(const Key('preparing-shop')), findsOneWidget);

      // The download moved on to the sales history: the catalog is complete
      // and this branch really has no products. No tap needed.
      await tester.runAsync(() async {
        await rig.store.noteSnapshotProgress(_order, [_row('sale_summary')]);
        await rig.engine.refreshState();
      });
      await tester.pump();

      expect(find.byKey(const Key('preparing-shop')), findsNothing);
      expect(find.byKey(const Key('home-no-products')), findsOneWidget);
      expect(find.text('Refresh'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('a stuck first download offers "Try again"', (tester) async {
    final prefs = PreferencesStorage(await SharedPreferences.getInstance());
    final posCubit = _emptyCatalog();
    final customers = createPreviewCustomersCubit();
    final suppliers = createPreviewSuppliersCubit();
    addTearDown(() async {
      await posCubit.close();
      await customers.close();
      await suppliers.close();
    });
    rig.server.offline = true;
    await tester.runAsync(() async {
      await rig.engine.refreshState();
      await rig.sync();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppMobileTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: MobileHomeContent(
            permittedModes: MobileHomeMode.values,
            posCubit: posCubit,
            customersCubit: customers,
            suppliersCubit: suppliers,
            autoInitCubits: false,
            preferences: prefs,
            counterName: 'Main counter',
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text("Can't download your shop yet"), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('No products in this branch yet.'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('the readiness keys survive in the store between app opens', () async {
    await rig.store.noteSnapshotProgress(_order, [_row('sale_summary')]);
    rig.restart();
    expect(await rig.store.catalogReady, isTrue);
    expect(await rig.store.entitiesReady(SyncStore.supplierEntities), isFalse);
  });
}
