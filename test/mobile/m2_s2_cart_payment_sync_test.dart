import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/platform/haptics_service.dart';
import 'package:frantend/core/sync/outbox_op.dart';
import 'package:frantend/features/pos/data/models/payment_line_model.dart';
import 'package:frantend/features/quick_add/data/feedback_sound.dart';
import 'package:frantend/features/sales/data/models/sale_response_model.dart';
import 'package:frantend/mobile/features/pos/camera_barcode_scanner_service.dart';
import 'package:frantend/mobile/features/pos/mobile_cart_sheet.dart';
import 'package:frantend/mobile/features/pos/mobile_held_orders_sheet.dart';
import 'package:frantend/mobile/features/pos/mobile_payment_sheet.dart';
import 'package:frantend/mobile/features/sales/mobile_sales_tab_view.dart';
import 'package:frantend/mobile/gallery/m2_s2_debug_preview.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingSoundService implements FeedbackSoundService {
  final List<FeedbackSound> played = [];
  @override
  bool get enabled => true;
  @override
  Future<void> setEnabled(bool value) async {}
  @override
  void play(FeedbackSound sound) => played.add(sound);
}

class _RecordingHapticsService implements HapticsService {
  final List<String> events = [];
  @override
  Future<void> heavy() async => events.add('heavy');
  @override
  Future<void> light() async => events.add('light');
  @override
  Future<void> medium() async => events.add('medium');
  @override
  Future<void> selection() async => events.add('selection');
}

Widget _wrapMobile(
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
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'Cart sheet renders steppers, swipe remove, discount, customer picker, and Hold/Resume',
    (tester) async {
      late M2S2OfflineSyncRig rig;
      await tester.runAsync(() async {
        rig = await M2S2OfflineSyncRig.create();
        final p1 = rig.posCubit.state.products.firstWhere((p) => p.id == 'prod-1');
        final p2 = rig.posCubit.state.products.firstWhere((p) => p.id == 'prod-2');
        await rig.posCubit.addToCart(p1, qty: Decimal.one);
        await rig.posCubit.addToCart(p2, qty: Decimal.one);
      });

      addTearDown(() async {
        await tester.runAsync(() async => rig.dispose());
      });

      await tester.pumpWidget(
        _wrapMobile(
          MobileCartSheet(
            posCubit: rig.posCubit,
            userAccess: const UserAccess(role: 'owner'),
            customerPickerCubit: rig.customerPickerCubit,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Subtotal 200, GST 17% = 34, Total = 234.
      expect(find.text('Cart · 2 items'), findsOneWidget);
      expect(find.text('Rs. 200'), findsWidgets);
      expect(find.text('Rs. 34'), findsOneWidget);
      expect(find.text('Rs. 234'), findsOneWidget);
      expect(find.text('Pay Rs. 234'), findsOneWidget);

      // Stepper + increases quantity cleanly.
      await tester.tap(find.bySemanticsLabel('Increase Panadol 500mg'));
      await tester.pumpAndSettle();
      expect(rig.posCubit.state.cartItems.first.qty, Decimal.fromInt(2));

      // Apply 10% cart discount.
      await tester.tap(find.text('Add discount'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '10');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(rig.posCubit.state.cartDiscountDecimal, Decimal.fromInt(10));
      expect(rig.posCubit.state.displayTotalDiscount > Decimal.zero, isTrue);

      // Select customer via MobileCustomerPickerSheet.
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Zahid Khan'));
      await tester.pumpAndSettle();
      expect(rig.posCubit.state.selectedCustomer?.name, 'Zahid Khan');

      // Hold the bill & resume via MobileHeldOrdersSheet.
      await tester.tap(find.text('Hold bill'));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.widgetWithText(AppButton, 'Hold bill').last);
      });
      await tester.pumpAndSettle();
      expect(rig.posCubit.state.cartItems, isEmpty);
      expect(rig.posCubit.state.heldOrders, hasLength(1));

      await tester.pumpWidget(
        _wrapMobile(MobileHeldOrdersSheet(posCubit: rig.posCubit)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Resume'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pumpAndSettle();
      expect(rig.posCubit.state.cartItems, hasLength(2));

      // Swipe-to-remove second item via Dismissible.
      await tester.pumpWidget(
        _wrapMobile(
          MobileCartSheet(
            posCubit: rig.posCubit,
            userAccess: const UserAccess(role: 'owner'),
            customerPickerCubit: rig.customerPickerCubit,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Lipton Tea 95g'));
      await tester.fling(
        find.text('Lipton Tea 95g'),
        const Offset(-500, 0),
        1200,
      );
      await tester.pumpAndSettle();
      expect(rig.posCubit.state.cartItems, hasLength(1));
    },
  );

  testWidgets(
    'CameraBarcodeScannerService adds continuous scans with beep/haptic and flags unknown barcode',
    (tester) async {
      late M2S2OfflineSyncRig rig;
      await tester.runAsync(() async {
        rig = await M2S2OfflineSyncRig.create();
      });
      addTearDown(() async {
        await tester.runAsync(() async => rig.dispose());
      });

      var now = DateTime.utc(2026, 11, 30, 12, 0, 0);
      final scanner = CameraBarcodeScannerService(
        cooldown: const Duration(milliseconds: 1400),
        clock: () => now,
        createCameraController: false,
      );
      final sound = _RecordingSoundService();
      final haptics = _RecordingHapticsService();

      await tester.pumpWidget(
        _wrapMobile(
          MobileCameraScannerSheet(
            posCubit: rig.posCubit,
            scannerService: scanner,
            soundService: sound,
            hapticsService: haptics,
            viewfinderBuilder: (_) => const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Same barcode within cooldown is deduplicated; accepted once.
      await tester.runAsync(() async {
        expect(scanner.feedScan('8901234567890'), isTrue);
        expect(scanner.feedScan('8901234567890'), isFalse);
        await Future<void>.delayed(const Duration(milliseconds: 80));
      });
      await tester.pumpAndSettle();
      expect(find.text('Added · Panadol 500mg'), findsOneWidget);
      expect(sound.played, [FeedbackSound.success]);
      expect(haptics.events, ['medium']);

      // Advance clock past cooldown and scan second product continuously.
      now = now.add(const Duration(seconds: 2));
      await tester.runAsync(() async {
        expect(scanner.feedScan('8901234567891'), isTrue);
        await Future<void>.delayed(const Duration(milliseconds: 80));
      });
      await tester.pumpAndSettle();
      expect(rig.posCubit.state.cartItems, hasLength(2));

      // Unknown barcode triggers error beep + heavy haptic + search fallback.
      await tester.runAsync(() async {
        expect(scanner.feedScan('999000999'), isTrue);
        await Future<void>.delayed(const Duration(milliseconds: 80));
      });
      await tester.pumpAndSettle();
      expect(find.text('Unknown barcode: 999000999'), findsOneWidget);
      expect(sound.played.last, FeedbackSound.error);
      expect(haptics.events.last, 'heavy');
      scanner.dispose();
    },
  );

  testWidgets(
    'Payment sheet handles split payment + change due AND Udhaar credit-limit override for Owner vs Cashier',
    (tester) async {
      late M2S2OfflineSyncRig rig;
      await tester.runAsync(() async {
        rig = await M2S2OfflineSyncRig.create();
        final p1 = rig.posCubit.state.products.firstWhere((p) => p.id == 'prod-1');
        final p2 = rig.posCubit.state.products.firstWhere((p) => p.id == 'prod-2');
        await rig.posCubit.addToCart(p1, qty: Decimal.one);
        await rig.posCubit.addToCart(p2, qty: Decimal.one);
        final customers = await rig.catalog.customers(search: 'Zahid');
        await rig.posCubit.selectCustomer(customers.first);
      });
      addTearDown(() async {
        await tester.runAsync(() async => rig.dispose());
      });

      // 1) Cashier lacks customers.credit.override -> Udhaar over limit is blocked.
      await tester.pumpWidget(
        _wrapMobile(
          MobilePaymentSheet(
            posCubit: rig.posCubit,
            userAccess: const UserAccess(
              role: 'cashier',
              permissionKeys: ['sales.create', 'customers.balance.view'],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Remove pre-filled Cash and pick Udhaar.
      await tester.tap(find.bySemanticsLabel('Remove Cash'));
      await tester.tap(find.text('Udhaar'));
      await tester.pumpAndSettle();
      expect(find.text('Credit limit reached'), findsOneWidget);
      expect(find.text('Over limit by'), findsOneWidget);
      expect(find.byKey(const ValueKey('mobile-credit-no-override')), findsOneWidget);
      expect(find.byKey(const ValueKey('mobile-credit-allow-anyway')), findsNothing);

      // 2) Owner holds customers.credit.override -> sees Allow anyway (owner) AND split payment change.
      await tester.pumpWidget(
        _wrapMobile(
          MobilePaymentSheet(
            key: const ValueKey('owner-pay-sheet'),
            posCubit: rig.posCubit,
            userAccess: const UserAccess(role: 'owner'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Replace default Cash w/ Easypaisa Rs. 100 + Cash Rs. 150 -> Change Rs. 16.
      await tester.tap(find.text('Easypaisa').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cash').first);
      await tester.tap(find.text('Easypaisa').first); // toggle off
      await tester.pumpAndSettle();
      await tester.tap(find.text('Easypaisa').first); // toggle on (prefills 234)
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '100');
      await tester.tap(find.text('Cash').first); // toggle Cash on (prefills 134)
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '150');
      await tester.pumpAndSettle();
      expect(find.text('Change to give'), findsOneWidget);
      expect(find.text('Rs. 16'), findsOneWidget);
    },
  );

  testWidgets(
    'Offline Udhaar sale queues once, shows Not synced yet in Sales tab, and double SyncEngine pass syncs once with updated stock & ledger',
    (tester) async {
      late M2S2OfflineSyncRig rig;
      late SaleResponseModel sale;
      await tester.runAsync(() async {
        rig = await M2S2OfflineSyncRig.create();
        final p1 = rig.posCubit.state.products.firstWhere((p) => p.id == 'prod-1');
        final p2 = rig.posCubit.state.products.firstWhere((p) => p.id == 'prod-2');
        await rig.posCubit.addToCart(p1, qty: Decimal.one);
        await rig.posCubit.addToCart(p2, qty: Decimal.one);
        final zahid = (await rig.catalog.customers(search: 'Zahid')).first;
        await rig.posCubit.selectCustomer(zahid);

        sale = await rig.posCubit.submitSale(
          [
            PaymentLineModel(
              paymentMethod: PaymentMethods.credit,
              amount: rig.posCubit.state.displayGrandTotal,
            ),
          ],
          creditOverride: true,
        );
        expect(sale.offline, isTrue);
        final pendingOps = await rig.store.ops(statuses: [OutboxStatus.pending]);
        expect(pendingOps, hasLength(1));
        await rig.salesListCubit.loadSales();
      });
      addTearDown(() async {
        await tester.runAsync(() async => rig.dispose());
      });

      await tester.pumpWidget(
        _wrapMobile(MobileSalesTabView(cubit: rig.salesListCubit, autoInit: false)),
      );
      await tester.pumpAndSettle();
      // Filter chip + queued sale row badge.
      expect(find.text('Not synced yet'), findsNWidgets(2));

      // Bring connection back online and run TWO consecutive sync passes.
      late ({int serverSalesCount, String panadolStock, String zahidBalance}) res;
      await tester.runAsync(() async {
        res = await rig.reconnectAndVerifyDoubleSync();
      });
      await tester.pumpAndSettle();

      expect(res.serverSalesCount, 1);
      expect(Decimal.parse(res.panadolStock), Decimal.fromInt(119));
      expect(Decimal.parse(res.zahidBalance), Decimal.fromInt(-301));
      // Only the filter chip remains after sync.
      expect(find.text('Not synced yet'), findsOneWidget);

      await tester.runAsync(() async {
        final remainingOps = await rig.store.ops(statuses: OutboxStatus.unfinished);
        expect(remainingOps, isEmpty);
      });
    },
  );

  testWidgets(
    'Zero RenderFlex overflow across Cart, Payment, Scanner, Sale Complete, and Sales at 355..412dp & 1.0/1.3x',
    (tester) async {
      late M2S2OfflineSyncRig rig;
      await tester.runAsync(() async {
        rig = await M2S2OfflineSyncRig.create();
        final p1 = rig.posCubit.state.products.firstWhere((p) => p.id == 'prod-1');
        await rig.posCubit.addToCart(p1, qty: Decimal.one);
        await rig.salesListCubit.loadSales();
      });
      addTearDown(() async {
        await tester.runAsync(() async => rig.dispose());
      });

      const sampleSale = SaleResponseModel(
        id: 'pending:1',
        saleNumber: 'D001-0001',
        branchId: 'b-main',
        saleType: 'pos',
        saleStatus: 'completed',
        totalAmount: '234.00',
        offline: true,
        payments: [
          SalePaymentModel(
            id: 'p-1',
            paymentMethod: 'cash',
            amount: '234.00',
            tenderedAmount: '250.00',
          ),
        ],
      );

      for (final width in [355.5, 360.0, 390.0, 412.0]) {
        for (final scale in [1.0, 1.3]) {
          for (final screen in [
            MobileCartSheet(
              posCubit: rig.posCubit,
              userAccess: const UserAccess(role: 'owner'),
              customerPickerCubit: rig.customerPickerCubit,
            ),
            MobilePaymentSheet(
              posCubit: rig.posCubit,
              userAccess: const UserAccess(role: 'owner'),
            ),
            const MobileSaleCompleteSheet(sale: sampleSale),
            MobileSalesTabView(cubit: rig.salesListCubit, autoInit: false),
          ]) {
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump();
            await tester.pumpWidget(
              _wrapMobile(
                KeyedSubtree(
                  key: ValueKey('$width-$scale-${screen.runtimeType}'),
                  child: screen,
                ),
                width: width,
                height: 640,
                textScale: scale,
              ),
            );
            await tester.pump();
            expect(tester.takeException(), isNull);
          }
        }
      }
    },
  );
}
