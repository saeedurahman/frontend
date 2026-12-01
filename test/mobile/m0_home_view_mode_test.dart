import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/storage/preferences_storage.dart';
import 'package:frantend/mobile/gallery/home_view_mode.dart';
import 'package:frantend/mobile/gallery/m0_home_preview_screen.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('resolveDefaultHomeViewMode chooses list when < 40% have images, grid otherwise', () {
    expect(
      resolveDefaultHomeViewMode(totalProducts: 10, productsWithImages: 0),
      HomeProductViewMode.list,
    );
    expect(
      resolveDefaultHomeViewMode(totalProducts: 10, productsWithImages: 3),
      HomeProductViewMode.list,
    );
    expect(
      resolveDefaultHomeViewMode(totalProducts: 10, productsWithImages: 4),
      HomeProductViewMode.grid,
    );
    expect(
      resolveDefaultHomeViewMode(totalProducts: 10, productsWithImages: 10),
      HomeProductViewMode.grid,
    );
  });

  test('resolveDefaultHomeViewMode respects saved manual user preference', () {
    expect(
      resolveDefaultHomeViewMode(
        totalProducts: 10,
        productsWithImages: 0,
        savedMode: 'grid',
      ),
      HomeProductViewMode.grid,
    );
    expect(
      resolveDefaultHomeViewMode(
        totalProducts: 10,
        productsWithImages: 10,
        savedMode: 'list',
      ),
      HomeProductViewMode.list,
    );
  });

  testWidgets('M0HomePreviewScreen defaults to list when <40% have images and remembers manual toggle', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = PreferencesStorage(await SharedPreferences.getInstance());

    await tester.pumpWidget(
      MaterialApp(
        theme: AppMobileTheme.light,
        home: M0HomePreviewScreen(preferences: prefs),
      ),
    );
    await tester.pumpAndSettle();

    // Sample catalog has 0 photos (<40%) -> starts in List mode.
    expect(find.byType(AppProductListTile), findsWidgets);
    expect(find.byType(AppProductGridCard), findsNothing);

    // Tap view mode toggle (tooltip "Switch to grid") -> switches to Grid & saves.
    await tester.tap(find.byTooltip('Switch to grid'));
    await tester.pumpAndSettle();

    expect(find.byType(AppProductGridCard), findsWidgets);
    expect(prefs.getMobileHomeViewMode(), 'grid');

    // Rebuilding picks up saved 'grid' choice.
    await tester.pumpWidget(
      MaterialApp(
        theme: AppMobileTheme.light,
        home: M0HomePreviewScreen(preferences: prefs),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AppProductGridCard), findsWidgets);
  });
}
