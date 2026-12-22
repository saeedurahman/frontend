import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/mobile/widgets/app_navigation.dart';

/// Home segmented control tabs gated cleanly by `UserAccess.can`.
enum MobileHomeMode { sale, purchase, customers }

/// Action items inside the mobile More menu, gated strictly by `UserAccess.can`.
enum MobileMoreAction {
  products,
  inventory,
  purchases,
  suppliers,
  cashRegister,
  expenses,
  reports,
  staff,
  subscription,
  syncCenter,
  printerSettings,
  helpSupport,
}

/// Pure permission-first visibility resolver for the mobile shell.
/// Never branches on role-name strings except via `UserAccess.isOwner` which
/// `UserAccess.can` handles automatically.
abstract final class MobileAccessMap {
  static List<AppMobileNavTab> visibleTabsFor(UserAccess access) {
    final tabs = <AppMobileNavTab>[
      if (visibleHomeModesFor(access).isNotEmpty || access.can(Perm.productsView))
        AppMobileNavTab.home,
      if (access.can(Perm.khataView)) AppMobileNavTab.khata,
      if (access.can(Perm.reportsView)) AppMobileNavTab.dashboard,
      if (access.can(Perm.salesView)) AppMobileNavTab.sales,
      AppMobileNavTab.more,
    ];
    return tabs;
  }

  static List<MobileHomeMode> visibleHomeModesFor(UserAccess access) {
    return <MobileHomeMode>[
      if (access.can(Perm.salesCreate)) MobileHomeMode.sale,
      if (access.canAny(const [Perm.purchasesView, Perm.purchasesCreate]))
        MobileHomeMode.purchase,
      if (access.canAny(const [Perm.customersView, Perm.customersLedgerView]))
        MobileHomeMode.customers,
    ];
  }

  static bool canViewNotifications(UserAccess access) =>
      access.can(Perm.notificationsView);

  static List<MobileMoreAction> visibleMoreActionsFor(UserAccess access) {
    return <MobileMoreAction>[
      if (access.can(Perm.productsView)) MobileMoreAction.products,
      if (access.can(Perm.inventoryView)) MobileMoreAction.inventory,
      if (access.can(Perm.purchasesView)) MobileMoreAction.purchases,
      if (access.can(Perm.suppliersView)) MobileMoreAction.suppliers,
      // A cashier without `shifts.view` still opens and closes their own.
      if (access.canAny(const [
        Perm.shiftsView,
        Perm.shiftsOpen,
        Perm.shiftsClose,
      ]))
        MobileMoreAction.cashRegister,
      if (access.can(Perm.expensesView)) MobileMoreAction.expenses,
      if (access.can(Perm.reportsView)) MobileMoreAction.reports,
      if (access.can(Perm.usersView)) MobileMoreAction.staff,
      if (access.isOwner || access.can(Perm.settingsManage))
        MobileMoreAction.subscription,
      MobileMoreAction.syncCenter,
      MobileMoreAction.printerSettings,
      MobileMoreAction.helpSupport,
    ];
  }
}
