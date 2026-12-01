import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/design/design.dart';

void main() {
  test('All typography sizes are >= 12 sp and use Inter with max 2 weights', () {
    final styles = [
      AppDesignTypography.currencyDisplay,
      AppDesignTypography.currencyHero,
      AppDesignTypography.currencyRow,
      AppDesignTypography.headlineLg,
      AppDesignTypography.headlineMd,
      AppDesignTypography.headlineSm,
      AppDesignTypography.titleMd,
      AppDesignTypography.bodyLg,
      AppDesignTypography.bodyMd,
      AppDesignTypography.bodySm,
      AppDesignTypography.labelLg,
      AppDesignTypography.labelMd,
      AppDesignTypography.labelSm,
    ];
    for (final style in styles) {
      expect(style.fontFamily, 'Inter');
      expect(style.fontSize, greaterThanOrEqualTo(12));
      expect(
        style.fontWeight == FontWeight.w400 ||
            style.fontWeight == FontWeight.w700,
        isTrue,
      );
    }
    expect(
      AppDesignTypography.currencyDisplay.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
  });

  test('Spacing adheres to 4-pt grid and >= 48 touch target', () {
    expect(AppDesignSpacing.xs, 4);
    expect(AppDesignSpacing.sm, 8);
    expect(AppDesignSpacing.md12, 12);
    expect(AppDesignSpacing.md, 16);
    expect(AppDesignSpacing.lg, 24);
    expect(AppDesignSpacing.xl, 32);
    expect(AppDesignSpacing.minTouchTarget, greaterThanOrEqualTo(48));
  });

  test('Colors match warm neutral canvas and semantic aging roles', () {
    expect(AppDesignColors.canvas, const Color(0xFFF6F7F5));
    expect(AppDesignColors.surfaceCard, const Color(0xFFFFFFFF));
    expect(AppDesignColors.primary, const Color(0xFF0F6B3A));
    expect(AppDesignColors.jama, const Color(0xFF178A4C));
    expect(AppDesignColors.warning, const Color(0xFFD98A00));
    expect(AppDesignColors.aging61to90, const Color(0xFFE67E22));
    expect(AppDesignColors.udhaar, const Color(0xFFC0392B));
    expect(AppDesignColors.info, const Color(0xFF2F5D8C));
  });

  testWidgets('AppDesignMotion respects disableAnimations', (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Builder(
          builder: (context) {
            expect(AppDesignMotion.reduceMotionOf(context), isTrue);
            expect(AppDesignMotion.durationOf(context), Duration.zero);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
  });
}
