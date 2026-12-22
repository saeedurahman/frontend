import 'dart:async';

import 'package:frantend/core/data_changes/data_change_bus.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/connectivity/connectivity_probe.dart';
import 'package:frantend/core/error/user_error_message.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/features/dashboard/data/datasources/dashboard_remote_datasource.dart';
import 'package:frantend/features/dashboard/data/models/dashboard_summary_model.dart';
import 'package:frantend/features/dashboard/data/models/sales_trend_model.dart';
import 'package:frantend/features/dashboard/domain/entities/dashboard_data.dart';
import 'package:frantend/features/dashboard/domain/usecases/get_dashboard_summary_usecase.dart';
import 'package:frantend/features/inventory/data/expiry_report.dart';
import 'package:frantend/features/khata/domain/khata_events.dart';
import 'package:frantend/features/reports/data/datasources/reports_remote_datasource.dart';
import 'package:frantend/features/reports/data/models/analytics_report_models.dart';

enum MobileDashboardRange { today, week, month, custom }

class MobileDashboardState {
  const MobileDashboardState({
    this.range = MobileDashboardRange.today,
    this.customFrom,
    this.customTo,
    this.branchId,
    this.loading = false,
    this.data,
    this.periodSummary,
    this.periodTrend,
    this.periodTopProducts,
    this.expiryReport,
    this.isOffline = false,
    this.asOf,
    this.error,
  });

  final MobileDashboardRange range;
  final DateTime? customFrom;
  final DateTime? customTo;
  final String? branchId;
  final bool loading;
  final DashboardData? data;
  final SalesSummaryModel? periodSummary;
  final List<SalesTrendPointModel>? periodTrend;
  final List<TopProductModel>? periodTopProducts;
  final ExpiryReport? expiryReport;
  final bool isOffline;
  final DateTime? asOf;
  final String? error;

  List<SalesTrendPointModel> get effectiveTrend =>
      periodTrend ?? data?.salesTrend ?? const [];

  List<TopProductModel> get effectiveTopProducts =>
      periodTopProducts ?? data?.topProducts ?? const [];

  // Every headline figure is on the GROSS basis (before returns), so sales,
  // profit and margin always describe the same money. Returns are shown on
  // their own line (see [periodReturns]).
  double get headlineRevenue {
    if (range == MobileDashboardRange.today || periodSummary == null) {
      return data?.summary.todayRevenue ?? 0;
    }
    return double.tryParse(periodSummary!.totalRevenue) ?? 0;
  }

  /// Returns inside the chosen period (zero for Today: the dashboard
  /// endpoint does not report them).
  double get periodReturns => range == MobileDashboardRange.today
      ? 0
      : double.tryParse(periodSummary?.totalReturns ?? '') ?? 0;

  double get periodNetRevenue =>
      double.tryParse(periodSummary?.netRevenue ?? '') ?? 0;

  double get headlineProfit {
    if (range == MobileDashboardRange.today || periodSummary == null) {
      return data?.summary.todayProfit ?? 0;
    }
    return double.tryParse(periodSummary!.grossProfit) ?? 0;
  }

  double get headlineMarginPct {
    if (range == MobileDashboardRange.today || periodSummary == null) {
      final rev = data?.summary.todayRevenue ?? 0;
      if (rev <= 0) return 0;
      return ((data?.summary.todayProfit ?? 0) / rev) * 100;
    }
    return double.tryParse(periodSummary!.grossMarginPct) ?? 0;
  }

  int get headlineTransactions {
    if (range == MobileDashboardRange.today || periodSummary == null) {
      return data?.summary.todayTransactions ?? 0;
    }
    return periodSummary!.totalTransactions;
  }

  double get headlineAvgOrder {
    if (range == MobileDashboardRange.today || periodSummary == null) {
      return data?.summary.todayAvgOrder ?? 0;
    }
    return double.tryParse(periodSummary!.avgOrderValue) ?? 0;
  }

  MobileDashboardState copyWith({
    MobileDashboardRange? range,
    DateTime? customFrom,
    DateTime? customTo,
    String? branchId,
    bool clearBranch = false,
    bool? loading,
    DashboardData? data,
    SalesSummaryModel? periodSummary,
    bool clearPeriodSummary = false,
    List<SalesTrendPointModel>? periodTrend,
    bool clearPeriodTrend = false,
    List<TopProductModel>? periodTopProducts,
    bool clearPeriodTopProducts = false,
    ExpiryReport? expiryReport,
    bool? isOffline,
    DateTime? asOf,
    String? error,
    bool clearError = false,
  }) => MobileDashboardState(
    range: range ?? this.range,
    customFrom: customFrom ?? this.customFrom,
    customTo: customTo ?? this.customTo,
    branchId: clearBranch ? null : (branchId ?? this.branchId),
    loading: loading ?? this.loading,
    data: data ?? this.data,
    periodSummary: clearPeriodSummary
        ? null
        : (periodSummary ?? this.periodSummary),
    periodTrend: clearPeriodTrend ? null : (periodTrend ?? this.periodTrend),
    periodTopProducts: clearPeriodTopProducts
        ? null
        : (periodTopProducts ?? this.periodTopProducts),
    expiryReport: expiryReport ?? this.expiryReport,
    isOffline: isOffline ?? this.isOffline,
    asOf: asOf ?? this.asOf,
    error: clearError ? null : (error ?? this.error),
  );
}

class MobileDashboardCubit extends Cubit<MobileDashboardState> {
  MobileDashboardCubit({
    required GetDashboardSummaryUseCase getDashboardSummary,
    required DashboardRemoteDataSource dashboardRemote,
    required ReportsRemoteDataSource reportsRemote,
    required ExpiryReportLoader loadExpiryReport,
    required KhataEvents khataEvents,
    ConnectivityProbe? probe,
    UserAccess? initialAccess,
    String? initialBranchId,
    DateTime Function()? clock,
    DataChangeBus? dataChanges,
  }) : _getDashboardSummary = getDashboardSummary,
       _dashboardRemote = dashboardRemote,
       _reportsRemote = reportsRemote,
       _loadExpiryReport = loadExpiryReport,
       _khataEvents = khataEvents,
       _probe = probe,
       _access = initialAccess ?? UserAccess.none,
       _clock = clock ?? DateTime.now,
       super(MobileDashboardState(branchId: initialBranchId)) {
    _khataSub = _khataEvents.changes.listen((_) {
      if (!isClosed && state.data != null) {
        unawaited(load(keepCacheOnFailure: true));
      }
    });
    // Sales and money movements reaching this device (made here, or pulled):
    // the figures are re-read once things settle, without a spinner.
    _dataSub = (dataChanges ?? DataChangeBus.instance).changes
        .where((c) => c.topics.any(_figureTopics.contains))
        .listen((_) {
      if (isClosed || state.data == null) return;
      _quietTimer?.cancel();
      _quietTimer = Timer(const Duration(seconds: 2), () {
        if (!isClosed && !state.loading) unawaited(load(quiet: true));
      });
    });
  }

  static const _figureTopics = {
    DataTopic.sales,
    DataTopic.returns,
    DataTopic.customerLedger,
    DataTopic.supplierLedger,
    DataTopic.expenses,
    DataTopic.shifts,
    DataTopic.cashMovements,
  };
  StreamSubscription<DataChange>? _dataSub;
  Timer? _quietTimer;

  final GetDashboardSummaryUseCase _getDashboardSummary;
  final DashboardRemoteDataSource _dashboardRemote;
  final ReportsRemoteDataSource _reportsRemote;
  final ExpiryReportLoader _loadExpiryReport;
  final KhataEvents _khataEvents;
  final ConnectivityProbe? _probe;
  final DateTime Function() _clock;
  UserAccess _access;
  StreamSubscription<void>? _khataSub;

  void updateAccess(UserAccess access) {
    _access = access;
  }

  Future<void> setRange(
    MobileDashboardRange range, {
    DateTime? customFrom,
    DateTime? customTo,
  }) {
    emit(
      state.copyWith(
        range: range,
        customFrom: customFrom ?? state.customFrom,
        customTo: customTo ?? state.customTo,
      ),
    );
    return load(keepCacheOnFailure: true);
  }

  /// The top bar's branch changed: re-read for it, or only remember it when
  /// nothing has been read yet.
  Future<void> followBranch(String branchId) {
    if (branchId == state.branchId) return Future.value();
    if (state.data == null && !state.loading && state.error == null) {
      emit(state.copyWith(branchId: branchId));
      return Future.value();
    }
    return setBranch(branchId);
  }

  Future<void> setBranch(String? branchId) {
    emit(
      state.copyWith(
        branchId: branchId,
        clearBranch: branchId == null,
      ),
    );
    return load(keepCacheOnFailure: true);
  }

  (DateTime, DateTime) _resolveRangeDates(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return switch (state.range) {
      MobileDashboardRange.today => (today, today),
      MobileDashboardRange.week => (
        today.subtract(const Duration(days: 6)),
        today,
      ),
      MobileDashboardRange.month => (DateTime(now.year, now.month, 1), today),
      MobileDashboardRange.custom => (
        state.customFrom ?? today.subtract(const Duration(days: 6)),
        state.customTo ?? today,
      ),
    };
  }

  /// [quiet]: a background re-read; the figures on screen stay and no
  /// spinner shows.
  Future<void> load({bool keepCacheOnFailure = true, bool quiet = false}) async {
    if (!quiet) emit(state.copyWith(loading: true, clearError: true));
    final online = (_probe?.current ?? ReachabilityStatus.online) !=
        ReachabilityStatus.offline;
    if (!online && quiet) return;
    if (!online) {
      emit(
        state.copyWith(
          loading: false,
          isOffline: true,
          error: state.data == null
              ? 'Offline · Connect to the internet to load your dashboard.'
              : null,
        ),
      );
      return;
    }

    try {
      final now = _clock();
      final (from, to) = _resolveRangeDates(now);
      final trendDays = (to.difference(from).inDays + 1).clamp(1, 90);

      final dashFuture = _getDashboardSummary(
        branchId: state.branchId,
        trendDays: state.range == MobileDashboardRange.today ? 7 : trendDays,
      );

      final expiryFuture = _access.can(Perm.inventoryView)
          ? _safeLoadExpiry(state.branchId)
          : Future<ExpiryReport?>.value(null);

      SalesSummaryModel? periodSummary;
      List<SalesTrendPointModel>? periodTrend;
      List<TopProductModel>? periodTopProducts;

      if (state.range != MobileDashboardRange.today) {
        final rangeResults = await Future.wait<dynamic>([
          dashFuture,
          expiryFuture,
          _reportsRemote.getSalesSummary((
            dateFrom: from,
            dateTo: to,
            branchId: state.branchId,
          )),
          _dashboardRemote.getSalesTrend(
            dateFrom: from,
            dateTo: to,
            branchId: state.branchId,
          ),
          _dashboardRemote.getTopProducts(
            dateFrom: from,
            dateTo: to,
            limit: 5,
            branchId: state.branchId,
          ),
        ]);
        if (isClosed) return;
        final dash = rangeResults[0] as DashboardData;
        final expiry = rangeResults[1] as ExpiryReport?;
        periodSummary = rangeResults[2] as SalesSummaryModel;
        periodTrend = rangeResults[3] as List<SalesTrendPointModel>;
        periodTopProducts = rangeResults[4] as List<TopProductModel>;
        emit(
          state.copyWith(
            loading: false,
            data: dash,
            expiryReport: expiry,
            periodSummary: periodSummary,
            periodTrend: periodTrend,
            periodTopProducts: periodTopProducts,
            isOffline: false,
            asOf: now,
            clearError: true,
          ),
        );
        return;
      }

      final results = await Future.wait<dynamic>([dashFuture, expiryFuture]);
      if (isClosed) return;
      emit(
        state.copyWith(
          loading: false,
          data: results[0] as DashboardData,
          expiryReport: results[1] as ExpiryReport?,
          clearPeriodSummary: true,
          clearPeriodTrend: true,
          clearPeriodTopProducts: true,
          isOffline: false,
          asOf: now,
          clearError: true,
        ),
      );
    } catch (e) {
      if (isClosed) return;
      // A background re-read that fails leaves the figures as they are.
      if (quiet && state.data != null) return;
      final msg = UserErrorMessage.from(e);
      final offline = _probe?.current == ReachabilityStatus.offline;
      if (keepCacheOnFailure && state.data != null) {
        emit(
          state.copyWith(
            loading: false,
            isOffline: offline,
            error: msg,
          ),
        );
      } else {
        emit(
          state.copyWith(
            loading: false,
            isOffline: offline,
            error: msg,
          ),
        );
      }
    }
  }

  Future<ExpiryReport?> _safeLoadExpiry(String? branchId) async {
    try {
      return await _loadExpiryReport(withinDays: 30, branchId: branchId);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> close() {
    _khataSub?.cancel();
    _dataSub?.cancel();
    _quietTimer?.cancel();
    return super.close();
  }
}
