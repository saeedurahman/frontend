import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:frantend/core/design/app_design_colors.dart';

/// Every icon in the Pak Khata mobile app, backed 1:1 by `assets/icons/*.svg`.
enum AppIcons {
  // Navigation
  navHome('nav_home'),
  navKhata('nav_khata'),
  navDashboard('nav_dashboard'),
  navSales('nav_sales'),
  navMore('nav_more'),

  // POS & Catalog
  posSale('pos_sale'),
  posPurchase('pos_purchase'),
  posCustomers('pos_customers'),
  posBarcode('pos_barcode'),
  posGrid('pos_grid'),
  posList('pos_list'),
  allProducts('all_products'),
  catStrip('cat_strip'),
  catBottle('cat_bottle'),
  catTube('cat_tube'),
  catBox('cat_box'),
  catGeneric('cat_generic'),
  search('search'),
  cart('cart'),
  plus('plus'),
  minus('minus'),
  backspace('backspace'),

  // Khata & Payments
  payCash('pay_cash'),
  payCard('pay_card'),
  payBank('pay_bank'),
  payMobile('pay_mobile'),
  cashDrawer('cash_drawer'),
  cashIn('cash_in'),
  cashOut('cash_out'),
  history('history'),
  holdPause('hold_pause'),
  flashlight('flashlight'),
  khataReceive('khata_receive'),
  khataPay('khata_pay'),
  promiseClock('promise_clock'),
  reminderChat('reminder_chat'),
  share('share'),

  // Status & System
  back('back'),
  arrowRight('arrow_right'),
  close('close'),
  chevronRight('chevron_right'),
  chevronDown('chevron_down'),
  verified('verified'),
  warning('warning'),
  error('error'),
  offline('offline'),
  lock('lock'),
  bell('bell'),
  user('user'),
  branch('branch'),
  printer('printer'),
  filter('filter'),
  calendar('calendar'),
  sync('sync'),
  trash('trash'),
  edit('edit'),
  phone('phone'),
  eye('eye'),
  eyeOff('eye_off'),
  pinPad('pin_pad'),
  logout('logout'),
  check('check'),
  crown('crown'),
  settings('settings'),
  help('help'),
  whatsapp('whatsapp'),

  // Demo Business Types
  demoPharmacy('demo_pharmacy'),
  demoMart('demo_mart'),
  demoBakery('demo_bakery'),
  demoRestaurant('demo_restaurant'),
  demoRetail('demo_retail'),
  demoHardware('demo_hardware'),
  demoWholesale('demo_wholesale'),
  demoStore('demo_store');

  const AppIcons(this.fileName);

  final String fileName;

  /// Resolves a backend `icon_key` to a matching custom SVG icon.
  static AppIcons forDemoKey(String key) => switch (key.trim().toLowerCase()) {
        'pharmacy' => demoPharmacy,
        'mart' => demoMart,
        'bakery' => demoBakery,
        'restaurant' => demoRestaurant,
        'retail' => demoRetail,
        'hardware' => demoHardware,
        'wholesale' => demoWholesale,
        _ => demoStore,
      };

  String get assetPath => 'assets/icons/$fileName.svg';
}

enum AppIllustrations {
  emptyCatalog('empty_catalog'),
  emptyLedger('empty_ledger'),
  emptyNotifications('empty_notifications'),
  onboardingOffline('hero_onboarding_offline'),
  onboardingKhata('hero_onboarding_khata'),
  onboardingBranch('hero_onboarding_branch'),
  subscriptionEnded('hero_subscription_ended'),
  noAccess('hero_no_access'),
  comingSoon('hero_coming_soon');

  const AppIllustrations(this.fileName);

  final String fileName;

  String get assetPath => 'assets/icons/$fileName.svg';
}

/// The single icon widget used across all mobile screens (never raw Material Icons).
///
/// Maps `#14201A` stroke/accent-dot to [color] and `#E6F2EB` duotone layer to
/// [duotoneColor] (transparent when omitted).
class AppIcon extends StatelessWidget {
  const AppIcon(
    this.icon, {
    super.key,
    this.size = 20,
    this.color,
    this.duotoneColor,
    this.semanticLabel,
  });

  final AppIcons icon;
  final double size;
  final Color? color;
  final Color? duotoneColor;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final effectiveColor =
        color ?? IconTheme.of(context).color ?? AppDesignColors.textPrimary;
    return SvgPicture(
      SvgAssetLoader(
        icon.assetPath,
        colorMapper: _AppIconColorMapper(
          strokeColor: effectiveColor,
          duotoneColor: duotoneColor ?? Colors.transparent,
        ),
      ),
      width: size,
      height: size,
      semanticsLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
    );
  }
}

/// Duotone SVG illustration for empty states.
class AppEmptyIllustration extends StatelessWidget {
  const AppEmptyIllustration(
    this.illustration, {
    super.key,
    this.width = 112,
    this.height = 90,
  });

  final AppIllustrations illustration;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      illustration.assetPath,
      width: width,
      height: height,
      excludeFromSemantics: true,
    );
  }
}

@immutable
class _AppIconColorMapper extends ColorMapper {
  const _AppIconColorMapper({
    required this.strokeColor,
    required this.duotoneColor,
  });

  static const _strokeSentinel = Color(0xFF14201A);
  static const _duotoneSentinel = Color(0xFFE6F2EB);

  final Color strokeColor;
  final Color duotoneColor;

  @override
  Color substitute(
    String? id,
    String elementName,
    String attributeName,
    Color color,
  ) {
    if (color == _strokeSentinel) return strokeColor;
    if (color == _duotoneSentinel) return duotoneColor;
    return color;
  }

  @override
  bool operator ==(Object other) =>
      other is _AppIconColorMapper &&
      other.strokeColor == strokeColor &&
      other.duotoneColor == duotoneColor;

  @override
  int get hashCode => Object.hash(strokeColor, duotoneColor);
}
