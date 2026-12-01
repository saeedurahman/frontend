import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/mobile/widgets/app_icon.dart';

void main() {
  test('Every AppIcons and AppIllustrations entry has an SVG asset on disk', () {
    for (final icon in AppIcons.values) {
      expect(
        File(icon.assetPath).existsSync(),
        isTrue,
        reason: 'Missing ${icon.assetPath}',
      );
    }
    for (final ill in AppIllustrations.values) {
      expect(
        File(ill.assetPath).existsSync(),
        isTrue,
        reason: 'Missing ${ill.assetPath}',
      );
    }
  });

  testWidgets('AppIcon renders outline and duotone variants without errors', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              AppIcon(AppIcons.navHome, size: 22),
              AppIcon(
                AppIcons.navHome,
                size: 22,
                color: AppDesignColors.primary,
                duotoneColor: AppDesignColors.surfaceCard,
              ),
              AppIcon(AppIcons.navMore, size: 22),
              AppEmptyIllustration(AppIllustrations.emptyCatalog),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AppIcon), findsNWidgets(3));
    expect(find.byType(AppEmptyIllustration), findsOneWidget);
  });
}
