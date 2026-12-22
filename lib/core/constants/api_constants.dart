import 'package:flutter/foundation.dart';

abstract final class ApiConstants {
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String liveBaseUrl =
      'https://sasbackend-production-da228f1a.up.railway.app/api/v1';
  static const String debugDefaultBaseUrl = 'http://localhost:8000/api/v1';

  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) return _envBaseUrl;
    return kReleaseMode ? liveBaseUrl : debugDefaultBaseUrl;
  }

  // Reachability probe (cheap, unauthenticated)
  static const String serverTime = '/time';

  // Auth
  static const String login = '/auth/login';
  static const String register = '/auth/register';
  static const String refreshToken = '/auth/refresh';
  static const String logout = '/auth/logout';
  static const String pinLogin = '/auth/login/pin';
  static const String demoTypes = '/auth/demo/types';
  static const String demoLogin = '/auth/demo';
  static const String me = '/auth/me';
  static const String subscriptionStatus = '/subscription/status';
  static const String changePassword = '/auth/change-password';

  // Business
  static const String businesses = '/businesses';
  static const String businessMe = '/business/me';
  static const String branches = '/branches';
  static String branchById(String id) => '/branches/$id';

  // Settings
  static const String settings = '/settings';
  static const String settingsBulk = '/settings/bulk';
  static String settingByKey(String key) => '/settings/$key';

  // Tax rates
  static const String taxRates = '/tax-rates';
  static String taxRateById(String id) => '/tax-rates/$id';

  // Products
  static const String products = '/products';
  static const String categories = '/categories';
  static const String brands = '/brands';
  static const String units = '/units';
  static const String unitConversions = '/units/conversions';
  static const String priceLists = '/prices/lists';
  static String priceListById(String id) => '/prices/lists/$id';
  static String priceListCopy(String id) => '/prices/lists/$id/copy';
  static String priceListAdjust(String id) => '/prices/lists/$id/adjust';
  static String priceListImport(String id) => '/prices/lists/$id/import';
  static String priceListItems(String priceListId) => '/prices/lists/$priceListId/items';
  static String priceListItemsBulk(String priceListId) => '/prices/lists/$priceListId/items/bulk';
  static String priceListItemDelete(String priceListId, String itemId) => '/prices/lists/$priceListId/items/$itemId';
  static const String productsImport = '/products/import';
  static const String productsImportUpload = '/products/import/upload';
  static const String productsImportTemplate = '/products/import/template';
  static const String productsImportBatches = '/products/import/batches';
  static String productsImportUndo(String batchId) => '/products/import/$batchId/undo';
  static const String uploadsImage = '/uploads/image';
  static const String export = '/export';
  static String exportDataset(String dataset) => '/export/$dataset';

  // Sales
  static const String sales = '/sales';
  static const String salePricePreview = '/sales/price-preview';
  static String saleCancel(String id) => '/sales/$id/cancel';
  static String saleVoid(String id) => '/sales/$id/void';
  static String invoiceData(String saleId) => '/invoice/$saleId';
  static String invoiceThermal(String saleId) => '/invoice/$saleId/thermal';
  static const String invoiceExportSales = '/invoice/export/sales';
  static String saleReceiptLink(String saleId) => '/sales/$saleId/receipt-link';
  static const String saleReceiptLinkLookup = '/sales/receipt-link/lookup';
  static String publicReceiptPdf(String token) => '/r/$token?format=pdf';
  static String publicReceiptHtml(String token) => '/r/$token';

  // Receipt layouts & devices
  static const String receiptLayouts = '/receipt-layouts';
  static const String receiptLayoutDesigns = '/receipt-layouts/designs';
  static const String receiptLayoutAssignments = '/receipt-layouts/assignments';
  static String receiptLayoutById(String id) => '/receipt-layouts/$id';
  static String receiptLayoutDuplicate(String id) => '/receipt-layouts/$id/duplicate';
  static const String devices = '/devices';
  static String deviceById(String id) => '/devices/$id';
  static String deviceRevoke(String id) => '/devices/$id/revoke';

  // Returns
  static const String returns = '/returns';
  static const String discounts = '/discounts';
  static String returnById(String id) => '/returns/$id';

  // Registers & Shifts
  static const String registers = '/registers';
  static const String shiftsOpen = '/shifts/open';
  static const String shifts = '/shifts';
  static const String shiftsMyActive = '/shifts/my-active';
  static const String shiftsMyClosed = '/shifts/my-closed';
  static String shiftById(String shiftId) => '/shifts/$shiftId';
  static String shiftClose(String shiftId) => '/shifts/$shiftId/close';

  static String registerActiveShift(String registerId) =>
      '/registers/$registerId/active-shift';

  static String shiftSummary(String shiftId) => '/shifts/$shiftId/summary';
  static String shiftCashMovement(String shiftId) =>
      '/shifts/$shiftId/cash-movement';

  static String productPrice(String productId) => '/prices/product/$productId';


  // Customers
  static const String customers = '/customers';
  static String customerBalance(String id) => '/customers/$id/balance';
  static String customerLedger(String id) => '/customers/$id/ledger';
  static String customerPayments(String id) => '/customers/$id/payments';

  // Suppliers
  static const String suppliers = '/suppliers';
  static String supplierBalance(String supplierId) =>
      '/supplier-ledger/$supplierId/balance';
  static String supplierLedger(String supplierId) =>
      '/supplier-ledger/$supplierId';
  static const String supplierPayments = '/suppliers/payments';
  static String supplierPaymentReverse(String paymentId) =>
      '/suppliers/payments/$paymentId/reverse';
  static String customerPaymentReverse(String paymentId) =>
      '/customers/payments/$paymentId/reverse';

  // Purchases
  static const String purchaseOrders = '/purchases/orders';
  static String purchaseOrder(String id) => '/purchases/orders/$id';
  static String purchaseOrderStatus(String id) =>
      '/purchases/orders/$id/status';
  static const String purchaseReceipts = '/purchases/receipts';
  static String purchaseReceipt(String id) => '/purchases/receipts/$id';

  // Expenses
  static const String expenses = '/expenses';
  static const String expenseCategories = '/expenses/categories';
  static String expenseById(String id) => '/expenses/$id';
  static String expenseCategoryById(String id) => '/expenses/categories/$id';
  static String expensePayments(String expenseId) => '/expenses/$expenseId/payments';

  // Stock & Adjustments
  static const String stockBalances = '/stock/balances';
  static const String stockBalance = '/stock/balance';
  static const String stockMovements = '/stock/movements';
  static const String stockExpiryReport = '/stock/expiry-report';
  static const String adjustments = '/adjustments';

  // Legacy placeholder (unused)
  static const String inventory = '/inventory';

  // Dashboard
  static const String dashboardSummary = '/dashboard/summary';
  static const String dashboardSalesTrend = '/dashboard/sales-trend';

  // Analytics dashboard
  static const String analyticsDashboard = '/analytics/dashboard';
  static const String analyticsKhataSummary = '/analytics/khata-summary';
  static const String analyticsSalesTrend ='/analytics/sales-trend';
  static const String analyticsPaymentBreakdown = '/analytics/payment-breakdown';
  static const String analyticsTopProducts = '/analytics/top-products';
  static const String analyticsRecentTransactions = '/analytics/recent-transactions';
  static const String analyticsInventoryInsights = '/analytics/inventory-insights';
  static const String analyticsSalesSummary = '/analytics/sales-summary';
  static const String analyticsTodayVsYesterday = '/analytics/today-vs-yesterday';
  static const String analyticsCategoryPerformance = '/analytics/category-performance';
  static const String analyticsBranchComparison = '/analytics/branch-comparison';
  static const String analyticsCashierPerformance = '/analytics/cashier-performance';
  static const String analyticsFraudAlerts = '/analytics/fraud-alerts';
  static const String analyticsStockValuation = '/analytics/stock-valuation';
  static const String analyticsCustomerInsights = '/analytics/customer-insights';
  static const String analyticsProfitLoss = '/analytics/profit-loss';
  static const String analyticsExpenseSummary = '/analytics/expense-summary';
  static const String analyticsPeakHours = '/analytics/peak-hours';
  static const String analyticsPeakDays = '/analytics/peak-days';
  static const String analyticsProductMovement = '/analytics/product-movement';
  static const String analyticsDeadStock = '/analytics/dead-stock';
  static const String analyticsTaxSummary = '/analytics/tax-summary';
  static const String analyticsCashInDrawer = '/analytics/cash-in-drawer';
  static const String invoiceExportInventory = '/invoice/export/inventory';

  // Sync
  static const String syncPush = '/sync/push';

  // Notifications
  static const String notifications = '/notifications';
  static const String notificationsMarkRead = '/notifications/mark-read';
  static const String notificationsMarkAllRead = '/notifications/mark-all-read';
  static const String notificationsCheckAlerts = '/notifications/check-alerts';
  static String notificationById(String id) => '/notifications/$id';

  // Audit logs
  static const String auditLogs = '/audit';
  static String auditRecordHistory(String tableName, String recordId) =>
      '/audit/record/$tableName/$recordId';

  // Roles & permissions
  static const String permissions = '/permissions';
  static const String roles = '/roles';
  static String roleById(String id) => '/roles/$id';
  static String rolePermissions(String id) => '/roles/$id/permissions';

  // Users / staff
  static const String users = '/users';
  static String userById(String id) => '/users/$id';
  static String userPin(String id) => '/users/$id/pin';
  static String userPassword(String id) => '/users/$id/password';
  static String userRoles(String id) => '/users/$id/roles';

  // Restaurant — floor plans & tables
  static const String restaurantFloorPlans = '/restaurant/floor-plans';
  static String restaurantFloorPlanById(String id) =>
      '/restaurant/floor-plans/$id';
  static const String restaurantFloorLayout = '/restaurant/floor-layout';
  static const String restaurantTables = '/restaurant/tables';
  static String restaurantTableById(String id) => '/restaurant/tables/$id';
  static String restaurantTableStatus(String id) =>
      '/restaurant/tables/$id/status';

  // Restaurant — modifiers
  static const String restaurantModifierGroups = '/restaurant/modifier-groups';
  static String restaurantModifierGroupById(String id) =>
      '/restaurant/modifier-groups/$id';
  static String restaurantProductModifierGroups(String productId) =>
      '/restaurant/products/$productId/modifier-groups';

  // Dine-in tab lifecycle (extends /sales)
  static const String salesOpenTab = '/sales/open-tab';
  static String saleAddLines(String saleId) => '/sales/$saleId/lines';
  static String saleFireTab(String saleId) => '/sales/$saleId/fire';
  static String saleRequestBill(String saleId) => '/sales/$saleId/request-bill';
  static String saleCompleteTab(String saleId) => '/sales/$saleId/complete';

  // Manufacturing — BOM & production orders
  static const String manufacturingBoms = '/manufacturing/boms';
  static const String manufacturingBomsPreview = '/manufacturing/boms/preview';
  static String manufacturingBom(String id) => '/manufacturing/boms/$id';
  static String manufacturingBomsByProduct(String productId) =>
      '/manufacturing/boms/by-product/$productId';

  static const String manufacturingProductionOrders =
      '/manufacturing/production-orders';
  static String manufacturingProductionOrder(String id) =>
      '/manufacturing/production-orders/$id';
  static String manufacturingProductionOrderStart(String id) =>
      '/manufacturing/production-orders/$id/start';
  static String manufacturingProductionOrderCancel(String id) =>
      '/manufacturing/production-orders/$id/cancel';
  static String manufacturingProductionOrderComplete(String id) =>
      '/manufacturing/production-orders/$id/complete';

  // Accounting — chart of accounts & journal entries
  static const String accountingCoa = '/accounting/coa';
  static String accountingCoaById(String id) => '/accounting/coa/$id';

  static const String accountingJournalEntries = '/accounting/journal-entries';
  static String accountingJournalEntry(String id) =>
      '/accounting/journal-entries/$id';
  static String accountingJournalEntryPost(String id) =>
      '/accounting/journal-entries/$id/post';

  // Restaurant — kitchen KOT
  static const String restaurantKotActive = '/restaurant/kot/active';
  static String restaurantKotById(String id) => '/restaurant/kot/$id';
  static String restaurantKotStatus(String id) => '/restaurant/kot/$id/status';
  static String restaurantKotByTable(String tableId) =>
      '/restaurant/kot/by-table/$tableId';

  // Headers
  static const String contentType = 'application/json';
  static const String accept = 'application/json';
  static const String authorizationHeader = 'Authorization';
  static const String bearerPrefix = 'Bearer ';
  static const String tenantHeader = 'X-Tenant-ID';
}
