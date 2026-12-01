import 'package:flutter/material.dart';
import 'package:frantend/core/design/app_design_colors.dart';

/// Typography scale for Pak Khata mobile UI.
///
/// Uses a single bundled family (`Inter`) and strictly two weights (`w400` and `w700`)
/// with a minimum size of `12 sp` everywhere and OpenType `tnum` on all numbers.
abstract final class AppDesignTypography {
  static const String fontFamily = 'Inter';
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  static TextStyle _base({
    required double size,
    required double height,
    FontWeight weight = FontWeight.w400,
    Color color = AppDesignColors.textPrimary,
    bool isTabular = false,
    double letterSpacing = 0,
  }) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: size,
      height: height / size,
      fontWeight: weight,
      color: color,
      letterSpacing: letterSpacing,
      fontFeatures: isTabular ? tabular : null,
    );
  }

  static TextStyle get currencyDisplay => _base(
        size: 32,
        height: 40,
        weight: FontWeight.w700,
        isTabular: true,
        letterSpacing: -0.4,
      );

  static TextStyle get currencyHero => _base(
        size: 28,
        height: 34,
        weight: FontWeight.w700,
        isTabular: true,
        letterSpacing: -0.3,
      );

  static TextStyle get currencyRow => _base(
        size: 16,
        height: 22,
        weight: FontWeight.w700,
        isTabular: true,
      );

  static TextStyle get headlineLg => _base(
        size: 24,
        height: 32,
        weight: FontWeight.w700,
        letterSpacing: -0.2,
      );

  static TextStyle get headlineMd => _base(
        size: 20,
        height: 28,
        weight: FontWeight.w700,
        letterSpacing: -0.1,
      );

  static TextStyle get headlineSm => _base(
        size: 18,
        height: 24,
        weight: FontWeight.w700,
      );

  static TextStyle get titleMd => _base(
        size: 16,
        height: 22,
        weight: FontWeight.w700,
      );

  static TextStyle get bodyLg => _base(
        size: 16,
        height: 24,
        weight: FontWeight.w400,
      );

  static TextStyle get bodyMd => _base(
        size: 14,
        height: 20,
        weight: FontWeight.w400,
      );

  /// Minimum permitted text size (`12 sp`).
  static TextStyle get bodySm => _base(
        size: 12,
        height: 16,
        weight: FontWeight.w400,
        color: AppDesignColors.textSecondary,
      );

  static TextStyle get labelLg => _base(
        size: 15,
        height: 20,
        weight: FontWeight.w700,
      );

  static TextStyle get labelMd => _base(
        size: 13,
        height: 18,
        weight: FontWeight.w700,
      );

  /// Minimum permitted label size (`12 sp`).
  static TextStyle get labelSm => _base(
        size: 12,
        height: 16,
        weight: FontWeight.w700,
        color: AppDesignColors.textSecondary,
      );

  static TextTheme get textTheme => TextTheme(
        headlineLarge: headlineLg,
        headlineMedium: headlineMd,
        headlineSmall: headlineSm,
        titleMedium: titleMd,
        bodyLarge: bodyLg,
        bodyMedium: bodyMd,
        bodySmall: bodySm,
        labelLarge: labelLg,
        labelMedium: labelMd,
        labelSmall: labelSm,
      );
}

extension AppTextStyleTabular on TextStyle {
  TextStyle get tnum => copyWith(fontFeatures: AppDesignTypography.tabular);
}
