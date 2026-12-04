import 'package:frantend/features/settings/presentation/pages/tax_prices_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/router/route_guards.dart';
import 'package:frantend/core/router/route_names.dart';
import 'package:frantend/core/session/business_session_cubit.dart';
import 'package:frantend/features/auth/presentation/pages/landing_page.dart';
import 'package:frantend/features/auth/presentation/pages/login_page.dart';
import 'package:frantend/features/auth/presentation/pages/pin_login_page.dart';
import 'package:frantend/features/auth/presentation/pages/register/register_page.dart';
import 'package:frantend/features/auth/presentation/pages/register/register_success.dart';
import 'package:frantend/features/auth/presentation/pages/register/step1_business_info.dart';
import 'package:frantend/features/auth/presentation/pages/register/step2_business_type.dart';
import 'package:frantend/features/auth/presentation/pages/register/step3_branch.dart';
import 'package:frantend/features/auth/presentation/pages/register/step4_owner.dart';
import 'package:frantend/features/register/presentation/widgets/register_flow_shell.dart';
import 'package:frantend/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:frantend/features/pos/presentation/cubit/pos_cubit.dart';
import 'package:frantend/features/pos/presentation/pages/pos_page.dart';
import 'package:frantend/features/pos/presentation/pages/receipt_preview_page.dart';
import 'package:frantend/features/pos/data/models/sale_response_model.dart';
import 'package:frantend/features/returns/presentation/pages/process_return_page.dart';
import 'package:frantend/features/returns/presentation/pages/return_detail_page.dart';
import 'package:frantend/features/returns/presentation/pages/returns_list_page.dart';
import 'package:frantend/features/restaurant/presentation/pages/kitchen_display_page.dart';
import 'package:frantend/features/restaurant/presentation/pages/tables_floor_page.dart';
import 'package:frantend/features/sales/presentation/pages/sale_detail_page.dart';
import 'package:frantend/features/sales/presentation/pages/sales_list_page.dart';
import 'package:frantend/features/inventory/presentation/pages/expiry_report_page.dart';
import 'package:frantend/features/inventory/presentation/pages/inventory_stock_page.dart';
import 'package:frantend/features/inventory/presentation/pages/stock_movements_page.dart';
import 'package:frantend/features/products/presentation/pages/price_lists_page.dart';
import 'package:frantend/features/products/presentation/pages/product_form_page.dart';
import 'package:frantend/features/products/presentation/pages/products_list_page.dart';
import 'package:frantend/features/quick_add/presentation/pages/quick_add_page.dart';
import 'package:frantend/features/quick_add/presentation/pages/quick_add_settings_page.dart';
import 'package:frantend/features/products/presentation/complete_details/complete_details_page.dart';
import 'package:frantend/features/purchases/presentation/pages/goods_receipt_page.dart';
import 'package:frantend/features/purchases/presentation/pages/purchase_order_detail_page.dart';
import 'package:frantend/features/purchases/presentation/pages/purchase_order_form_page.dart';
import 'package:frantend/features/purchases/presentation/pages/purchase_orders_list_page.dart';
import 'package:frantend/features/accounting/presentation/pages/coa_form_page.dart';
import 'package:frantend/features/accounting/presentation/pages/coa_list_page.dart';
import 'package:frantend/features/accounting/presentation/pages/journal_entries_list_page.dart';
import 'package:frantend/features/accounting/presentation/pages/journal_entry_detail_page.dart';
import 'package:frantend/features/accounting/presentation/pages/journal_entry_form_page.dart';
import 'package:frantend/features/manufacturing/presentation/pages/bom_form_page.dart';
import 'package:frantend/features/manufacturing/presentation/pages/boms_list_page.dart';
import 'package:frantend/features/manufacturing/presentation/pages/production_order_detail_page.dart';
import 'package:frantend/features/manufacturing/presentation/pages/production_order_form_page.dart';
import 'package:frantend/features/manufacturing/presentation/pages/production_orders_list_page.dart';
import 'package:frantend/features/cash_register/data/models/shift_summary_model.dart';
import 'package:frantend/features/cash_register/presentation/pages/close_shift_page.dart';
import 'package:frantend/features/cash_register/presentation/pages/current_shift_page.dart';
import 'package:frantend/features/cash_register/presentation/pages/shift_detail_page.dart';
import 'package:frantend/features/cash_register/presentation/pages/shift_history_page.dart';
import 'package:frantend/features/customers/presentation/pages/customer_form_page.dart';
import 'package:frantend/features/customers/presentation/pages/customer_ledger_page.dart';
import 'package:frantend/features/customers/presentation/pages/customers_list_page.dart';
import 'package:frantend/features/khata/domain/party_type.dart';
import 'package:frantend/features/khata/presentation/pages/khata_hub_page.dart';
import 'package:frantend/features/khata/presentation/pages/khata_messages_page.dart';
import 'package:frantend/features/khata/presentation/pages/khata_statement_page.dart';
import 'package:frantend/features/khata/presentation/pages/payment_details_page.dart';
import 'package:frantend/features/khata/presentation/pages/supplier_ledger_page.dart';
import 'package:frantend/features/suppliers/presentation/pages/supplier_form_page.dart';
import 'package:frantend/features/suppliers/presentation/pages/suppliers_list_page.dart';
import 'package:frantend/features/expenses/presentation/pages/expense_detail_page.dart';
import 'package:frantend/features/expenses/presentation/pages/expense_form_page.dart';
import 'package:frantend/features/expenses/presentation/pages/expenses_list_page.dart';
import 'package:frantend/features/auth/presentation/pages/change_password_page.dart';
import 'package:frantend/features/receipts/presentation/pages/receipt_assignments_page.dart';
import 'package:frantend/features/receipts/presentation/pages/receipt_layout_editor_page.dart';
import 'package:frantend/features/receipts/presentation/pages/receipt_layouts_page.dart';
import 'package:frantend/features/settings/presentation/pages/devices_page.dart';
import 'package:frantend/features/settings/presentation/pages/printer_settings_page.dart';
import 'package:frantend/features/settings/presentation/pages/settings_page.dart';
import 'package:frantend/features/settings/presentation/settings_catalog.dart';
import 'package:frantend/features/sync/presentation/pages/failed_items_page.dart';
import 'package:frantend/features/sync/presentation/pages/flags_page.dart';
import 'package:frantend/features/sync/presentation/pages/sync_page.dart';
import 'package:frantend/core/brand/app_brand.dart';
import 'package:frantend/features/subscription/presentation/pages/no_access_page.dart';
import 'package:frantend/features/subscription/presentation/pages/subscription_expired_page.dart';
import 'package:frantend/features/subscription/presentation/pages/subscription_settings_page.dart';
import 'package:frantend/features/notifications/presentation/pages/notifications_page.dart';
import 'package:frantend/features/audit/presentation/pages/audit_logs_page.dart';
import 'package:frantend/features/reports/presentation/pages/reports_page.dart';
import 'package:frantend/features/roles/presentation/pages/role_form_page.dart';
import 'package:frantend/features/roles/presentation/pages/roles_list_page.dart';
import 'package:frantend/features/users/presentation/pages/user_form_page.dart';
import 'package:frantend/features/users/presentation/pages/users_list_page.dart';
import 'package:frantend/shared/widgets/layout/kitchen_shell.dart';
import 'package:frantend/shared/widgets/layout/app_shell.dart';
import 'package:frantend/features/auth/presentation/pages/demo_types_page.dart';
import 'package:go_router/go_router.dart';

class AppRouter {
  AppRouter(this._authGuard);

  final AuthGuard _authGuard;

  late final GoRouter router = GoRouter(
    initialLocation: RouteNames.root,
    refreshListenable: _authGuard,
    redirect: (context, state) {
      if (state.matchedLocation == RouteNames.root) {
        return _authGuard.isAuthenticated
            ? _authGuard.homeRoute
            : RouteNames.landing;
      }
      // `state.uri` keeps the query, which the no-access page uses to send
      // the user back once access is granted.
      return _authGuard.redirect(state.uri.toString());
    },
    routes: [
      GoRoute(
        path: RouteNames.landing,
        builder: (_, __) => const LandingPage(),
      ),
      GoRoute(
        path: RouteNames.login,
        builder: (_, __) => const LoginPage(),
      ),
      GoRoute(
        path: RouteNames.pinLogin,
        builder: (_, __) => const PinLoginPage(),
      ),
      GoRoute(
        path: RouteNames.demo,
        builder: (_, __) => const DemoTypesPage(),
      ),
      GoRoute(
        path: RouteNames.subscriptionExpired,
        builder: (_, __) => const SubscriptionExpiredPage(),
      ),
      ShellRoute(
        builder: (context, state, child) => RegisterFlowShell(child: child),
        routes: [
          GoRoute(
            path: RouteNames.register,
            builder: (_, __) => const RegisterPage(),
          ),
          GoRoute(
            path: RouteNames.registerStep1,
            builder: (_, __) => const Step1BusinessInfoPage(),
          ),
          GoRoute(
            path: RouteNames.registerStep2,
            builder: (_, __) => const Step2BusinessTypePage(),
          ),
          GoRoute(
            path: RouteNames.registerStep3,
            builder: (_, __) => const Step3BranchPage(),
          ),
          GoRoute(
            path: RouteNames.registerStep4,
            builder: (_, __) => const Step4OwnerPage(),
          ),
          GoRoute(
            path: RouteNames.registerSuccess,
            builder: (_, __) => const RegisterSuccessPage(),
          ),
        ],
      ),
      ShellRoute(
        builder: (context, state, child) => KitchenShell(child: child),
        routes: [
          GoRoute(
            path: RouteNames.kitchen,
            redirect: (_, __) {
              final flags = sl<BusinessSessionCubit>().state.flags;
              if (!flags.showKitchenNav) return RouteNames.dashboard;
              return null;
            },
            builder: (_, __) => const KitchenDisplayPage(),
          ),
        ],
      ),
      ShellRoute(
        builder: (context, state, child) {
          final meta = _metaForPath(state.uri.path);
          return AppShell(
            title: meta.$1,
            breadcrumb: meta.$2,
            child: child,
          );
        },
        routes: [
          GoRoute(
            path: RouteNames.dashboard,
            builder: (_, __) => const DashboardPage(),
          ),
          GoRoute(
            path: RouteNames.noAccess,
            builder: (_, __) => const NoAccessPage(),
          ),
          GoRoute(
            path: RouteNames.sync,
            builder: (_, __) => const SyncPage(),
          ),
          GoRoute(
            path: RouteNames.syncFailed,
            builder: (_, __) => const FailedItemsPage(),
          ),
          GoRoute(
            path: RouteNames.syncFlags,
            builder: (_, __) => const FlagsPage(),
          ),
          GoRoute(
            path: RouteNames.pos,
            builder: (_, state) {
              final query = state.uri.queryParameters;
              return BlocProvider(
                create: (_) => sl<PosCubit>()
                  ..init(
                    dineInTableId: query['tableId'],
                    dineInSaleId: query['saleId'],
                    dineInTableNumber: query['tableNumber'],
                    dineInTableStatus: query['tableStatus'],
                  ),
                child: const PosPage(),
              );
            },
            routes: [
              GoRoute(
                path: 'receipt',
                builder: (_, state) => ReceiptPreviewPage(
                  sale: state.extra as SaleResponseModel,
                ),
              ),
            ],
          ),
          GoRoute(
            path: RouteNames.products,
            builder: (_, __) => const ProductsListPage(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (_, __) => const ProductFormPage(),
              ),
              GoRoute(
                path: 'quick-add',
                builder: (_, state) => QuickAddPage(
                  startInPurchaseMode: state.uri.queryParameters['mode'] == 'purchase',
                ),
              ),
              GoRoute(
                path: 'complete-details',
                builder: (_, __) => const CompleteDetailsPage(),
              ),
              GoRoute(
                path: ':id/edit',
                builder: (_, state) => ProductFormPage(
                  productId: state.pathParameters['id'],
                ),
              ),
              GoRoute(
                path: ':id',
                redirect: (_, state) =>
                    '${RouteNames.products}/${state.pathParameters['id']}/edit',
              ),
            ],
          ),
          GoRoute(
            path: RouteNames.priceLists,
            builder: (_, __) => const PriceListsPage(),
          ),
          GoRoute(
            path: RouteNames.inventory,
            builder: (_, __) => const InventoryStockPage(),
            routes: [
              GoRoute(
                path: 'expiry',
                builder: (_, __) => const ExpiryReportPage(),
              ),
              GoRoute(
                path: 'movements/:productId',
                builder: (_, state) => StockMovementsPage(
                  productId: state.pathParameters['productId']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: RouteNames.purchases,
            builder: (_, __) => const PurchaseOrdersListPage(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (_, __) => const PurchaseOrderFormPage(),
              ),
              GoRoute(
                path: ':id/receive',
                builder: (_, state) => GoodsReceiptPage(
                  purchaseOrderId: state.pathParameters['id']!,
                ),
              ),
              GoRoute(
                path: ':id',
                builder: (_, state) => PurchaseOrderDetailPage(
                  orderId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: RouteNames.manufacturing,
            redirect: (_, __) {
              final flags = sl<BusinessSessionCubit>().state.flags;
              if (!flags.showManufacturingNav) return RouteNames.dashboard;
              return null;
            },
            builder: (_, __) => const ProductionOrdersListPage(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (_, __) => const ProductionOrderFormPage(),
              ),
              GoRoute(
                path: 'boms',
                builder: (_, __) => const BomsListPage(),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (_, __) => const BomFormPage(),
                  ),
                  GoRoute(
                    path: ':bomId',
                    builder: (_, state) => BomFormPage(
                      bomId: state.pathParameters['bomId'],
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: ':orderId',
                builder: (_, state) => ProductionOrderDetailPage(
                  orderId: state.pathParameters['orderId']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: RouteNames.sales,
            builder: (_, __) => const SalesListPage(),
            routes: [
              GoRoute(
                path: ':id',
                builder: (_, state) => SaleDetailPage(
                  saleId: state.pathParameters['id']!,
                ),
                routes: [
                  GoRoute(
                    path: 'return',
                    builder: (_, state) => ProcessReturnPage(
                      saleId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: RouteNames.returns,
            builder: (_, __) => const ReturnsListPage(),
            routes: [
              GoRoute(
                path: ':id',
                builder: (_, state) => ReturnDetailPage(
                  returnId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: RouteNames.restaurantTables,
            redirect: (_, __) {
              final flags = sl<BusinessSessionCubit>().state.flags;
              if (!flags.showTablesNav) return RouteNames.dashboard;
              return null;
            },
            builder: (_, __) => const TablesFloorPage(),
          ),
          GoRoute(
            path: RouteNames.customers,
            builder: (_, __) => const CustomersListPage(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (_, __) => const CustomerFormPage(),
              ),
              GoRoute(
                path: ':id/edit',
                builder: (_, state) => CustomerFormPage(
                  customerId: state.pathParameters['id'],
                ),
              ),
              GoRoute(
                path: ':id',
                builder: (_, state) => CustomerLedgerPage(
                  customerId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: RouteNames.suppliers,
            builder: (_, __) => const SuppliersListPage(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (_, __) => const SupplierFormPage(),
              ),
              GoRoute(
                path: ':id/edit',
                builder: (_, state) => SupplierFormPage(
                  supplierId: state.pathParameters['id'],
                ),
              ),
              GoRoute(
                path: ':id',
                builder: (_, state) => SupplierLedgerPage(
                  supplierId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: RouteNames.khata,
            builder: (_, state) {
              final tab = PartyType.parse(
                state.uri.queryParameters['tab'] ?? '',
              );
              // A new key, so a link to the other tab opens on it.
              return KhataHubPage(key: ValueKey(tab), initialTab: tab);
            },
          ),
          GoRoute(
            path: RouteNames.khataStatement,
            builder: (_, state) => KhataStatementPage(
              partyType: PartyType.parse(state.pathParameters['partyType']!),
              partyId: state.pathParameters['partyId']!,
            ),
          ),
          GoRoute(
            path: RouteNames.expenses,
            builder: (_, __) => const ExpensesListPage(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (_, __) => const ExpenseFormPage(),
              ),
              GoRoute(
                path: ':id/edit',
                builder: (_, state) => ExpenseFormPage(
                  expenseId: state.pathParameters['id'],
                ),
              ),
              GoRoute(
                path: ':id',
                builder: (_, state) => ExpenseDetailPage(
                  expenseId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: RouteNames.accounting,
            redirect: (_, __) {
              final flags = sl<BusinessSessionCubit>().state.flags;
              if (!flags.showAccountingNav) return RouteNames.dashboard;
              return null;
            },
            builder: (_, __) => const JournalEntriesListPage(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (_, __) => const JournalEntryFormPage(),
              ),
              GoRoute(
                path: 'coa',
                builder: (_, __) => const CoaListPage(),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (_, __) => const CoaFormPage(),
                  ),
                  GoRoute(
                    path: ':accountId',
                    builder: (_, state) => CoaFormPage(
                      accountId: state.pathParameters['accountId'],
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: ':entryId',
                builder: (_, state) => JournalEntryDetailPage(
                  entryId: state.pathParameters['entryId']!,
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (_, state) => JournalEntryFormPage(
                      entryId: state.pathParameters['entryId'],
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: RouteNames.staff,
            builder: (_, __) => const UsersListPage(),
            routes: [
              GoRoute(
                path: 'new',
                builder: (_, __) => const UserFormPage(),
              ),
              GoRoute(
                path: ':id/edit',
                builder: (_, state) => UserFormPage(
                  userId: state.pathParameters['id'],
                ),
              ),
            ],
          ),
          GoRoute(
            path: RouteNames.cashRegister,
            builder: (_, __) => const CurrentShiftPage(),
            routes: [
              GoRoute(
                path: 'history',
                builder: (_, __) => const ShiftHistoryPage(),
                routes: [
                  GoRoute(
                    path: ':shiftId',
                    builder: (_, state) => ShiftDetailPage(
                      shiftId: state.pathParameters['shiftId']!,
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'close',
                builder: (_, state) {
                  final extra = state.extra as Map<String, dynamic>?;
                  return CloseShiftPage(
                    shiftId: extra?['shiftId'] as String? ?? '',
                    summary: extra?['summary'] as ShiftSummaryModel? ??
                        const ShiftSummaryModel(),
                    registerName: extra?['registerName'] as String? ?? '',
                  );
                },
              ),
            ],
          ),
          GoRoute(
            path: RouteNames.analytics,
            builder: (_, __) => const ReportsPage(),
          ),
          GoRoute(
            path: RouteNames.reports,
            redirect: (_, __) => RouteNames.analytics,
          ),
          GoRoute(
            path: RouteNames.settings,
            builder: (_, __) => const SettingsPage(),
            routes: [
              GoRoute(
                path: 'business',
                builder: (_, __) => const SettingsSectionPage(SettingsSection.business),
              ),
              // The old "Receipt & Printing" tab is now Receipt Printer
              // (everything else moved into Receipt Layouts).
              GoRoute(
                path: 'receipt',
                redirect: (_, __) => RouteNames.settingsPrinter,
              ),
              GoRoute(
                path: 'printer',
                builder: (_, __) => const PrinterSettingsPage(),
              ),
              GoRoute(
                path: 'tax',
                builder: (_, __) => const SettingsSectionPage(SettingsSection.taxRates),
              ),
              GoRoute(
                path: 'payment-details',
                builder: (_, __) => const Scaffold(
                  body: Padding(
                    padding: EdgeInsets.all(24),
                    child: PaymentDetailsPage(),
                  ),
                ),
              ),
              GoRoute(
                path: 'khata-messages',
                builder: (_, __) => const Scaffold(
                  body: Padding(
                    padding: EdgeInsets.all(24),
                    child: KhataMessagesPage(),
                  ),
                ),
              ),
              GoRoute(
                path: 'tax-prices',
                builder: (_, __) => const Scaffold(
                  body: Padding(
                    padding: EdgeInsets.all(24),
                    child: TaxPricesPage(),
                  ),
                ),
              ),
              GoRoute(
                path: 'quick-add',
                builder: (_, __) => const Scaffold(
                  body: QuickAddSettingsPage(),
                ),
              ),
              GoRoute(
                path: 'security',
                builder: (_, __) => const SettingsSectionPage(SettingsSection.security),
              ),
              GoRoute(
                path: 'pos',
                builder: (_, __) => const SettingsSectionPage(SettingsSection.pos),
              ),
              GoRoute(
                path: 'offline',
                builder: (_, __) => const SettingsSectionPage(SettingsSection.offline),
              ),
              GoRoute(
                path: 'branch-overrides',
                builder: (_, __) => const SettingsSectionPage(SettingsSection.branchOverrides),
              ),
              GoRoute(
                path: 'receipt-layouts',
                builder: (_, __) => const ReceiptLayoutsPage(),
                routes: [
                  GoRoute(
                    path: 'assignments',
                    builder: (_, __) => const ReceiptAssignmentsPage(),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (_, state) => ReceiptLayoutEditorPage(
                      layoutId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'devices',
                builder: (_, __) => const DevicesPage(),
              ),
              GoRoute(
                path: 'subscription',
                builder: (_, __) => const SubscriptionSettingsPage(),
              ),
              GoRoute(
                path: 'change-password',
                builder: (_, __) => const ChangePasswordPage(),
              ),
              GoRoute(
                path: 'roles',
                builder: (_, __) => const RolesListPage(),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (_, __) => const RoleFormPage(),
                  ),
                  GoRoute(
                    path: ':id/edit',
                    builder: (_, state) => RoleFormPage(
                      roleId: state.pathParameters['id'],
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: RouteNames.notifications,
            builder: (_, __) => const NotificationsPage(),
          ),
          GoRoute(
            path: RouteNames.auditLogs,
            builder: (_, __) => const AuditLogsPage(),
          ),
        ],
      ),
    ],
    errorBuilder: (_, state) => Scaffold(
      body: Center(child: Text('Page not found: ${state.uri}')),
    ),
  );

  static GoRouter create() => AppRouter(sl<AuthGuard>()).router;
}

(String, String) _metaForPath(String path) {
  if (path.startsWith(RouteNames.noAccess)) return ('No access', 'Home');
  if (path.startsWith(RouteNames.dashboard)) return ('Dashboard', 'Home / Dashboard');
  if (path.startsWith(RouteNames.pos)) return ('Point of Sale', 'Home / Point of Sale');
  if (path.startsWith(RouteNames.products)) return ('Products', 'Home / Catalog / Products');
  if (path.startsWith(RouteNames.priceLists)) return ('Price Lists', 'Home / Catalog / Price Lists');
  if (path.startsWith(RouteNames.inventory)) return ('Inventory', 'Home / Inventory');
  if (path.startsWith(RouteNames.purchases)) return ('Purchases', 'Home / Inventory / Purchases');
  if (path.startsWith(RouteNames.manufacturing)) {
    if (path.endsWith('/new') && !path.contains('/boms')) {
      return (
        'New Production Order',
        'Home / Inventory / Manufacturing / New'
      );
    }
    if (RegExp(r'^/manufacturing/[^/]+$').hasMatch(path) &&
        !path.startsWith(RouteNames.manufacturingBoms)) {
      return (
        'Production Detail',
        'Home / Inventory / Manufacturing / Detail'
      );
    }
    if (path.contains('/boms/') && path.endsWith('/new')) {
      return ('New BOM', 'Home / Inventory / Manufacturing / BOMs / New');
    }
    if (RegExp(r'^/manufacturing/boms/[^/]+$').hasMatch(path)) {
      return ('Edit BOM', 'Home / Inventory / Manufacturing / BOMs / Edit');
    }
    if (path.startsWith(RouteNames.manufacturingBoms)) {
      return ('BOMs', 'Home / Inventory / Manufacturing / BOMs');
    }
    return ('Manufacturing', 'Home / Inventory / Manufacturing');
  }
  if (path.startsWith(RouteNames.sales)) return ('Sales', 'Home / Sales');
  if (path.startsWith(RouteNames.returns)) {
    if (RegExp(r'^/returns/[^/]+$').hasMatch(path) && path != RouteNames.returns) {
      return ('Return Detail', 'Home / Sales / Returns / Detail');
    }
    return ('Returns', 'Home / Sales / Returns');
  }
  if (path.startsWith(RouteNames.restaurantTables)) {
    return ('Tables', 'Home / Sales / Tables');
  }
  if (path.startsWith(RouteNames.kitchen)) {
    return ('Kitchen', 'Kitchen Display');
  }
  if (path.startsWith(RouteNames.customers)) return ('Customers', 'Home / Sales / Customers');
  if (path.startsWith('${RouteNames.khata}/statement')) {
    return ('Statement', 'Home / Finance / Khata / Statement');
  }
  if (path.startsWith(RouteNames.khata)) return ('Khata', 'Home / Finance / Khata');
  if (path.startsWith(RouteNames.expenses)) return ('Expenses', 'Home / Finance / Expenses');
  if (path.startsWith(RouteNames.accounting)) {
    if (path.endsWith('/new') && !path.contains('/coa')) {
      return ('New Journal Entry', 'Home / Finance / Accounting / New');
    }
    if (RegExp(r'^/accounting/[^/]+/edit$').hasMatch(path)) {
      return ('Edit Journal Entry', 'Home / Finance / Accounting / Edit');
    }
    if (RegExp(r'^/accounting/[^/]+$').hasMatch(path) &&
        !path.startsWith(RouteNames.accountingCoaList)) {
      return ('Journal Entry Detail', 'Home / Finance / Accounting / Detail');
    }
    if (path.contains('/coa/') && path.endsWith('/new')) {
      return ('New Account', 'Home / Finance / Accounting / CoA / New');
    }
    if (RegExp(r'^/accounting/coa/[^/]+$').hasMatch(path)) {
      return ('Account Detail', 'Home / Finance / Accounting / CoA / Edit');
    }
    if (path.startsWith(RouteNames.accountingCoaList)) {
      return ('Chart of Accounts', 'Home / Finance / Accounting / CoA');
    }
    return ('Journal Entries', 'Home / Finance / Accounting');
  }
  if (path.startsWith(RouteNames.suppliers)) return ('Suppliers', 'Home / Finance / Suppliers');
  if (path.startsWith(RouteNames.cashRegister)) return ('Cash Register', 'Home / Finance / Cash Register');
  if (path.startsWith(RouteNames.analytics)) return ('Analytics', 'Home / Reports / Analytics');
  if (path.startsWith(RouteNames.reports)) return ('Reports', 'Home / Reports');
  if (path.startsWith(RouteNames.settings)) {
    if (path.startsWith(RouteNames.settingsPrinter)) {
      return ('Receipt Printer', 'Home / System / Settings / Receipt Printer');
    }
    if (path.startsWith(RouteNames.settingsReceiptLayouts)) {
      return ('Receipt Layouts', 'Home / System / Settings / Receipt Layouts');
    }
    if (path.startsWith(RouteNames.settingsDevices)) {
      return ('Devices', 'Home / System / Settings / Devices');
    }
    if (path.startsWith(RouteNames.settingsSubscription)) {
      return ('Subscription', 'Home / System / Settings / Subscription');
    }
    if (path.startsWith(RouteNames.changePassword)) {
      return ('Change Password', 'Home / System / Settings / Security');
    }
    if (path.startsWith(RouteNames.settingsRoles)) {
      return ('Roles & Permissions', 'Home / System / Settings / Roles');
    }
    for (final g in SettingsCatalog.groups) {
      for (final e in g.entries) {
        if (path.startsWith(e.route)) {
          return (e.title, 'Home / System / Settings / ${e.title}');
        }
      }
    }
    return ('Settings', 'Home / System / Settings');
  }
  if (path.startsWith(RouteNames.staff)) {
    if (path == RouteNames.staffNew) {
      return ('Add Staff', 'Home / System / Staff / New');
    }
    if (path.contains('/edit')) {
      return ('Edit Staff', 'Home / System / Staff / Edit');
    }
    return ('Staff', 'Home / System / Staff');
  }
  if (path.startsWith(RouteNames.notifications)) {
    return ('Notifications', 'Home / System / Notifications');
  }
  if (path.startsWith(RouteNames.auditLogs)) return ('Audit Logs', 'Home / System / Audit Logs');
  if (path.startsWith(RouteNames.syncFlags)) {
    return ('Flagged sales', 'Home / System / Sync / Flagged sales');
  }
  if (path.startsWith(RouteNames.syncFailed)) {
    return ('Sync issues', 'Home / System / Sync issues');
  }
  if (path.startsWith(RouteNames.sync)) return ('Sync', 'Home / System / Sync');
  return (AppBrand.current.appName, 'Home');
}
