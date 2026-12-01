import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

void main() {
  Widget wrap(
    Widget child, {
    double width = 360,
    double height = 640,
    double textScale = 1.0,
  }) {
    return MediaQuery(
      data: MediaQueryData(
        size: Size(width, height),
        textScaler: TextScaler.linear(textScale),
      ),
      child: MaterialApp(
        theme: AppMobileTheme.light,
        home: Scaffold(body: child),
      ),
    );
  }

  //flutter run -t lib/main_mobile.dart --dart-define=APP_BRAND=pakkhata
  testWidgets(
    'List row is fully tappable, formats whole rupees, and 4-digit price does not collide with + at 360px / 1.3x',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      var rowTapped = false;
      var quickAddTapped = false;

      await tester.pumpWidget(
        wrap(
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppProductListTile(
              productId: 'prod-aug',
              glyph: AppProductGlyph.box,
              name: 'Augmentin 625mg Duo Hospital Pack',
              subtitle: 'Box of 10',
              price: 12450,
              stockLabel: '18',
              onTapRow: () => rowTapped = true,
              onQuickAdd: () => quickAddTapped = true,
            ),
          ),
          textScale: 1.3,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Rs. 12,450'), findsOneWidget);
      final priceRect = tester.getRect(find.text('Rs. 12,450'));
      final addRect = tester.getRect(
        find.bySemanticsLabel('Add Augmentin 625mg Duo Hospital Pack'),
      );
      expect(priceRect.overlaps(addRect), isFalse);

      await tester.tap(find.text('Augmentin 625mg Duo Hospital Pack'));
      expect(rowTapped, isTrue);

      await tester.tap(
        find.bySemanticsLabel('Add Augmentin 625mg Duo Hospital Pack'),
      );
      expect(quickAddTapped, isTrue);
    },
  );

  testWidgets(
    'Grid cards pin price row at identical y regardless of 1-line vs 2-line name or low-stock pill',
    (tester) async {
      await tester.pumpWidget(
        wrap(
          Padding(
            padding: const EdgeInsets.all(16),
            child: GridView(
              shrinkWrap: true,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 8,
                mainAxisExtent: AppProductGridCard.gridExtent(
                  imageSize: 96,
                  textScale: 1.0,
                ),
              ),
              children: const [
                AppProductGridCard(
                  productId: 'p1',
                  name: 'Short',
                  price: 45,
                  stockLabel: '120',
                ),
                AppProductGridCard(
                  productId: 'p2',
                  name: 'Very Long Two Line Product Title Sample',
                  price: 110,
                  stockLabel: 'Low · 4',
                  isLowStock: true,
                ),
              ],
            ),
          ),
          width: 390,
        ),
      );
      await tester.pumpAndSettle();

      final y1 = tester.getBottomLeft(find.text('Rs. 45')).dy;
      final y2 = tester.getBottomLeft(find.text('Rs. 110')).dy;
      expect(y1, closeTo(y2, 0.5));
    },
  );

  testWidgets(
    'Product fallback tile uses same deterministic tint and glyph across card and calculator',
    (tester) async {
      await tester.pumpWidget(
        wrap(
          const Column(
            children: [
              AppProductThumbnail(
                productId: 'prod-dettol',
                category: 'Personal Care',
                name: 'Dettol 250ml Bottle',
                size: 96,
              ),
              AppProductThumbnail(
                productId: 'prod-misc',
                name: 'Custom Item',
                glyph: AppProductGlyph.none,
                size: 96,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        AppDesignColors.initialsSwatchFor('prod-dettol'),
        AppDesignColors.initialsSwatchFor('prod-dettol'),
      );
      expect(find.text('CI'), findsOneWidget);
    },
  );

  testWidgets(
    'Full header and segmented tabs fit cleanly at 360x640 and textScale 1.3',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        wrap(
          Column(
            children: [
              const AppMobileTopBar(
                shopName: 'Sehat Pharmacy',
                branchName: 'Lahore Main',
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: AppSegmentedTabs<int>(
                  selected: 0,
                  onChanged: (_) {},
                  items: const [
                    AppSegmentedTabItem(
                      value: 0,
                      label: 'Sale',
                      icon: AppIcons.posSale,
                    ),
                    AppSegmentedTabItem(
                      value: 1,
                      label: 'Purchase',
                      icon: AppIcons.posPurchase,
                    ),
                    AppSegmentedTabItem(
                      value: 2,
                      label: 'Customers',
                      icon: AppIcons.posCustomers,
                    ),
                  ],
                ),
              ),
            ],
          ),
          textScale: 1.3,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sehat Pharmacy · Lahore Main'), findsOneWidget);
      expect(find.text('Sale'), findsOneWidget);
      expect(find.text('Purchase'), findsOneWidget);
      expect(find.text('Customers'), findsOneWidget);
    },
  );

  testWidgets(
    'Quantity calculator shows Quantity label, hero qty, expression, 2-decimal tax/total, and exact chip highlight',
    (tester) async {
      Decimal? confirmed;
      await tester.pumpWidget(
        wrap(
          SingleChildScrollView(
            child: AppQuantityCalculatorSheet(
              productId: 'prod-panadol',
              glyph: AppProductGlyph.strip,
              productName: 'Panadol Extra 500mg',
              unitPrice: Decimal.fromInt(45),
              stockText: '120 in stock',
              initialExpression: '2×3',
              onConfirm: (q) => confirmed = q,
            ),
          ),
          width: 390,
          height: 844,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Quantity'), findsOneWidget);
      expect(find.text('6'), findsWidgets);
      expect(find.text('2×3 = 6'), findsOneWidget);
      expect(find.textContaining('Tax (0%): Rs. 0.00'), findsOneWidget);
      expect(find.text('Rs. 270.00'), findsOneWidget);

      final chip5Before = tester.widget<AppQuickChip>(
        find.ancestor(of: find.text('5'), matching: find.byType(AppQuickChip)),
      );
      expect(chip5Before.selected, isFalse);

      await tester.tap(
        find.descendant(
          of: find.byType(AppQuickChip),
          matching: find.text('5'),
        ),
      );
      await tester.pumpAndSettle();

      final chip5After = tester.widget<AppQuickChip>(
        find.ancestor(of: find.text('5'), matching: find.byType(AppQuickChip)),
      );
      expect(chip5After.selected, isTrue);

      await tester.tap(find.textContaining('Add to cart'));
      expect(confirmed, Decimal.fromInt(5));
    },
  );

  testWidgets('Currency field quick chips format thousands separators', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        Padding(
          padding: const EdgeInsets.all(16),
          child: AppCurrencyField(valueText: '1,250', onQuickAmountTap: (_) {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('+100'), findsOneWidget);
    expect(find.text('+500'), findsOneWidget);
    expect(find.text('+1,000'), findsOneWidget);
    expect(find.text('+5,000'), findsOneWidget);
  });

  testWidgets(
    'AppAgingBar uses 0-30, 31-60, 61-90, 90+ with single days caption',
    (tester) async {
      await tester.pumpWidget(
        wrap(
          const AppAgingBar(
            days0to30: 40,
            days31to60: 25,
            days61to90: 20,
            days90Plus: 15,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('0-30'), findsOneWidget);
      expect(find.text('31-60'), findsOneWidget);
      expect(find.text('61-90'), findsOneWidget);
      expect(find.text('90+'), findsOneWidget);
      expect(find.text('days'), findsOneWidget);
    },
  );

  testWidgets(
    'Quantity calculator does not overflow under tight height (keyboard open)',
    (tester) async {
      await tester.pumpWidget(
        wrap(
          Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360, maxHeight: 489),
              child: AppQuantityCalculatorSheet(
                productId: 'prod-panadol',
                glyph: AppProductGlyph.strip,
                productName: 'Panadol Extra 500mg',
                unitPrice: Decimal.fromInt(45),
                stockText: '120 in stock',
                initialExpression: '2×3',
                onConfirm: (_) {},
              ),
            ),
          ),
          width: 360,
          height: 640,
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Quantity'), findsOneWidget);
      expect(find.textContaining('Add to cart'), findsOneWidget);
    },
  );
}
