import 'package:flutter/material.dart';
import 'package:frantend/core/design/app_design_colors.dart';

/// 4-pt grid spacing tokens for Pak Khata mobile UI.
abstract final class AppDesignSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md12 = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;

  static const double screenHorizontal = md;
  static const double cardGap = md12;
  static const double sectionGap = lg;

  static const double minTouchTarget = 48;
  static const double primaryButtonHeight = 52;
  static const double standardInputHeight = 52;
}

/// Calibrated corner radii per DESIGN.md.
abstract final class AppDesignRadii {
  static const double sm = 8;
  static const double input = 12;
  static const double button = 14;
  static const double card = 16;
  static const double sheet = 24;
  static const double pill = 9999;

  static BorderRadius get cardRadius => BorderRadius.circular(card);
  static BorderRadius get buttonRadius => BorderRadius.circular(button);
  static BorderRadius get inputRadius => BorderRadius.circular(input);
  static BorderRadius get pillRadius => BorderRadius.circular(pill);
  static BorderRadius get sheetTopRadius =>
      const BorderRadius.vertical(top: Radius.circular(sheet));
}

/// Tactile, calm elevation shadows (no heavy Material drop shadows).
abstract final class AppDesignElevation {
  static const List<BoxShadow> level1 = [
    BoxShadow(
      color: Color(0x0A14201A),
      blurRadius: 6,
      offset: Offset(0, 1),
    ),
  ];

  static const List<BoxShadow> level2Floating = [
    BoxShadow(
      color: Color(0x2414201A),
      blurRadius: 18,
      offset: Offset(0, 6),
    ),
  ];

  static const List<BoxShadow> level3Modal = [
    BoxShadow(
      color: Color(0x1F0A4A2A),
      blurRadius: 32,
      offset: Offset(0, 12),
    ),
  ];

  static Border get cardBorder =>
      Border.all(color: AppDesignColors.borderSubtle, width: 1);
}
