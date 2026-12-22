import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/connectivity/connectivity_probe.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/features/dashboard/data/datasources/dashboard_remote_datasource.dart';
import 'package:frantend/features/dashboard/data/models/dashboard_summary_model.dart';
import 'package:frantend/features/dashboard/data/models/khata_summary_model.dart';
import 'package:frantend/features/dashboard/data/models/sales_trend_model.dart';
import 'package:frantend/features/dashboard/domain/entities/dashboard_data.dart';
import 'package:frantend/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:frantend/features/dashboard/domain/usecases/get_dashboard_summary_usecase.dart';
import 'package:frantend/features/inventory/data/expiry_report.dart';
import 'package:frantend/features/khata/domain/khata_events.dart';
import 'package:frantend/features/khata/domain/party_type.dart';
import 'package:frantend/features/reports/data/datasources/reports_remote_datasource.dart';
import 'package:frantend/features/reports/data/models/analytics_report_models.dart';
import 'package:frantend/features/settings/data/models/branch_model.dart';
import 'package:frantend/mobile/features/dashboard/mobile_dashboard_cubit.dart';
import 'package:frantend/mobile/features/dashboard/mobile_dashboard_view.dart';

class _FakeProbe implements ConnectivityProbe {
  _FakeProbe({bool online = true}) : _online = online;

  bool _online;

  @override
  ReachabilityStatus get current =>
      _online ? ReachabilityStatus.online : ReachabilityStatus.offline;

  set online(bool v) => _online = v;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDashboardRepo implements DashboardRepository {
  @override
  Future<DashboardData> getDashboardData({
    String? branchId,
    int trendDays = 7,
  }) async {
    return DashboardData(
      summary: const DashboardSummaryModel(
        todayRevenue: 48500,
        todayTransactions: 24,
        todayProfit: 11200,
        todayAvgOrder: 2021,
        todayExpenses: 1500,
        thisMonthRevenue: 620000,
        thisMonthProfit: 145000,
        revenueVsYesterdayPct: 12.4,
        lowStockAlerts: 5,
        outOfStockCount: 2,
        openShifts: 1,
        pendingCustomerReceivables: 82000,
        pendingSupplierPayables: 34000,
        cashInDrawer: 29400,
      ),
      salesTrend: const [
        SalesTrendPointModel(label: '2026-11-25', revenue: 31000, profit: 7200),
        SalesTrendPointModel(label: '2026-11-26', revenue: 36500, profit: 8400),
        SalesTrendPointModel(label: '2026-11-27', revenue: 33000, profit: 7900),
        SalesTrendPointModel(label: '2026-11-28', revenue: 42000, profit: 9800),
        SalesTrendPointModel(label: '2026-11-29', revenue: 39000, profit: 9100),
        SalesTrendPointModel(label: '2026-11-30', revenue: 43150, profit: 10100),
        SalesTrendPointModel(label: '2026-12-01', revenue: 48500, profit: 11200),
      ],
      paymentBreakdown: const [],
      topProducts: const [
        TopProductModel(name: 'Panadol 500mg', unitsSold: 42, revenue: 12600),
        TopProductModel(name: 'Augmentin 625mg', unitsSold: 18, revenue: 10800),
      ],
      recentTransactions: const [],
      inventoryInsights: const InventoryInsightsModel(
        lowStockCount: 5,
        outOfStockCount: 2,
      ),
      khata: KhataSummaryModel(
        receivable: Decimal.parse('82000'),
        payable: Decimal.parse('34000'),
      ),
    );
  }
}

class _FakeDashboardRemote implements DashboardRemoteDataSource {
  @override
  Future<List<SalesTrendPointModel>> getSalesTrend({
    required DateTime dateFrom,
    required DateTime dateTo,
    String? branchId,
  }) async => const [
    SalesTrendPointModel(label: '2026-11-25', revenue: 31000, profit: 7200),
    SalesTrendPointModel(label: '2026-12-01', revenue: 48500, profit: 11200),
  ];

  @override
  Future<List<TopProductModel>> getTopProducts({
    required DateTime dateFrom,
    required DateTime dateTo,
    int limit = 5,
    String? branchId,
  }) async => const [
    TopProductModel(name: 'Panadol 500mg', unitsSold: 120, revenue: 36000),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeReportsRemote implements ReportsRemoteDataSource {
  _FakeReportsRemote({this.returns = '0', this.net = '273150'});

  final String returns;
  final String net;

  @override
  Future<SalesSummaryModel> getSalesSummary(DateRangeQuery q) async =>
      SalesSummaryModel(
        periodStart: '2026-11-25',
        periodEnd: '2026-12-01',
        totalRevenue: '273150',
        totalCost: '209450',
        grossProfit: '63700',
        grossMarginPct: '23.3',
        totalTransactions: 142,
        avgOrderValue: '1924',
        totalDiscount: '0',
        totalTax: '0',
        totalReturns: returns,
        netRevenue: net,
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrap(
  Widget child, {
  double width = 390,
  double height = 844,
  double textScale = 1.0,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: Size(width, height),
      textScaler: TextScaler.linear(textScale),
    ),
    child: MaterialApp(
      theme: AppMobileTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

MobileDashboardCubit _makeCubit({
  _FakeProbe? probe,
  UserAccess? access,
  ReportsRemoteDataSource? reports,
}) {
  return MobileDashboardCubit(
    getDashboardSummary: GetDashboardSummaryUseCase(_FakeDashboardRepo()),
    dashboardRemote: _FakeDashboardRemote(),
    reportsRemote: reports ?? _FakeReportsRemote(),
    loadExpiryReport: ({required int withinDays, String? branchId}) async =>
        const ExpiryReport(
          asOf: '2026-12-01',
          withinDays: 30,
          expired: [
            ExpiryRow(
              product: 'Amoxil Syrup',
              variation: null,
              sku: 'AMX-1',
              branch: 'Main',
              batchNo: 'B1',
              expiryDate: '2026-11-01',
              daysToExpiry: -30,
              qty: '4',
              costPerUnit: '100',
              value: '400',
            ),
          ],
          nearExpiry: [
            ExpiryRow(
              product: 'Calpol Syrup',
              variation: null,
              sku: 'CAL-1',
              branch: 'Main',
              batchNo: 'B2',
              expiryDate: '2026-12-20',
              daysToExpiry: 19,
              qty: '8',
              costPerUnit: '80',
              value: '640',
            ),
          ],
          totals: ExpiryTotals(),
        ),
    khataEvents: KhataEvents(),
    probe: probe ?? _FakeProbe(),
    initialAccess: access ?? const UserAccess(role: 'owner'),
    clock: () => DateTime(2026, 12, 1, 14, 15),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Owner Dashboard renders KPIs, Khata taps, range switch, and offline as-of', (
    tester,
  ) async {
    final probe = _FakeProbe(online: true);
    final cubit = _makeCubit(probe: probe);
    await cubit.load();

    PartyType? openedKhata;
    await tester.pumpWidget(
      _wrap(
        MobileDashboardView(
          cubit: cubit,
          access: const UserAccess(role: 'owner'),
          autoLoad: false,
          branches: const [
            BranchModel(
              id: 'b1',
              businessId: 'biz1',
              name: 'Main Branch',
              isDefault: true,
            ),
            BranchModel(id: 'b2', businessId: 'biz1', name: 'Gulberg'),
          ],
          canSwitchBranch: true,
          onOpenKhata: (type) => openedKhata = type,
          onNewSale: () {},
          onViewSales: () {},
          onOpenSyncCenter: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("Today's gross sales"), findsOneWidget);
    expect(find.text('Rs. 48,500'), findsOneWidget);
    expect(find.text('Expenses today Rs. 1,500'), findsOneWidget);
    expect(find.text('Cash in hand'), findsOneWidget);
    expect(find.text('Gross profit'), findsOneWidget);
    expect(find.text('To receive'), findsOneWidget);
    expect(find.text('To pay'), findsOneWidget);
    expect(find.text('Sales trend'), findsOneWidget);

    await tester.tap(find.text('To pay'));
    await tester.pump();
    expect(openedKhata, PartyType.supplier);

    await tester.tap(find.text('To receive'));
    await tester.pump();
    expect(openedKhata, PartyType.customer);

    // Switch to Week range while at top
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(find.text('Gross sales · week'), findsOneWidget);
    expect(find.text('Rs. 273,150'), findsOneWidget);

    // Offline preserves cached data + shows "as of" banner
    probe.online = false;
    await cubit.load();
    await tester.pumpAndSettle();
    expect(find.textContaining('Offline · Showing last saved data as of 14:15'), findsOneWidget);

    // Scroll down to verify Top products & Stock/expiry alerts
    final verticalScroll = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Top products'),
      250,
      scrollable: verticalScroll,
    );
    expect(find.text('Top products'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Stock & expiry alerts'),
      250,
      scrollable: verticalScroll,
    );
    expect(find.text('Stock & expiry alerts'), findsOneWidget);

    await cubit.close();
  });

  testWidgets('Dashboard hides profit and inventory alerts without permissions', (
    tester,
  ) async {
    const limitedAccess = UserAccess(
      role: 'manager',
      permissionKeys: [Perm.reportsView, Perm.salesView],
    );
    final cubit = _makeCubit(access: limitedAccess);
    await cubit.load();

    await tester.pumpWidget(
      _wrap(
        MobileDashboardView(
          cubit: cubit,
          access: limitedAccess,
          autoLoad: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("Today's gross sales"), findsOneWidget);
    expect(find.text('Gross profit'), findsNothing);
    expect(find.textContaining('Expenses today'), findsNothing);
    expect(find.text('Stock & expiry alerts'), findsNothing);
    expect(find.text('To receive'), findsNothing);

    await cubit.close();
  });

  test('sales, profit and margin share the gross basis when there are returns',
      () async {
    final cubit = _makeCubit(
      reports: _FakeReportsRemote(returns: '10000', net: '263150'),
    );
    addTearDown(cubit.close);
    await cubit.setRange(MobileDashboardRange.week);

    expect(cubit.state.headlineRevenue, 273150);
    expect(cubit.state.headlineProfit, 63700);
    expect(cubit.state.headlineMarginPct, 23.3);
    expect(cubit.state.periodReturns, 10000);
    expect(cubit.state.periodNetRevenue, 263150);
  });

  testWidgets('Dashboard has zero RenderFlex overflow at 355..412dp x 1.0/1.3x', (
    tester,
  ) async {
    final cubit = _makeCubit();
    await cubit.load();

    for (final width in [355.0, 360.0, 390.0, 412.0]) {
      for (final scale in [1.0, 1.3]) {
        await tester.pumpWidget(
          _wrap(
            MobileDashboardView(
              key: ValueKey('dash-$width-$scale'),
              cubit: cubit,
              access: const UserAccess(role: 'owner'),
              autoLoad: false,
              onOpenKhata: (_) {},
              onNewSale: () {},
              onViewSales: () {},
              onOpenSyncCenter: () {},
            ),
            width: width,
            textScale: scale,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    }

    await cubit.close();
  });
}
