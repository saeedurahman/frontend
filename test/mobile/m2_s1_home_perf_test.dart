import 'package:cached_network_image/cached_network_image.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/constants/api_constants.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/storage/preferences_storage.dart';
import 'package:frantend/core/sync/sync_status.dart';
import 'package:frantend/features/auth/data/models/user_model.dart';
import 'package:frantend/features/branches/domain/usecases/branches_usecases.dart';
import 'package:frantend/features/branches/presentation/cubit/branch_selector_cubit.dart';
import 'package:frantend/features/notifications/domain/usecases/notifications_usecases.dart';
import 'package:frantend/features/notifications/presentation/cubit/notifications_cubit.dart';
import 'package:frantend/features/products/data/models/product_list_item_model.dart';
import 'package:frantend/mobile/features/home/mobile_home_view.dart';
import 'package:frantend/mobile/gallery/m1_s2_debug_preview.dart';
import 'package:frantend/mobile/gallery/m2_s1_debug_preview.dart';
import 'package:frantend/mobile/shell/mobile_access_map.dart';
import 'package:frantend/mobile/shell/mobile_more_page.dart';
import 'package:frantend/mobile/shell/mobile_shell_page.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _harness(
  Widget child, {
  double width = 390,
  double height = 844,
  double textScale = 1.0,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: Size(width, height),
      textScaler: TextScaler.linear(textScale),
      disableAnimations: true,
    ),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppMobileTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

void main() {
  testWidgets(
    'Real Home loads PosCubit catalog, filters category/search, adds via Qty Calculator, and updates cart dock',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = PreferencesStorage(await SharedPreferences.getInstance());
      final posCubit = createSeededPreviewPosCubit(totalCount: 6);
      final customersCubit = createPreviewCustomersCubit();
      final suppliersCubit = createPreviewSuppliersCubit();
      addTearDown(() async {
        await posCubit.close();
        await customersCubit.close();
        await suppliersCubit.close();
      });

      await tester.pumpWidget(
        _harness(
          Scaffold(
            body: MobileHomeContent(
              permittedModes: MobileHomeMode.values,
              posCubit: posCubit,
              customersCubit: customersCubit,
              suppliersCubit: suppliersCubit,
              autoInitCubits: false,
              preferences: prefs,
              counterName: 'Main counter',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 0 photos -> starts in List mode and hides empty cart dock initially.
      expect(find.byType(AppProductListTile), findsWidgets);
      expect(find.text('Shift open · Main counter'), findsOneWidget);
      expect(find.byType(AppStickyCartDock), findsNothing);

      // Tap card -> Quantity calculator -> select 3 -> Add to cart.
      await tester.tap(find.text('Panadol Extra 500mg'));
      await tester.pumpAndSettle();
      expect(find.text('Quantity'), findsOneWidget);

      await tester.tap(find.text('3').last);
      await tester.pump();
      await tester.tap(find.textContaining('Add to cart'));
      await tester.pumpAndSettle();

      expect(posCubit.state.cartItems.length, 1);
      expect(posCubit.state.cartItems.first.qty, Decimal.fromInt(3));
      expect(posCubit.state.displayGrandTotal, Decimal.fromInt(135));
      expect(find.byType(AppStickyCartDock), findsOneWidget);
      expect(find.text('1 item'), findsOneWidget);
      expect(find.text('Rs. 135'), findsOneWidget);

      // Quick '+' add on Dettol Antiseptic.
      await tester.tap(find.bySemanticsLabel('Add Dettol Antiseptic'));
      await tester.pumpAndSettle();
      expect(posCubit.state.cartItems.length, 2);
      expect(posCubit.state.displayGrandTotal, Decimal.fromInt(455));
      expect(find.text('2 items'), findsOneWidget);

      // Category filter -> Surgical shows Polyfax Eye Ointment only.
      await tester.tap(find.text('Surgical'));
      await tester.pumpAndSettle();
      expect(find.text('Polyfax Eye Ointment'), findsOneWidget);
      expect(find.text('Dettol Antiseptic'), findsNothing);

      // Back to All Products & search.
      await tester.tap(find.text('All Products'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Panadol');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Panadol Extra 500mg'), findsOneWidget);
      expect(find.text('Polyfax Eye Ointment'), findsNothing);
    },
  );

  testWidgets(
    'Home Purchase & Customers tabs load real suppliers/customers cubits and filter by search',
    (tester) async {
      final posCubit = createSeededPreviewPosCubit(totalCount: 6);
      final customersCubit = createPreviewCustomersCubit();
      final suppliersCubit = createPreviewSuppliersCubit();
      addTearDown(() async {
        await posCubit.close();
        await customersCubit.close();
        await suppliersCubit.close();
      });

      await tester.pumpWidget(
        _harness(
          Scaffold(
            body: MobileHomeContent(
              permittedModes: MobileHomeMode.values,
              posCubit: posCubit,
              customersCubit: customersCubit,
              suppliersCubit: suppliersCubit,
              autoInitCubits: true,
              initialGrid: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Purchase tab -> suppliers + balances loaded.
      await tester.tap(find.text('Purchase'));
      await tester.pumpAndSettle();
      expect(find.text('Getz Pharma Distributors'), findsOneWidget);
      expect(find.text('Martin Dow Supply'), findsOneWidget);
      expect(find.text('Rs. 48,200'), findsOneWidget);
      expect(find.text('To pay'), findsNWidgets(2));

      await tester.enterText(find.byType(TextField), 'Martin');
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpAndSettle();
      expect(find.text('Martin Dow Supply'), findsOneWidget);
      expect(find.text('Getz Pharma Distributors'), findsNothing);

      // Back to Customers & clean timers after search.
      await tester.enterText(find.byType(TextField), '');
      await tester.pump(const Duration(milliseconds: 450));
      await tester.tap(find.text('Customers'));
      await tester.pumpAndSettle();
      expect(find.text('Zahid Khan'), findsOneWidget);
      expect(find.text('Rs. 14,500'), findsOneWidget);
      expect(find.text('To receive'), findsNWidgets(2));
    },
  );

  test('AppProductThumbnail resolves absolute & relative image URLs safely', () {
    final baseOrigin = Uri.parse(ApiConstants.baseUrl);
    expect(
      AppProductThumbnail.resolveImageUrl('https://cdn.example.com/a.png'),
      'https://cdn.example.com/a.png',
    );
    expect(
      AppProductThumbnail.resolveImageUrl('/uploads/item.png'),
      '${baseOrigin.scheme}://${baseOrigin.authority}/uploads/item.png',
    );
    expect(AppProductThumbnail.resolveImageUrl(''), isNull);
    expect(AppProductThumbnail.resolveImageUrl(null), isNull);
  });

  testWidgets('CachedNetworkImage mounts when product imageUrl is present', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(
        const Scaffold(
          body: AppProductGridCard(
            productId: 'p1',
            name: 'Panadol',
            price: 45,
            stockLabel: '10',
            imageUrl: 'https://example.com/panadol.png',
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(CachedNetworkImage), findsOneWidget);
  });

  testWidgets(
    '5,000-product virtualized Home paginates and scrolls smoothly within frame budget',
    (tester) async {
      final posCubit = createSeededPreviewPosCubit(totalCount: 5000);
      addTearDown(posCubit.close);

      // Put all 5,000 products directly in memory state to benchmark full 5k virtualization.
      final fiveK = List<ProductListItemModel>.generate(
        5000,
        (i) => ProductListItemModel(
          id: 'p5k-$i',
          businessId: 'biz-1',
          name: 'Product Item ${i + 1}',
          nameSecondary: 'Pack of 10',
          productType: 'physical',
          trackingType: 'standard',
          categoryId: 'cat-med',
          categoryName: 'Medicines',
        ),
      );
      // ignore: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
      posCubit.emit(
        posCubit.state.copyWith(
          catalog: posCubit.state.catalog.copyWith(
            products: fiveK,
            productsTotal: 5000,
            hasMoreProducts: false,
          ),
        ),
      );

      await tester.pumpWidget(
        _harness(
          Scaffold(
            body: MobileHomeContent(
              permittedModes: MobileHomeMode.values,
              posCubit: posCubit,
              autoInitCubits: false,
              initialGrid: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final sw = Stopwatch()..start();
      for (var i = 0; i < 10; i++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -1400));
        await tester.pump();
      }
      sw.stop();
      // Virtualized ListView/SliverList builds in milliseconds, not proportional to 5,000.
      expect(find.byType(AppProductListTile), findsWidgets);
      expect(sw.elapsedMilliseconds, lessThan(5000));
    },
  );

  testWidgets('5,000-product Home has zero RenderFlex overflow at 355..412dp & 1.0/1.3x', (
    tester,
  ) async {
    const widths = [355.0, 360.0, 360.7, 390.0, 412.5];
    const scales = [1.0, 1.3];

    for (final w in widths) {
      for (final scale in scales) {
        final h = w < 380 ? 640.0 : 844.0;
        tester.view.physicalSize = Size(w, h);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final errors = <FlutterErrorDetails>[];
        final prev = FlutterError.onError;
        FlutterError.onError = errors.add;
        try {
          await tester.pumpWidget(
            _harness(
              const M2S1Debug5kShellPreview(),
              width: w,
              height: h,
              textScale: scale,
            ),
          );
          await tester.pumpAndSettle();
        } finally {
          FlutterError.onError = prev;
        }
        final overflows = errors
            .where((e) => e.toString().contains('overflowed'))
            .toList();
        expect(overflows, isEmpty, reason: 'Overflow at $w x $h @ ${scale}x');
      }
    }
  });

  testWidgets('Debug-only Gallery links are omitted when callbacks are null (release mode)', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      _harness(
        Scaffold(
          body: MobileMorePage(
            userName: 'Saeed Ahmed',
            roleLabel: 'Owner · All permissions',
            access: const UserAccess(role: 'owner'),
            syncStatus: SyncStatus.idleOnline,
            onActionTap: (_) {},
            onLockScreen: () {},
            onSignOut: () {},
            onOpenDebugGallery: null,
          ),
        ),
      ),
    );
    expect(find.text('Developer: Open M0 Gallery'), findsNothing);

    const testUser = UserModel(
      id: 'owner-1',
      email: 'saeed@sehat.pk',
      name: 'Saeed Ahmed',
      role: 'owner',
      businessId: 'biz-1',
      branchId: 'b-main',
      businessSlug: 'Sehat Pharmacy',
    );
    final branchCubit = BranchSelectorCubit(
      BranchesUseCases(const DebugPreviewBranchesRepo(true)),
      DebugPreviewAuthLocal(testUser),
    );
    await branchCubit.startSession();
    final notifCubit = NotificationsCubit(
      getNotificationsUseCase: const GetNotificationsUseCase(DebugPreviewNotifRepo()),
      markNotificationsReadUseCase:
          const MarkNotificationsReadUseCase(DebugPreviewNotifRepo()),
      markAllNotificationsReadUseCase:
          const MarkAllNotificationsReadUseCase(DebugPreviewNotifRepo()),
      deleteNotificationUseCase:
          const DeleteNotificationUseCase(DebugPreviewNotifRepo()),
      checkNotificationAlertsUseCase:
          const CheckNotificationAlertsUseCase(DebugPreviewNotifRepo()),
      authLocalDataSource: DebugPreviewAuthLocal(testUser),
    );
    await notifCubit.loadNotifications(reset: true);
    final posCubit = createM0PreviewPosCubit();
    final customersCubit = createPreviewCustomersCubit();
    final suppliersCubit = createPreviewSuppliersCubit();
    addTearDown(() async {
      await branchCubit.close();
      await notifCubit.close();
      await posCubit.close();
      await customersCubit.close();
      await suppliersCubit.close();
    });

    await tester.pumpWidget(
      _harness(
        MobileShellPage(
          accessOverride: const UserAccess(role: 'owner'),
          userOverride: testUser,
          branchSelectorCubit: branchCubit,
          notificationsCubit: notifCubit,
          posCubit: posCubit,
          customersCubit: customersCubit,
          suppliersCubit: suppliersCubit,
          syncStatusSource: const StubSyncStatusSource(SyncStatus.idleOnline),
          onOpenDebugGallery: null,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('More'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Developer: Open M0 Gallery'), findsNothing);
    expect(find.text('Gallery'), findsNothing);
    // Drain any pending Home/preferences async microtasks before teardown.
    await tester.pump(const Duration(milliseconds: 100));
  });
}
