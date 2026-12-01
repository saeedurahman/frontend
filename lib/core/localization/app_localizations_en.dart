// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'PakPOS';

  @override
  String get login => 'Login';

  @override
  String get logout => 'Logout';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get dashboard => 'Dashboard';

  @override
  String get offlineMode => 'Offline Mode';

  @override
  String get navHome => 'Home';

  @override
  String get navKhata => 'Khata';

  @override
  String get navDashboard => 'Dashboard';

  @override
  String get navSales => 'Sales';

  @override
  String get navMore => 'More';

  @override
  String get tabSale => 'Sale';

  @override
  String get tabPurchase => 'Purchase';

  @override
  String get tabCustomers => 'Customers';

  @override
  String get searchProductHint => 'Search or scan';

  @override
  String get allProducts => 'All Products';

  @override
  String shiftOpenCounter(String counter) {
    return 'Shift open · $counter';
  }

  @override
  String get walkInCustomerCash => 'Walk-in customer (cash)';

  @override
  String get change => 'Change';

  @override
  String get reviewAndPay => 'Review & Pay';

  @override
  String itemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get quantityLabel => 'Quantity';

  @override
  String get addToCart => 'Add to cart';

  @override
  String lowStockBadge(String count) {
    return 'Low · $count';
  }

  @override
  String inStockLabel(String count) {
    return '$count in stock';
  }

  @override
  String get allSynced => 'All synced';

  @override
  String get syncing => 'Syncing';

  @override
  String get offlineBannerText => 'Offline · Saved on this phone, will sync';

  @override
  String get notSyncedYet => 'Not synced yet';

  @override
  String get savedOnThisPhone => 'Saved on this phone';

  @override
  String get tryAgain => 'Try Again';

  @override
  String get receivePayment => 'Receive payment';

  @override
  String get giveUdhaar => 'Give udhaar';

  @override
  String get undo => 'UNDO';

  @override
  String get cancel => 'Cancel';

  @override
  String get aging0to30 => '0-30';

  @override
  String get aging31to60 => '31-60';

  @override
  String get aging61to90 => '61-90';

  @override
  String get aging90Plus => '90+';

  @override
  String get daysLabel => 'days';

  @override
  String get splashSubtitle => 'Smart billing & udhaar khata for your shop';

  @override
  String get splashCheckingSession => 'Checking saved session on this phone...';

  @override
  String get onboardingSkip => 'Skip';

  @override
  String get onboardingNext => 'Next';

  @override
  String get onboardingGetStarted => 'Get started';

  @override
  String onboardingStepOf(int step, int total) {
    return '$step of $total';
  }

  @override
  String get onboardingTitle1 => 'Sell & track stock, even without internet';

  @override
  String get onboardingBody1 =>
      'Make bills in seconds from your phone database. Everything syncs automatically when signal returns.';

  @override
  String get onboardingTitle2 => 'Simple Udhaar Khata & reminders';

  @override
  String get onboardingBody2 =>
      'Track what customers owe and what you owe suppliers, with clear aging and WhatsApp reminders.';

  @override
  String get onboardingTitle3 => 'Multi-branch & thermal bills';

  @override
  String get onboardingBody3 =>
      'Switch branches cleanly, keep every shift safe with a PIN lock, and print 58mm or 80mm bills.';

  @override
  String get signInToShop => 'Sign in to your shop';

  @override
  String get phoneAndPassword => 'Phone & Password';

  @override
  String get quickPin => 'Quick PIN';

  @override
  String get phoneNumberLabel => 'Phone number';

  @override
  String get passwordLabel => 'Password';

  @override
  String get addShopCodeOptional => 'Add shop code (optional)';

  @override
  String get hideShopCode => 'Hide shop code';

  @override
  String get shopCodeLabel => 'Shop code';

  @override
  String get signInButton => 'Sign in';

  @override
  String get switchToPinPrompt => 'Signed in before on this phone?';

  @override
  String get switchToPinAction => 'Switch to PIN';

  @override
  String get worksOfflineHint => 'Works offline after your first sign-in';

  @override
  String get offlineSignInBanner =>
      'Offline · Signing in from saved phone credentials';

  @override
  String get enterStaffPin => 'Enter 6-digit staff PIN';

  @override
  String get signInWithPin => 'Sign in with PIN';

  @override
  String get pinSetupNeeded =>
      'Sign in with your phone number and password once on this phone before using Quick PIN.';

  @override
  String get accountLockedTitle => 'Account locked for safety';

  @override
  String get askOwnerHelp => 'Ask Owner / Help';

  @override
  String get tooManyTriesTitle => 'Too many sign-in tries';

  @override
  String tryAgainInSeconds(int seconds) {
    return 'Try again in ${seconds}s';
  }

  @override
  String get screenLockedTitle => 'Screen locked';

  @override
  String get enterPinToContinue => 'Enter your PIN to continue';

  @override
  String get enterPasswordToContinue => 'Enter your password to continue';

  @override
  String get unlockWithPassword => 'Use password instead';

  @override
  String get unlockWithPin => 'Use PIN instead';

  @override
  String get switchUserOrSignOut => 'Switch user or sign out';

  @override
  String get selectStaffMember => 'Select staff member';

  @override
  String get clearLabel => 'Clear';

  @override
  String get switchBranchTitle => 'Switch branch';

  @override
  String get switchBranchSubtitle =>
      'Data & register switch cleanly per branch';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get markAllRead => 'Mark all read';

  @override
  String notificationsFilterUnread(int count) {
    return 'Unread ($count)';
  }

  @override
  String notificationsFilterAll(int count) {
    return 'All ($count)';
  }

  @override
  String get notificationsEmptyTitle => 'You\'re all caught up';

  @override
  String get notificationsEmptyUnread => 'No unread notifications right now.';

  @override
  String get notificationsEmptyAll =>
      'Alerts for stock, khata promises, and sync will appear here.';

  @override
  String get moreCashRegister => 'Cash Register & Shifts';

  @override
  String get moreExpenses => 'Expenses';

  @override
  String get moreReportsExports => 'Reports & Exports';

  @override
  String get moreStaffRoles => 'Staff & Roles';

  @override
  String get moreSubscriptionPlan => 'Subscription & Plan';

  @override
  String get moreSyncCenter => 'Sync Center';

  @override
  String get morePrinterSettings => 'Printer & Settings';

  @override
  String get moreHelpSupport => 'Help & Support';

  @override
  String get moreLockScreen => 'Lock screen';

  @override
  String get moreSignOut => 'Sign out';

  @override
  String get signOutConfirmTitle => 'Sign out?';

  @override
  String get signOutConfirmMessage =>
      'You can sign back in with your phone or PIN.';

  @override
  String get onlineLabel => 'Online';

  @override
  String get syncCenterTitle => 'Sync Center';

  @override
  String get syncNowAction => 'Sync now';

  @override
  String get waitingToUploadHeader => 'WAITING TO UPLOAD';

  @override
  String get syncAllCaughtUpTitle => 'Everything is synced';

  @override
  String get syncAllCaughtUpSubtitle =>
      'All local sales and khata records match the server.';

  @override
  String get reviewAction => 'Review';

  @override
  String get subscriptionEndedTitle => 'Your subscription has ended';

  @override
  String get subscriptionSuspendedTitle => 'Your account is suspended';

  @override
  String get subscriptionCancelledTitle => 'Your subscription was cancelled';

  @override
  String get subscriptionSafeHint =>
      'Your shop records stay completely safe on our servers. Renew your plan to keep billing and syncing.';

  @override
  String get subscriptionRefreshPaid => 'I have paid, refresh';

  @override
  String get subscriptionCallSupport => 'Call support';

  @override
  String get subscriptionWhatsApp => 'WhatsApp';

  @override
  String get subscriptionReadOnlyBanner => 'Read-only mode · Grace period';

  @override
  String subscriptionEndsBanner(String when) {
    return 'Subscription ends $when';
  }

  @override
  String get renewAction => 'Renew';

  @override
  String get noAccessTitle => 'No access';

  @override
  String get noAccessDefaultMessage =>
      'You do not have permission to open this section. Ask the business owner if you need it.';

  @override
  String get goToHomeAction => 'Go to Home';

  @override
  String get clearCartAction => 'Clear';

  @override
  String get changeAction => 'Change';

  @override
  String get removeAction => 'Remove';

  @override
  String get addDiscountAction => 'Add discount';

  @override
  String get holdBillAction => 'Hold bill';

  @override
  String get heldBillsTitle => 'Held bills';

  @override
  String get paymentTitle => 'Payment';

  @override
  String get amountDueLabel => 'Amount due';

  @override
  String get splitPaymentLabel => 'Split payment';

  @override
  String get changeToGiveLabel => 'Change to give';

  @override
  String get completeSaleAction => 'Complete sale';

  @override
  String get allowAnywayOwnerAction => 'Allow anyway (owner)';

  @override
  String get creditLimitReachedTitle => 'Credit limit reached';

  @override
  String get notSyncedYetLabel => 'Not synced yet';

  @override
  String get scanBarcodeTitle => 'Scan barcode';

  @override
  String barcodeNotFoundMessage(String code) {
    return 'Unknown barcode: $code';
  }
}
