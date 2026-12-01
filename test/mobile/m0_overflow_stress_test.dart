import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/mobile/gallery/m0_gallery_screen.dart';
import 'package:frantend/mobile/gallery/m0_home_preview_screen.dart';
import 'package:frantend/mobile/gallery/m0_icon_sheet_screen.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

void main() {
  const widths = <double>[355.0, 355.4, 360.0, 360.7, 390.0, 392.7, 412.0, 412.5];
  const scales = <double>[1.0, 1.3];

  Future<void> checkZeroOverflow(
    WidgetTester tester, {
    required String label,
    required Widget child,
    required double width,
    required double height,
    required double textScale,
    bool scrollDown = true,
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final errors = <FlutterErrorDetails>[];
    final previousOnError = FlutterError.onError;
    FlutterError.onError = errors.add;
    try {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: Size(width, height),
            textScaler: TextScaler.linear(textScale),
            disableAnimations: true,
          ),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppMobileTheme.light,
            home: child,
          ),
        ),
      );
      await tester.pump();

      if (scrollDown) {
        final scrollable = find.byType(Scrollable);
        if (scrollable.evaluate().isNotEmpty) {
          await tester.drag(scrollable.first, const Offset(0, -450));
          await tester.pump();
          await tester.drag(scrollable.first, const Offset(0, -450));
          await tester.pump();
          await tester.drag(scrollable.first, const Offset(0, -450));
          await tester.pump();
        }
      }
    } finally {
      FlutterError.onError = previousOnError;
    }

    expect(
      errors,
      isEmpty,
      reason:
          'Overflow/layout error on $label at width=$width, textScale=$textScale:\n'
          '${errors.map((e) => e.exceptionAsString()).join('\n')}',
    );
  }

  testWidgets('Zero RenderFlex overflow across all M0 screens at 355..412dp (incl. fractional) and 1.0/1.3x', (
    tester,
  ) async {
    for (final w in widths) {
      for (final scale in scales) {
        final h = w < 380 ? 640.0 : 844.0;

        await checkZeroOverflow(
          tester,
          label: 'M0GalleryScreen',
          child: const M0GalleryScreen(),
          width: w,
          height: h,
          textScale: scale,
        );

        await checkZeroOverflow(
          tester,
          label: 'M0HomePreviewScreen(2-col grid)',
          child: const M0HomePreviewScreen(initialGrid: true, initialColumns: 2),
          width: w,
          height: h,
          textScale: scale,
        );

        await checkZeroOverflow(
          tester,
          label: 'M0HomePreviewScreen(3-col grid)',
          child: const M0HomePreviewScreen(initialGrid: true, initialColumns: 3),
          width: w,
          height: h,
          textScale: scale,
        );

        await checkZeroOverflow(
          tester,
          label: 'M0HomePreviewScreen(list)',
          child: const M0HomePreviewScreen(initialGrid: false),
          width: w,
          height: h,
          textScale: scale,
        );

        await checkZeroOverflow(
          tester,
          label: 'M0IconSheetScreen',
          child: const M0IconSheetScreen(),
          width: w,
          height: h,
          textScale: scale,
        );

        await checkZeroOverflow(
          tester,
          label: 'AppQuantityCalculatorSheet',
          child: Scaffold(
            body: SingleChildScrollView(
              child: AppQuantityCalculatorSheet(
                productId: 'prod-panadol',
                glyph: AppProductGlyph.strip,
                productName: 'Panadol Extra 500mg Strip of 10',
                unitPrice: Decimal.fromInt(45),
                unitLabel: 'strip',
                stockText: '120 in stock',
                initialExpression: '2×3',
                onConfirm: (_) {},
              ),
            ),
          ),
          width: w,
          height: h,
          textScale: scale,
          scrollDown: false,
        );

        await checkZeroOverflow(
          tester,
          label: 'AppProductGridSkeleton',
          child: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: AppProductGridSkeleton(itemCount: 4),
            ),
          ),
          width: w,
          height: h,
          textScale: scale,
          scrollDown: false,
        );
      }
    }
  });
}
