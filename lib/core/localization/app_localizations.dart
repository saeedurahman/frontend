import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ur.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'localization/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ur'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'PakPOS'**
  String get appTitle;

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get login;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @dashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboard;

  /// No description provided for @offlineMode.
  ///
  /// In en, this message translates to:
  /// **'Offline Mode'**
  String get offlineMode;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navKhata.
  ///
  /// In en, this message translates to:
  /// **'Khata'**
  String get navKhata;

  /// No description provided for @navDashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get navDashboard;

  /// No description provided for @navSales.
  ///
  /// In en, this message translates to:
  /// **'Sales'**
  String get navSales;

  /// No description provided for @navMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get navMore;

  /// No description provided for @tabSale.
  ///
  /// In en, this message translates to:
  /// **'Sale'**
  String get tabSale;

  /// No description provided for @tabPurchase.
  ///
  /// In en, this message translates to:
  /// **'Purchase'**
  String get tabPurchase;

  /// No description provided for @tabCustomers.
  ///
  /// In en, this message translates to:
  /// **'Customers'**
  String get tabCustomers;

  /// No description provided for @searchProductHint.
  ///
  /// In en, this message translates to:
  /// **'Search or scan'**
  String get searchProductHint;

  /// No description provided for @allProducts.
  ///
  /// In en, this message translates to:
  /// **'All Products'**
  String get allProducts;

  /// No description provided for @shiftOpenCounter.
  ///
  /// In en, this message translates to:
  /// **'Shift open · {counter}'**
  String shiftOpenCounter(String counter);

  /// No description provided for @walkInCustomerCash.
  ///
  /// In en, this message translates to:
  /// **'Walk-in customer (cash)'**
  String get walkInCustomerCash;

  /// No description provided for @change.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get change;

  /// No description provided for @reviewAndPay.
  ///
  /// In en, this message translates to:
  /// **'Review & Pay'**
  String get reviewAndPay;

  /// No description provided for @itemsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String itemsCount(int count);

  /// No description provided for @quantityLabel.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get quantityLabel;

  /// No description provided for @addToCart.
  ///
  /// In en, this message translates to:
  /// **'Add to cart'**
  String get addToCart;

  /// No description provided for @lowStockBadge.
  ///
  /// In en, this message translates to:
  /// **'Low · {count}'**
  String lowStockBadge(String count);

  /// No description provided for @inStockLabel.
  ///
  /// In en, this message translates to:
  /// **'{count} in stock'**
  String inStockLabel(String count);

  /// No description provided for @allSynced.
  ///
  /// In en, this message translates to:
  /// **'All synced'**
  String get allSynced;

  /// No description provided for @syncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing'**
  String get syncing;

  /// No description provided for @offlineBannerText.
  ///
  /// In en, this message translates to:
  /// **'Offline · Saved on this phone, will sync'**
  String get offlineBannerText;

  /// No description provided for @notSyncedYet.
  ///
  /// In en, this message translates to:
  /// **'Not synced yet'**
  String get notSyncedYet;

  /// No description provided for @savedOnThisPhone.
  ///
  /// In en, this message translates to:
  /// **'Saved on this phone'**
  String get savedOnThisPhone;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try Again'**
  String get tryAgain;

  /// No description provided for @receivePayment.
  ///
  /// In en, this message translates to:
  /// **'Receive payment'**
  String get receivePayment;

  /// No description provided for @giveUdhaar.
  ///
  /// In en, this message translates to:
  /// **'Give udhaar'**
  String get giveUdhaar;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'UNDO'**
  String get undo;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @aging0to30.
  ///
  /// In en, this message translates to:
  /// **'0-30'**
  String get aging0to30;

  /// No description provided for @aging31to60.
  ///
  /// In en, this message translates to:
  /// **'31-60'**
  String get aging31to60;

  /// No description provided for @aging61to90.
  ///
  /// In en, this message translates to:
  /// **'61-90'**
  String get aging61to90;

  /// No description provided for @aging90Plus.
  ///
  /// In en, this message translates to:
  /// **'90+'**
  String get aging90Plus;

  /// No description provided for @daysLabel.
  ///
  /// In en, this message translates to:
  /// **'days'**
  String get daysLabel;

  /// No description provided for @splashSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Smart billing & udhaar khata for your shop'**
  String get splashSubtitle;

  /// No description provided for @splashCheckingSession.
  ///
  /// In en, this message translates to:
  /// **'Checking saved session on this phone...'**
  String get splashCheckingSession;

  /// No description provided for @onboardingSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get onboardingSkip;

  /// No description provided for @onboardingNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get onboardingNext;

  /// No description provided for @onboardingGetStarted.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get onboardingGetStarted;

  /// No description provided for @onboardingStepOf.
  ///
  /// In en, this message translates to:
  /// **'{step} of {total}'**
  String onboardingStepOf(int step, int total);

  /// No description provided for @onboardingTitle1.
  ///
  /// In en, this message translates to:
  /// **'Sell & track stock, even without internet'**
  String get onboardingTitle1;

  /// No description provided for @onboardingBody1.
  ///
  /// In en, this message translates to:
  /// **'Make bills in seconds from your phone database. Everything syncs automatically when signal returns.'**
  String get onboardingBody1;

  /// No description provided for @onboardingTitle2.
  ///
  /// In en, this message translates to:
  /// **'Simple Udhaar Khata & reminders'**
  String get onboardingTitle2;

  /// No description provided for @onboardingBody2.
  ///
  /// In en, this message translates to:
  /// **'Track what customers owe and what you owe suppliers, with clear aging and WhatsApp reminders.'**
  String get onboardingBody2;

  /// No description provided for @onboardingTitle3.
  ///
  /// In en, this message translates to:
  /// **'Multi-branch & thermal bills'**
  String get onboardingTitle3;

  /// No description provided for @onboardingBody3.
  ///
  /// In en, this message translates to:
  /// **'Switch branches cleanly, keep every shift safe with a PIN lock, and print 58mm or 80mm bills.'**
  String get onboardingBody3;

  /// No description provided for @signInToShop.
  ///
  /// In en, this message translates to:
  /// **'Sign in to your shop'**
  String get signInToShop;

  /// No description provided for @phoneAndPassword.
  ///
  /// In en, this message translates to:
  /// **'Phone & Password'**
  String get phoneAndPassword;

  /// No description provided for @quickPin.
  ///
  /// In en, this message translates to:
  /// **'Quick PIN'**
  String get quickPin;

  /// No description provided for @phoneNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get phoneNumberLabel;

  /// No description provided for @passwordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passwordLabel;

  /// No description provided for @addShopCodeOptional.
  ///
  /// In en, this message translates to:
  /// **'Add shop code (optional)'**
  String get addShopCodeOptional;

  /// No description provided for @hideShopCode.
  ///
  /// In en, this message translates to:
  /// **'Hide shop code'**
  String get hideShopCode;

  /// No description provided for @shopCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Shop code'**
  String get shopCodeLabel;

  /// No description provided for @signInButton.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInButton;

  /// No description provided for @switchToPinPrompt.
  ///
  /// In en, this message translates to:
  /// **'Signed in before on this phone?'**
  String get switchToPinPrompt;

  /// No description provided for @switchToPinAction.
  ///
  /// In en, this message translates to:
  /// **'Switch to PIN'**
  String get switchToPinAction;

  /// No description provided for @worksOfflineHint.
  ///
  /// In en, this message translates to:
  /// **'Works offline after your first sign-in'**
  String get worksOfflineHint;

  /// No description provided for @offlineSignInBanner.
  ///
  /// In en, this message translates to:
  /// **'Offline · Signing in from saved phone credentials'**
  String get offlineSignInBanner;

  /// No description provided for @enterStaffPin.
  ///
  /// In en, this message translates to:
  /// **'Enter 6-digit staff PIN'**
  String get enterStaffPin;

  /// No description provided for @signInWithPin.
  ///
  /// In en, this message translates to:
  /// **'Sign in with PIN'**
  String get signInWithPin;

  /// No description provided for @pinSetupNeeded.
  ///
  /// In en, this message translates to:
  /// **'Sign in with your phone number and password once on this phone before using Quick PIN.'**
  String get pinSetupNeeded;

  /// No description provided for @accountLockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Account locked for safety'**
  String get accountLockedTitle;

  /// No description provided for @askOwnerHelp.
  ///
  /// In en, this message translates to:
  /// **'Ask Owner / Help'**
  String get askOwnerHelp;

  /// No description provided for @tooManyTriesTitle.
  ///
  /// In en, this message translates to:
  /// **'Too many sign-in tries'**
  String get tooManyTriesTitle;

  /// No description provided for @tryAgainInSeconds.
  ///
  /// In en, this message translates to:
  /// **'Try again in {seconds}s'**
  String tryAgainInSeconds(int seconds);

  /// No description provided for @screenLockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Screen locked'**
  String get screenLockedTitle;

  /// No description provided for @enterPinToContinue.
  ///
  /// In en, this message translates to:
  /// **'Enter your PIN to continue'**
  String get enterPinToContinue;

  /// No description provided for @enterPasswordToContinue.
  ///
  /// In en, this message translates to:
  /// **'Enter your password to continue'**
  String get enterPasswordToContinue;

  /// No description provided for @unlockWithPassword.
  ///
  /// In en, this message translates to:
  /// **'Use password instead'**
  String get unlockWithPassword;

  /// No description provided for @unlockWithPin.
  ///
  /// In en, this message translates to:
  /// **'Use PIN instead'**
  String get unlockWithPin;

  /// No description provided for @switchUserOrSignOut.
  ///
  /// In en, this message translates to:
  /// **'Switch user or sign out'**
  String get switchUserOrSignOut;

  /// No description provided for @selectStaffMember.
  ///
  /// In en, this message translates to:
  /// **'Select staff member'**
  String get selectStaffMember;

  /// No description provided for @clearLabel.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clearLabel;

  /// No description provided for @switchBranchTitle.
  ///
  /// In en, this message translates to:
  /// **'Switch branch'**
  String get switchBranchTitle;

  /// No description provided for @switchBranchSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Data & register switch cleanly per branch'**
  String get switchBranchSubtitle;

  /// No description provided for @notificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsTitle;

  /// No description provided for @markAllRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get markAllRead;

  /// No description provided for @notificationsFilterUnread.
  ///
  /// In en, this message translates to:
  /// **'Unread ({count})'**
  String notificationsFilterUnread(int count);

  /// No description provided for @notificationsFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All ({count})'**
  String notificationsFilterAll(int count);

  /// No description provided for @notificationsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'You\'re all caught up'**
  String get notificationsEmptyTitle;

  /// No description provided for @notificationsEmptyUnread.
  ///
  /// In en, this message translates to:
  /// **'No unread notifications right now.'**
  String get notificationsEmptyUnread;

  /// No description provided for @notificationsEmptyAll.
  ///
  /// In en, this message translates to:
  /// **'Alerts for stock, khata promises, and sync will appear here.'**
  String get notificationsEmptyAll;

  /// No description provided for @moreCashRegister.
  ///
  /// In en, this message translates to:
  /// **'Cash Register & Shifts'**
  String get moreCashRegister;

  /// No description provided for @moreExpenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get moreExpenses;

  /// No description provided for @moreReportsExports.
  ///
  /// In en, this message translates to:
  /// **'Reports & Exports'**
  String get moreReportsExports;

  /// No description provided for @moreStaffRoles.
  ///
  /// In en, this message translates to:
  /// **'Staff & Roles'**
  String get moreStaffRoles;

  /// No description provided for @moreSubscriptionPlan.
  ///
  /// In en, this message translates to:
  /// **'Subscription & Plan'**
  String get moreSubscriptionPlan;

  /// No description provided for @moreSyncCenter.
  ///
  /// In en, this message translates to:
  /// **'Sync Center'**
  String get moreSyncCenter;

  /// No description provided for @morePrinterSettings.
  ///
  /// In en, this message translates to:
  /// **'Printer & Settings'**
  String get morePrinterSettings;

  /// No description provided for @moreHelpSupport.
  ///
  /// In en, this message translates to:
  /// **'Help & Support'**
  String get moreHelpSupport;

  /// No description provided for @moreLockScreen.
  ///
  /// In en, this message translates to:
  /// **'Lock screen'**
  String get moreLockScreen;

  /// No description provided for @moreSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get moreSignOut;

  /// No description provided for @signOutConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get signOutConfirmTitle;

  /// No description provided for @signOutConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'You can sign back in with your phone or PIN.'**
  String get signOutConfirmMessage;

  /// No description provided for @onlineLabel.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get onlineLabel;

  /// No description provided for @syncCenterTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync Center'**
  String get syncCenterTitle;

  /// No description provided for @syncNowAction.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncNowAction;

  /// No description provided for @waitingToUploadHeader.
  ///
  /// In en, this message translates to:
  /// **'WAITING TO UPLOAD'**
  String get waitingToUploadHeader;

  /// No description provided for @syncAllCaughtUpTitle.
  ///
  /// In en, this message translates to:
  /// **'Everything is synced'**
  String get syncAllCaughtUpTitle;

  /// No description provided for @syncAllCaughtUpSubtitle.
  ///
  /// In en, this message translates to:
  /// **'All local sales and khata records match the server.'**
  String get syncAllCaughtUpSubtitle;

  /// No description provided for @reviewAction.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get reviewAction;

  /// No description provided for @subscriptionEndedTitle.
  ///
  /// In en, this message translates to:
  /// **'Your subscription has ended'**
  String get subscriptionEndedTitle;

  /// No description provided for @subscriptionSuspendedTitle.
  ///
  /// In en, this message translates to:
  /// **'Your account is suspended'**
  String get subscriptionSuspendedTitle;

  /// No description provided for @subscriptionCancelledTitle.
  ///
  /// In en, this message translates to:
  /// **'Your subscription was cancelled'**
  String get subscriptionCancelledTitle;

  /// No description provided for @subscriptionSafeHint.
  ///
  /// In en, this message translates to:
  /// **'Your shop records stay completely safe on our servers. Renew your plan to keep billing and syncing.'**
  String get subscriptionSafeHint;

  /// No description provided for @subscriptionRefreshPaid.
  ///
  /// In en, this message translates to:
  /// **'I have paid, refresh'**
  String get subscriptionRefreshPaid;

  /// No description provided for @subscriptionCallSupport.
  ///
  /// In en, this message translates to:
  /// **'Call support'**
  String get subscriptionCallSupport;

  /// No description provided for @subscriptionWhatsApp.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp'**
  String get subscriptionWhatsApp;

  /// No description provided for @subscriptionReadOnlyBanner.
  ///
  /// In en, this message translates to:
  /// **'Read-only mode · Grace period'**
  String get subscriptionReadOnlyBanner;

  /// No description provided for @subscriptionEndsBanner.
  ///
  /// In en, this message translates to:
  /// **'Subscription ends {when}'**
  String subscriptionEndsBanner(String when);

  /// No description provided for @renewAction.
  ///
  /// In en, this message translates to:
  /// **'Renew'**
  String get renewAction;

  /// No description provided for @noAccessTitle.
  ///
  /// In en, this message translates to:
  /// **'No access'**
  String get noAccessTitle;

  /// No description provided for @noAccessDefaultMessage.
  ///
  /// In en, this message translates to:
  /// **'You do not have permission to open this section. Ask the business owner if you need it.'**
  String get noAccessDefaultMessage;

  /// No description provided for @goToHomeAction.
  ///
  /// In en, this message translates to:
  /// **'Go to Home'**
  String get goToHomeAction;

  /// No description provided for @clearCartAction.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clearCartAction;

  /// No description provided for @changeAction.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get changeAction;

  /// No description provided for @removeAction.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeAction;

  /// No description provided for @addDiscountAction.
  ///
  /// In en, this message translates to:
  /// **'Add discount'**
  String get addDiscountAction;

  /// No description provided for @holdBillAction.
  ///
  /// In en, this message translates to:
  /// **'Hold bill'**
  String get holdBillAction;

  /// No description provided for @heldBillsTitle.
  ///
  /// In en, this message translates to:
  /// **'Held bills'**
  String get heldBillsTitle;

  /// No description provided for @paymentTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get paymentTitle;

  /// No description provided for @amountDueLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount due'**
  String get amountDueLabel;

  /// No description provided for @splitPaymentLabel.
  ///
  /// In en, this message translates to:
  /// **'Split payment'**
  String get splitPaymentLabel;

  /// No description provided for @changeToGiveLabel.
  ///
  /// In en, this message translates to:
  /// **'Change to give'**
  String get changeToGiveLabel;

  /// No description provided for @completeSaleAction.
  ///
  /// In en, this message translates to:
  /// **'Complete sale'**
  String get completeSaleAction;

  /// No description provided for @allowAnywayOwnerAction.
  ///
  /// In en, this message translates to:
  /// **'Allow anyway (owner)'**
  String get allowAnywayOwnerAction;

  /// No description provided for @creditLimitReachedTitle.
  ///
  /// In en, this message translates to:
  /// **'Credit limit reached'**
  String get creditLimitReachedTitle;

  /// No description provided for @notSyncedYetLabel.
  ///
  /// In en, this message translates to:
  /// **'Not synced yet'**
  String get notSyncedYetLabel;

  /// No description provided for @scanBarcodeTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan barcode'**
  String get scanBarcodeTitle;

  /// No description provided for @barcodeNotFoundMessage.
  ///
  /// In en, this message translates to:
  /// **'Unknown barcode: {code}'**
  String barcodeNotFoundMessage(String code);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ur'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ur':
      return AppLocalizationsUr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
