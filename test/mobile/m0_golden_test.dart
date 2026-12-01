import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/mobile/gallery/m0_gallery_screen.dart';
import 'package:frantend/mobile/gallery/m0_home_preview_screen.dart';
import 'package:frantend/mobile/gallery/m0_icon_sheet_screen.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final loader = FontLoader('Inter')
      ..addFont(
        Future.value(
          ByteData.sublistView(File('assets/fonts/Inter-400.ttf').readAsBytesSync()),
        ),
      )
      ..addFont(
        Future.value(
          ByteData.sublistView(File('assets/fonts/Inter-700.ttf').readAsBytesSync()),
        ),
      );
    await loader.load();
  });
  Future<void> pumpViewport(
    WidgetTester tester,
    Widget child, {
    required Size size,
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
          size: size,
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
    await tester.pumpAndSettle();
  }

  testWidgets('Golden: Icon Sheet from assets/icons/*.svg (390x844)', (tester) async {
    await pumpViewport(
      tester,
      const M0IconSheetScreen(),
      size: const Size(390, 844),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../docs/mobile/screenshots/M0/icon_sheet.png'),
    );
  });

  for (final entry in <String, Size>{
    '360x640': const Size(360, 640),
    '390x844': const Size(390, 844),
    '412x915': const Size(412, 915),
  }.entries) {
    testWidgets('Golden: Component Gallery (${entry.key})', (tester) async {
      await pumpViewport(tester, const M0GalleryScreen(), size: entry.value);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('../../docs/mobile/screenshots/M0/component_gallery_${entry.key}.png'),
      );
    });

    testWidgets('Golden: Home 2-Col Grid (${entry.key})', (tester) async {
      await pumpViewport(
        tester,
        const M0HomePreviewScreen(initialGrid: true, initialColumns: 2),
        size: entry.value,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('../../docs/mobile/screenshots/M0/home_grid_2col_${entry.key}.png'),
      );
    });

    testWidgets('Golden: Quantity Calculator Sheet (${entry.key})', (tester) async {
      await pumpViewport(
        tester,
        Scaffold(
          backgroundColor: AppDesignColors.scrim,
          body: Align(
            alignment: Alignment.bottomCenter,
            child: SingleChildScrollView(
              child: AppQuantityCalculatorSheet(
                productId: 'prod-panadol',
                glyph: AppProductGlyph.strip,
                productName: 'Panadol Extra 500mg',
                unitPrice: Decimal.fromInt(45),
                unitLabel: 'strip',
                stockText: '120 in stock',
                initialExpression: '2×3',
                onConfirm: (_) {},
              ),
            ),
          ),
        ),
        size: entry.value,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('../../docs/mobile/screenshots/M0/qty_calc_sheet_${entry.key}.png'),
      );
    });
  }

  testWidgets('Golden: Home 3-Col Grid (390x844)', (tester) async {
    await pumpViewport(
      tester,
      const M0HomePreviewScreen(initialGrid: true, initialColumns: 3),
      size: const Size(390, 844),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../docs/mobile/screenshots/M0/home_grid_3col_390x844.png'),
    );
  });

  testWidgets('Golden: Home List Mode (360x640, 390x844, 1.3x)', (tester) async {
    await pumpViewport(
      tester,
      const M0HomePreviewScreen(initialGrid: false),
      size: const Size(360, 640),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../docs/mobile/screenshots/M0/home_list_360x640.png'),
    );

    await pumpViewport(
      tester,
      const M0HomePreviewScreen(initialGrid: false),
      size: const Size(390, 844),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../docs/mobile/screenshots/M0/home_list_390x844.png'),
    );

    await pumpViewport(
      tester,
      const M0HomePreviewScreen(initialGrid: false),
      size: const Size(390, 844),
      textScale: 1.3,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../docs/mobile/screenshots/M0/home_list_390x844_1_3x.png'),
    );
  });

  testWidgets('Golden: Text scale 1.3 on 360x640 Home & Gallery', (tester) async {
    await pumpViewport(
      tester,
      const M0HomePreviewScreen(initialGrid: true, initialColumns: 2),
      size: const Size(360, 640),
      textScale: 1.3,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../docs/mobile/screenshots/M0/home_grid_2col_360x640_1_3x.png'),
    );

    await pumpViewport(
      tester,
      const M0GalleryScreen(),
      size: const Size(360, 640),
      textScale: 1.3,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../docs/mobile/screenshots/M0/component_gallery_360x640_1_3x.png'),
    );
  });
}
