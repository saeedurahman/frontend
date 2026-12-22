// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Urdu (`ur`).
class AppLocalizationsUr extends AppLocalizations {
  AppLocalizationsUr([String locale = 'ur']) : super(locale);

  @override
  String get appTitle => 'PakPOS';

  @override
  String get login => 'لاگ ان';

  @override
  String get logout => 'لاگ آؤٹ';

  @override
  String get email => 'ای میل';

  @override
  String get password => 'پاس ورڈ';

  @override
  String get dashboard => 'ڈیش بورڈ';

  @override
  String get offlineMode => 'آف لائن موڈ';

  @override
  String get navHome => 'ہوم';

  @override
  String get navKhata => 'کھاتہ';

  @override
  String get navDashboard => 'ڈیش بورڈ';

  @override
  String get navSales => 'سیلز';

  @override
  String get navMore => 'مزید';

  @override
  String get tabSale => 'سیل';

  @override
  String get tabPurchase => 'خریداری';

  @override
  String get tabCustomers => 'گاہک';

  @override
  String get searchProductHint => 'تلاش یا اسکین کریں';

  @override
  String get allProducts => 'تمام اشیاء';

  @override
  String shiftOpenCounter(String counter) {
    return 'شفٹ کھلی ہے · $counter';
  }

  @override
  String get walkInCustomerCash => 'واک ان گاہک (نقد)';

  @override
  String get change => 'تبدیل کریں';

  @override
  String get reviewAndPay => 'جائزہ اور ادائیگی';

  @override
  String itemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count آئٹمز',
      one: '1 آئٹم',
    );
    return '$_temp0';
  }

  @override
  String get quantityLabel => 'مقدار';

  @override
  String get addToCart => 'کارٹ میں شامل کریں';

  @override
  String lowStockBadge(String count) {
    return 'کم · $count';
  }

  @override
  String inStockLabel(String count) {
    return '$count دستیاب';
  }

  @override
  String get allSynced => 'سب سنک ہے';

  @override
  String get syncing => 'سنک ہو رہا ہے';

  @override
  String get offlineBannerText => 'آف لائن · اس فون پر محفوظ، بعد میں سنک ہوگا';

  @override
  String get notSyncedYet => 'ابھی سنک نہیں ہوا';

  @override
  String get savedOnThisPhone => 'اس فون پر محفوظ ہے';

  @override
  String get tryAgain => 'دوبارہ کوشش کریں';

  @override
  String get receivePayment => 'وصولی';

  @override
  String get giveUdhaar => 'ادھار دیں';

  @override
  String get undo => 'واپس';

  @override
  String get cancel => 'منسوخ';

  @override
  String get aging0to30 => '0-30';

  @override
  String get aging31to60 => '31-60';

  @override
  String get aging61to90 => '61-90';

  @override
  String get aging90Plus => '90+';

  @override
  String get daysLabel => 'دن';

  @override
  String get splashSubtitle => 'آپ کی دکان کے لیے اسمارٹ بلنگ اور ادھار کھاتہ';

  @override
  String get splashCheckingSession => 'فون پر محفوظ سیشن چیک ہو رہا ہے...';

  @override
  String get onboardingSkip => 'چھوڑیں';

  @override
  String get onboardingNext => 'آگے';

  @override
  String get onboardingGetStarted => 'شروع کریں';

  @override
  String onboardingStepOf(int step, int total) {
    return '$step از $total';
  }

  @override
  String get onboardingTitle1 => 'انٹرنیٹ کے بغیر بھی سیل اور اسٹاک سنبھالیں';

  @override
  String get onboardingBody1 =>
      'فون کے ڈیٹابیس سے فوراً بل بنائیں۔ سگنل آتے ہی سب خودکار سنک ہو جائے گا۔';

  @override
  String get onboardingTitle2 => 'آسان ادھار کھاتہ اور یاددہانی';

  @override
  String get onboardingBody2 =>
      'گاہکوں اور سپلائرز کا کھاتہ اور واٹس ایپ یاددہانی آسانی سے سنبھالیں۔';

  @override
  String get onboardingTitle3 => 'ملٹی برانچ اور تھرمل رسیدیں';

  @override
  String get onboardingBody3 =>
      'برانچز آسانی سے بدلیں، پن لاک سے شفٹ محفوظ رکھیں اور رسیدیں پرنٹ کریں۔';

  @override
  String get signInToShop => 'اپنی دکان میں سائن ان کریں';

  @override
  String get phoneAndPassword => 'فون اور پاس ورڈ';

  @override
  String get quickPin => 'فوری پن';

  @override
  String get phoneNumberLabel => 'فون نمبر';

  @override
  String get passwordLabel => 'پاس ورڈ';

  @override
  String get addShopCodeOptional => 'دکان کا کوڈ (اختیاری)';

  @override
  String get hideShopCode => 'دکان کا کوڈ چھپائیں';

  @override
  String get shopCodeLabel => 'دکان کا کوڈ';

  @override
  String get signInButton => 'سائن ان کریں';

  @override
  String get switchToPinPrompt => 'پہلے اس فون پر سائن ان کر چکے ہیں؟';

  @override
  String get switchToPinAction => 'پن استعمال کریں';

  @override
  String get worksOfflineHint => 'پہلے سائن ان کے بعد آف لائن بھی کام کرتا ہے';

  @override
  String get offlineSignInBanner => 'آف لائن · فون پر محفوظ تفصیلات سے سائن ان';

  @override
  String get enterStaffPin => '6 ہندسوں کا اسٹاف پن درج کریں';

  @override
  String get signInWithPin => 'پن سے سائن ان کریں';

  @override
  String get pinSetupNeeded =>
      'فوری پن سے پہلے ایک بار فون نمبر اور پاس ورڈ سے سائن ان کریں۔';

  @override
  String get accountLockedTitle => 'حفاظت کے لیے اکاؤنٹ لاک ہے';

  @override
  String get askOwnerHelp => 'مالک / مدد سے پوچھیں';

  @override
  String get tooManyTriesTitle => 'بہت زیادہ کوششیں';

  @override
  String tryAgainInSeconds(int seconds) {
    return '$seconds سیکنڈ بعد کوشش کریں';
  }

  @override
  String get screenLockedTitle => 'اسکرین لاک ہے';

  @override
  String get enterPinToContinue => 'جاری رکھنے کے لیے اپنا پن درج کریں';

  @override
  String get enterPasswordToContinue =>
      'جاری رکھنے کے لیے اپنا پاس ورڈ درج کریں';

  @override
  String get unlockWithPassword => 'پاس ورڈ استعمال کریں';

  @override
  String get unlockWithPin => 'پن استعمال کریں';

  @override
  String get switchUserOrSignOut => 'صارف بدلیں یا سائن آؤٹ کریں';

  @override
  String get selectStaffMember => 'اسٹاف منتخب کریں';

  @override
  String get clearLabel => 'صاف کریں';

  @override
  String get switchBranchTitle => 'برانچ بدلیں';

  @override
  String get switchBranchSubtitle => 'ہر برانچ کا ڈیٹا اور رجسٹر الگ کھلتا ہے';

  @override
  String get notificationsTitle => 'اطلاعات';

  @override
  String get markAllRead => 'سب پڑھا ہوا نشان زد کریں';

  @override
  String notificationsFilterUnread(int count) {
    return 'نئی ($count)';
  }

  @override
  String notificationsFilterAll(int count) {
    return 'سب ($count)';
  }

  @override
  String get notificationsEmptyTitle => 'کوئی نئی اطلاع نہیں';

  @override
  String get notificationsEmptyUnread => 'اس وقت کوئی نئی اطلاع موجود نہیں۔';

  @override
  String get notificationsEmptyAll =>
      'اسٹاک، کھاتہ یاددہانی اور سنک کی اطلاعات یہاں نظر آئیں گی۔';

  @override
  String get moreCashRegister => 'کیش رجسٹر اور شفٹس';

  @override
  String get moreExpenses => 'اخراجات';

  @override
  String get moreReportsExports => 'رپورٹس اور ایکسپورٹ';

  @override
  String get moreStaffRoles => 'اسٹاف اور اختیارات';

  @override
  String get moreSubscriptionPlan => 'سبسکرپشن اور پلان';

  @override
  String get moreSyncCenter => 'سنک سینٹر';

  @override
  String get morePrinterSettings => 'پرنٹر اور سیٹنگز';

  @override
  String get moreHelpSupport => 'مدد اور سپورٹ';

  @override
  String get moreLockScreen => 'اسکرین لاک کریں';

  @override
  String get moreSignOut => 'سائن آؤٹ';

  @override
  String get signOutConfirmTitle => 'سائن آؤٹ کریں؟';

  @override
  String get signOutConfirmMessage =>
      'آپ اپنے فون یا پن سے دوبارہ سائن ان کر سکتے ہیں۔';

  @override
  String get onlineLabel => 'آن لائن';

  @override
  String get syncCenterTitle => 'سنک سینٹر';

  @override
  String get syncNowAction => 'ابھی سنک کریں';

  @override
  String get waitingToUploadHeader => 'اپ لوڈ کے منتظر';

  @override
  String get syncAllCaughtUpTitle => 'سب کچھ سنک ہو چکا ہے';

  @override
  String get syncAllCaughtUpSubtitle =>
      'تمام مقامی سیلز اور کھاتہ ریکارڈ سرور کے مطابق ہیں۔';

  @override
  String get reviewAction => 'جائزہ لیں';

  @override
  String get subscriptionEndedTitle => 'آپ کی سبسکرپشن ختم ہو گئی ہے';

  @override
  String get subscriptionSuspendedTitle => 'آپ کا اکاؤنٹ معطل ہے';

  @override
  String get subscriptionCancelledTitle => 'آپ کی سبسکرپشن منسوخ کر دی گئی';

  @override
  String get subscriptionSafeHint =>
      'آپ کی دکان کا تمام ریکارڈ ہمارے سرورز پر مکمل محفوظ ہے۔ بلنگ اور سنک جاری رکھنے کے لیے پلان رینیو کریں۔';

  @override
  String get subscriptionRefreshPaid => 'ادائیگی کر دی، ریفریش کریں';

  @override
  String get subscriptionCallSupport => 'سپورٹ کو کال کریں';

  @override
  String get subscriptionWhatsApp => 'واٹس ایپ';

  @override
  String get subscriptionReadOnlyBanner => 'صرف دیکھنے کا موڈ · مہلت کا وقت';

  @override
  String subscriptionEndsBanner(String when) {
    return 'سبسکرپشن $when ختم ہو رہی ہے';
  }

  @override
  String get renewAction => 'رینیو کریں';

  @override
  String get noAccessTitle => 'رسائی نہیں ہے';

  @override
  String get noAccessDefaultMessage =>
      'آپ کو یہ حصہ کھولنے کی اجازت نہیں ہے۔ ضرورت ہو تو دکان کے مالک سے کہیں۔';

  @override
  String get goToHomeAction => 'ہوم پر جائیں';

  @override
  String get clearCartAction => 'خالی کریں';

  @override
  String get changeAction => 'تبدیل کریں';

  @override
  String get removeAction => 'ہٹائیں';

  @override
  String get addDiscountAction => 'رعایت شامل کریں';

  @override
  String get holdBillAction => 'بل روکیں';

  @override
  String get heldBillsTitle => 'روکے گئے بل';

  @override
  String get paymentTitle => 'ادائیگی';

  @override
  String get amountDueLabel => 'واجب الادا رقم';

  @override
  String get splitPaymentLabel => 'متعدد طریقوں سے ادائیگی';

  @override
  String get changeToGiveLabel => 'واپس بقایا';

  @override
  String get completeSaleAction => 'فروخت مکمل کریں';

  @override
  String get allowAnywayOwnerAction => 'پھر بھی اجازت دیں (مالک)';

  @override
  String get creditLimitReachedTitle => 'ادھار کی حد پوری ہو گئی';

  @override
  String get notSyncedYetLabel => 'ابھی سنک نہیں ہوا';

  @override
  String get scanBarcodeTitle => 'بارکوڈ اسکین کریں';

  @override
  String barcodeNotFoundMessage(String code) {
    return 'نامعلوم بارکوڈ: $code';
  }
}
