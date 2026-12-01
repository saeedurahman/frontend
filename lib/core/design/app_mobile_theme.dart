import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:frantend/core/design/app_design_colors.dart';
import 'package:frantend/core/design/app_design_spacing.dart';
import 'package:frantend/core/design/app_design_typography.dart';

/// Mobile MaterialApp theme stripped of default Material look (no default blue/purple,
/// no card drop shadows, no noisy ripples, custom borders & typography tokens).
abstract final class AppMobileTheme {
  static const SystemUiOverlayStyle lightSystemUi = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarColor: AppDesignColors.canvas,
    systemNavigationBarDividerColor: AppDesignColors.borderSubtle,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarContrastEnforced: false,
  );

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        fontFamily: AppDesignTypography.fontFamily,
        scaffoldBackgroundColor: AppDesignColors.canvas,
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        colorScheme: const ColorScheme.light(
          primary: AppDesignColors.primary,
          onPrimary: AppDesignColors.onPrimary,
          secondary: AppDesignColors.jama,
          onSecondary: AppDesignColors.onPrimary,
          surface: AppDesignColors.surfaceCard,
          onSurface: AppDesignColors.textPrimary,
          error: AppDesignColors.udhaar,
          onError: AppDesignColors.onPrimary,
          outline: AppDesignColors.borderSubtle,
        ),
        textTheme: AppDesignTypography.textTheme,
        appBarTheme: AppBarTheme(
          backgroundColor: AppDesignColors.canvas,
          foregroundColor: AppDesignColors.textPrimary,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          systemOverlayStyle: lightSystemUi,
          titleTextStyle: AppDesignTypography.headlineSm,
        ),
        cardTheme: CardThemeData(
          color: AppDesignColors.surfaceCard,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: AppDesignRadii.cardRadius,
            side: const BorderSide(color: AppDesignColors.borderSubtle),
          ),
        ),
        dividerTheme: const DividerThemeData(
          color: AppDesignColors.borderSubtle,
          thickness: 1,
          space: 1,
        ),
        bottomSheetTheme: BottomSheetThemeData(
          backgroundColor: AppDesignColors.surfaceCard,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: AppDesignRadii.sheetTopRadius,
          ),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: AppDesignColors.surfaceCard,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: AppDesignRadii.cardRadius,
            side: const BorderSide(color: AppDesignColors.borderSubtle),
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: AppDesignColors.inverseSurface,
          contentTextStyle: AppDesignTypography.bodyMd.copyWith(
            color: AppDesignColors.inverseOnSurface,
          ),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: AppDesignRadii.inputRadius,
          ),
        ),
      );

  static ThemeData get dark => light.copyWith(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppDesignColors.darkCanvas,
        colorScheme: const ColorScheme.dark(
          primary: AppDesignColors.darkPrimary,
          onPrimary: AppDesignColors.onPrimary,
          secondary: AppDesignColors.jama,
          onSecondary: AppDesignColors.onPrimary,
          surface: AppDesignColors.darkSurfaceCard,
          onSurface: AppDesignColors.darkTextPrimary,
          error: AppDesignColors.udhaar,
          onError: AppDesignColors.onPrimary,
          outline: AppDesignColors.darkBorderSubtle,
        ),
        textTheme: AppDesignTypography.textTheme.apply(
          bodyColor: AppDesignColors.darkTextPrimary,
          displayColor: AppDesignColors.darkTextPrimary,
        ),
        cardTheme: CardThemeData(
          color: AppDesignColors.darkSurfaceCard,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: AppDesignRadii.cardRadius,
            side: const BorderSide(color: AppDesignColors.darkBorderSubtle),
          ),
        ),
      );
}
