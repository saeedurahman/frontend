import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/dashboard/data/models/dashboard_summary_model.dart';
import 'package:frantend/features/inventory/data/expiry_report.dart';
import 'package:frantend/features/khata/domain/party_type.dart';
import 'package:frantend/features/settings/data/models/branch_model.dart';
import 'package:frantend/mobile/features/dashboard/mobile_dashboard_cubit.dart';
import 'package:frantend/mobile/features/dashboard/mobile_sales_trend_chart.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// M4-S1 permission-gated mobile Dashboard view.
class MobileDashboardView extends StatefulWidget {
  const MobileDashboardView({
    super.key,
    required this.cubit,
    required this.access,
    this.autoLoad = true,
    this.branches = const [],
    this.canSwitchBranch = false,
    this.onOpenKhata,
    this.onNewSale,
    this.onViewSales,
    this.onOpenSyncCenter,
    this.onSelectBranch,
  });

  final MobileDashboardCubit cubit;
  final UserAccess access;
  final bool autoLoad;
  final List<BranchModel> branches;
  final bool canSwitchBranch;
  final void Function(PartyType type)? onOpenKhata;
  final VoidCallback? onNewSale;
  final VoidCallback? onViewSales;
  final VoidCallback? onOpenSyncCenter;
  final void Function(String? branchId)? onSelectBranch;

  @override
  State<MobileDashboardView> createState() => _MobileDashboardViewState();
}

class _MobileDashboardViewState extends State<MobileDashboardView> {
  @override
  void initState() {
    super.initState();
    widget.cubit.updateAccess(widget.access);
    if (widget.autoLoad &&
        widget.cubit.state.data == null &&
        widget.cubit.state.error == null &&
        !widget.cubit.state.loading) {
      widget.cubit.load();
    }
  }

  @override
  void didUpdateWidget(covariant MobileDashboardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.access != widget.access) {
      widget.cubit.updateAccess(widget.access);
    }
  }

  Future<void> _pickCustomRange(MobileDashboardState state) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
      initialDateRange: DateTimeRange(
        start: state.customFrom ?? now.subtract(const Duration(days: 6)),
        end: state.customTo ?? now,
      ),
    );
    if (picked != null && mounted) {
      await widget.cubit.setRange(
        MobileDashboardRange.custom,
        customFrom: picked.start,
        customTo: picked.end,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MobileDashboardCubit, MobileDashboardState>(
      bloc: widget.cubit,
      builder: (context, state) {
        return RefreshIndicator(
          color: AppDesignColors.primary,
          onRefresh: () => widget.cubit.load(keepCacheOnFailure: true),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppDesignSpacing.screenHorizontal,
                    AppDesignSpacing.sm,
                    AppDesignSpacing.screenHorizontal,
                    AppDesignSpacing.xs,
                  ),
                  child: _HeaderRow(state: state),
                ),
              ),
              SliverToBoxAdapter(
                child: _FilterChipsBar(
                  state: state,
                  branches: widget.branches,
                  canSwitchBranch: widget.canSwitchBranch,
                  onSelectRange: (range) {
                    if (range == MobileDashboardRange.custom) {
                      _pickCustomRange(state);
                    } else {
                      widget.cubit.setRange(range);
                    }
                  },
                  onSelectBranch: (branchId) {
                    widget.onSelectBranch?.call(branchId);
                    widget.cubit.setBranch(branchId);
                  },
                ),
              ),
              ..._buildBodySlivers(context, state),
              const SliverToBoxAdapter(
                child: SizedBox(height: AppDesignSpacing.xl),
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildBodySlivers(
    BuildContext context,
    MobileDashboardState state,
  ) {
    if (state.loading && state.data == null) {
      return const [SliverToBoxAdapter(child: _DashboardSkeleton())];
    }

    if (state.data == null) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
            child: AppEmptyState(
              illustration: state.isOffline
                  ? AppIllustrations.emptyLedger
                  : AppIllustrations.emptyCatalog,
              message:
                  state.error ?? 'No dashboard data available right now.',
              actionLabel: 'Retry',
              onAction: () => widget.cubit.load(keepCacheOnFailure: true),
            ),
          ),
        ),
      ];
    }

    final data = state.data!;
    final summary = data.summary;
    final showProfit = widget.access.can(Perm.reportsFinancial);
    final showCashInHand = widget.access.canAny(const [
      Perm.shiftsView,
      Perm.reportsFinancial,
    ]);
    final showKhata = widget.access.can(Perm.khataView);
    final showInventory = widget.access.can(Perm.inventoryView);

    final showExpenses = widget.access.canAny(const [
      Perm.expensesView,
      Perm.reportsFinancial,
    ]);

    return [
      if (state.isOffline && state.asOf != null)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDesignSpacing.screenHorizontal,
              AppDesignSpacing.xs,
              AppDesignSpacing.screenHorizontal,
              0,
            ),
            child: _OfflineAsOfBanner(asOf: state.asOf!),
          ),
        ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppDesignSpacing.screenHorizontal,
            AppDesignSpacing.sm,
            AppDesignSpacing.screenHorizontal,
            0,
          ),
          child: _HeroSalesCard(
            state: state,
            summary: summary,
            showExpenses: showExpenses,
          ),
        ),
      ),
      if (showCashInHand || showProfit)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDesignSpacing.screenHorizontal,
              AppDesignSpacing.sm,
              AppDesignSpacing.screenHorizontal,
              0,
            ),
            child: _CashAndProfitRow(
              showCashInHand: showCashInHand,
              showProfit: showProfit,
              cashInHand: summary.cashInDrawer,
              openShifts: summary.openShifts,
              profit: state.headlineProfit,
              marginPct: state.headlineMarginPct,
            ),
          ),
        ),
      if (showKhata)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDesignSpacing.screenHorizontal,
              AppDesignSpacing.sm,
              AppDesignSpacing.screenHorizontal,
              0,
            ),
            child: _KhataCardsRow(
              receivable: summary.pendingCustomerReceivables,
              payable: summary.pendingSupplierPayables,
              onOpenKhata: widget.onOpenKhata,
            ),
          ),
        ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: AppDesignSpacing.sm),
          child: _QuickActionsRow(
            access: widget.access,
            onNewSale: widget.onNewSale,
            onOpenKhata: widget.onOpenKhata,
            onViewSales: widget.onViewSales,
            onOpenSyncCenter: widget.onOpenSyncCenter,
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppDesignSpacing.screenHorizontal,
            AppDesignSpacing.md,
            AppDesignSpacing.screenHorizontal,
            0,
          ),
          child: _SectionCard(
            title: 'Sales trend',
            subtitle: _rangeLabel(state),
            child: MobileSalesTrendChart(
              points: state.effectiveTrend,
              showProfit: showProfit,
            ),
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppDesignSpacing.screenHorizontal,
            AppDesignSpacing.sm,
            AppDesignSpacing.screenHorizontal,
            0,
          ),
          child: _TopProductsCard(products: state.effectiveTopProducts),
        ),
      ),
      if (showInventory)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDesignSpacing.screenHorizontal,
              AppDesignSpacing.sm,
              AppDesignSpacing.screenHorizontal,
              0,
            ),
            child: _InventoryAlertsCard(
              insights: data.inventoryInsights,
              outOfStockCount: summary.outOfStockCount,
              expiry: state.expiryReport,
            ),
          ),
        ),
    ];
  }

  String _rangeLabel(MobileDashboardState state) {
    return switch (state.range) {
      MobileDashboardRange.today => 'Last 7 days',
      MobileDashboardRange.week => 'This week',
      MobileDashboardRange.month => 'This month',
      MobileDashboardRange.custom => _formatRange(
        state.customFrom,
        state.customTo,
      ),
    };
  }

  String _formatRange(DateTime? from, DateTime? to) {
    if (from == null || to == null) return 'Custom';
    return '${from.day}/${from.month} – ${to.day}/${to.month}';
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({required this.state});

  final MobileDashboardState state;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text('Dashboard', style: AppDesignTypography.headlineMd),
        ),
        if (state.loading && state.data != null)
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
      ],
    );
  }
}

class _FilterChipsBar extends StatelessWidget {
  const _FilterChipsBar({
    required this.state,
    required this.branches,
    required this.canSwitchBranch,
    required this.onSelectRange,
    required this.onSelectBranch,
  });

  final MobileDashboardState state;
  final List<BranchModel> branches;
  final bool canSwitchBranch;
  final ValueChanged<MobileDashboardRange> onSelectRange;
  final ValueChanged<String?> onSelectBranch;

  @override
  Widget build(BuildContext context) {
    final branchLabel = _currentBranchLabel();
    return AppHorizontalFade(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: AppDesignSpacing.screenHorizontal,
          vertical: AppDesignSpacing.xs,
        ),
        child: Row(
          children: [
            if (canSwitchBranch && branches.length > 1) ...[
              _FilterChipPill(
                label: branchLabel,
                selected: state.branchId != null,
                icon: AppIcons.branch,
                onTap: () => _openBranchMenu(context),
              ),
              const SizedBox(width: AppDesignSpacing.xs),
            ],
            _FilterChipPill(
              label: 'Today',
              selected: state.range == MobileDashboardRange.today,
              onTap: () => onSelectRange(MobileDashboardRange.today),
            ),
            const SizedBox(width: AppDesignSpacing.xs),
            _FilterChipPill(
              label: 'Week',
              selected: state.range == MobileDashboardRange.week,
              onTap: () => onSelectRange(MobileDashboardRange.week),
            ),
            const SizedBox(width: AppDesignSpacing.xs),
            _FilterChipPill(
              label: 'Month',
              selected: state.range == MobileDashboardRange.month,
              onTap: () => onSelectRange(MobileDashboardRange.month),
            ),
            const SizedBox(width: AppDesignSpacing.xs),
            _FilterChipPill(
              label: state.range == MobileDashboardRange.custom &&
                      state.customFrom != null &&
                      state.customTo != null
                  ? '${state.customFrom!.day}/${state.customFrom!.month}–${state.customTo!.day}/${state.customTo!.month}'
                  : 'Custom',
              selected: state.range == MobileDashboardRange.custom,
              icon: AppIcons.calendar,
              onTap: () => onSelectRange(MobileDashboardRange.custom),
            ),
          ],
        ),
      ),
    );
  }

  String _currentBranchLabel() {
    if (state.branchId == null) return 'All branches';
    for (final b in branches) {
      if (b.id == state.branchId) return b.name;
    }
    return 'Branch';
  }

  Future<void> _openBranchMenu(BuildContext context) async {
    final chosen = await showModalBottomSheet<String?>(
      context: context,
      backgroundColor: AppDesignColors.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppDesignRadii.sheet),
        ),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Filter by branch', style: AppDesignTypography.titleMd),
              const SizedBox(height: AppDesignSpacing.sm),
              ListTile(
                title: const Text('All branches'),
                trailing: state.branchId == null
                    ? const AppIcon(
                        AppIcons.check,
                        size: 18,
                        color: AppDesignColors.primary,
                      )
                    : null,
                onTap: () => Navigator.of(ctx).pop('__ALL__'),
              ),
              for (final b in branches)
                ListTile(
                  title: Text(b.name),
                  trailing: state.branchId == b.id
                      ? const AppIcon(
                          AppIcons.check,
                          size: 18,
                          color: AppDesignColors.primary,
                        )
                      : null,
                  onTap: () => Navigator.of(ctx).pop(b.id),
                ),
            ],
          ),
        ),
      ),
    );
    if (chosen == null) return;
    onSelectBranch(chosen == '__ALL__' ? null : chosen);
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final AppIcons? icon;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppDesignColors.primaryTint : AppDesignColors.surfaceCard,
      borderRadius: BorderRadius.circular(AppDesignRadii.pill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDesignRadii.pill),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(
            horizontal: AppDesignSpacing.md,
            vertical: AppDesignSpacing.xs,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppDesignRadii.pill),
            border: Border.all(
              color: selected
                  ? AppDesignColors.primary
                  : AppDesignColors.borderSubtle,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                AppIcon(
                  icon!,
                  size: 14,
                  color: selected
                      ? AppDesignColors.primary
                      : AppDesignColors.textSecondary,
                ),
                const SizedBox(width: AppDesignSpacing.xs),
              ],
              Text(
                label,
                style: AppDesignTypography.labelMd.copyWith(
                  color: selected
                      ? AppDesignColors.primary
                      : AppDesignColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OfflineAsOfBanner extends StatelessWidget {
  const _OfflineAsOfBanner({required this.asOf});

  final DateTime asOf;

  @override
  Widget build(BuildContext context) {
    final hh = asOf.hour.toString().padLeft(2, '0');
    final mm = asOf.minute.toString().padLeft(2, '0');
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDesignSpacing.md,
        vertical: AppDesignSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppDesignColors.warningTint,
        borderRadius: BorderRadius.circular(AppDesignRadii.input),
        border: Border.all(
          color: AppDesignColors.warningBorder,
        ),
      ),
      child: Row(
        children: [
          const AppIcon(
            AppIcons.offline,
            size: 16,
            color: AppDesignColors.warning,
          ),
          const SizedBox(width: AppDesignSpacing.sm),
          Expanded(
            child: Text(
              'Offline · Showing last saved data as of $hh:$mm',
              style: AppDesignTypography.bodySm.copyWith(
                color: AppDesignColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroSalesCard extends StatelessWidget {
  const _HeroSalesCard({
    required this.state,
    required this.summary,
    required this.showExpenses,
  });

  final MobileDashboardState state;
  final DashboardSummaryModel summary;
  final bool showExpenses;

  @override
  Widget build(BuildContext context) {
    final title = switch (state.range) {
      MobileDashboardRange.today => "Today's gross sales",
      MobileDashboardRange.week => 'Gross sales · week',
      MobileDashboardRange.month => 'Gross sales · month',
      MobileDashboardRange.custom => 'Gross sales · period',
    };
    final returns = state.periodReturns;
    final secondary = AppDesignTypography.bodySm.tnum.copyWith(
      color: AppDesignColors.textSecondary,
    );
    final pct = summary.revenueVsYesterdayPct;
    final positive = pct >= 0;
    return Container(
      padding: const EdgeInsets.all(AppDesignSpacing.md),
      decoration: BoxDecoration(
        color: AppDesignColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppDesignRadii.card),
        border: Border.all(color: AppDesignColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: AppDesignTypography.labelMd.copyWith(
                    color: AppDesignColors.textSecondary,
                  ),
                ),
              ),
              if (state.range == MobileDashboardRange.today)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDesignSpacing.sm,
                    vertical: AppDesignSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: positive
                        ? AppDesignColors.jamaTint
                        : AppDesignColors.udhaarTint,
                    borderRadius: BorderRadius.circular(AppDesignRadii.pill),
                  ),
                  child: Text(
                    '${positive ? '+' : ''}${pct.toStringAsFixed(1)}% vs yesterday',
                    style: AppDesignTypography.labelSm.tnum.copyWith(
                      color: positive
                          ? AppDesignColors.jama
                          : AppDesignColors.udhaar,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppDesignSpacing.xs),
          Text(
            formatPKR(state.headlineRevenue, hideZeroDecimals: true),
            style: AppDesignTypography.currencyDisplay.copyWith(
              color: AppDesignColors.primary,
            ),
          ),
          const SizedBox(height: AppDesignSpacing.xs),
          Text(
            '${state.headlineTransactions} sales · Avg ${formatPKR(state.headlineAvgOrder, hideZeroDecimals: true)}',
            style: secondary,
          ),
          if (returns > 0) ...[
            const SizedBox(height: AppDesignSpacing.xs),
            Text(
              'Returns ${formatPKR(returns, hideZeroDecimals: true)} · Net sales ${formatPKR(state.periodNetRevenue, hideZeroDecimals: true)}',
              style: secondary,
            ),
          ],
          if (showExpenses && state.range == MobileDashboardRange.today) ...[
            const SizedBox(height: AppDesignSpacing.xs),
            Text(
              'Expenses today ${formatPKR(summary.todayExpenses, hideZeroDecimals: true)}',
              style: secondary,
            ),
          ],
        ],
      ),
    );
  }
}

class _CashAndProfitRow extends StatelessWidget {
  const _CashAndProfitRow({
    required this.showCashInHand,
    required this.showProfit,
    required this.cashInHand,
    required this.openShifts,
    required this.profit,
    required this.marginPct,
  });

  final bool showCashInHand;
  final bool showProfit;
  final double cashInHand;
  final int openShifts;
  final double profit;
  final double marginPct;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showCashInHand)
          Expanded(
            child: _MetricTileCard(
              icon: AppIcons.payCash,
              iconColor: AppDesignColors.info,
              title: 'Cash in hand',
              value: formatPKR(cashInHand, hideZeroDecimals: true),
              subtitle: switch (openShifts) {
                0 => 'No open shift',
                1 => '1 shift open',
                _ => '$openShifts shifts open',
              },
            ),
          ),
        if (showCashInHand && showProfit)
          const SizedBox(width: AppDesignSpacing.sm),
        if (showProfit)
          Expanded(
            child: _MetricTileCard(
              icon: AppIcons.navDashboard,
              iconColor: AppDesignColors.primary,
              title: 'Gross profit',
              value: formatPKR(profit, hideZeroDecimals: true),
              subtitle: 'Margin ${marginPct.toStringAsFixed(1)}%',
            ),
          ),
      ],
    );
  }
}

class _MetricTileCard extends StatelessWidget {
  const _MetricTileCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.value,
    required this.subtitle,
  });

  final AppIcons icon;
  final Color iconColor;
  final String title;
  final String value;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppDesignSpacing.md),
      decoration: BoxDecoration(
        color: AppDesignColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppDesignRadii.card),
        border: Border.all(color: AppDesignColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIcon(icon, size: 16, color: iconColor),
              const SizedBox(width: AppDesignSpacing.xs),
              Expanded(
                // Shrinks a little at large text instead of cutting the name
                // of the figure ("Cash in ha…"); both tiles keep one height.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    style: AppDesignTypography.labelMd.copyWith(
                      color: AppDesignColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppDesignSpacing.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AppDesignTypography.currencyRow,
            ),
          ),
          const SizedBox(height: AppDesignSpacing.xs),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppDesignTypography.labelSm.copyWith(
              color: AppDesignColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _KhataCardsRow extends StatelessWidget {
  const _KhataCardsRow({
    required this.receivable,
    required this.payable,
    this.onOpenKhata,
  });

  final double receivable;
  final double payable;
  final void Function(PartyType type)? onOpenKhata;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _KhataTapCard(
            label: 'To receive',
            amount: receivable,
            accent: AppDesignColors.jama,
            tint: AppDesignColors.jamaTint,
            onTap: onOpenKhata == null
                ? null
                : () => onOpenKhata!(PartyType.customer),
          ),
        ),
        const SizedBox(width: AppDesignSpacing.sm),
        Expanded(
          child: _KhataTapCard(
            label: 'To pay',
            amount: payable,
            accent: AppDesignColors.udhaar,
            tint: AppDesignColors.udhaarTint,
            onTap: onOpenKhata == null
                ? null
                : () => onOpenKhata!(PartyType.supplier),
          ),
        ),
      ],
    );
  }
}

class _KhataTapCard extends StatelessWidget {
  const _KhataTapCard({
    required this.label,
    required this.amount,
    required this.accent,
    required this.tint,
    this.onTap,
  });

  final String label;
  final double amount;
  final Color accent;
  final Color tint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppDesignColors.surfaceCard,
      borderRadius: BorderRadius.circular(AppDesignRadii.card),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDesignRadii.card),
        child: Container(
          padding: const EdgeInsets.all(AppDesignSpacing.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppDesignRadii.card),
            border: Border.all(color: AppDesignColors.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDesignSpacing.sm,
                      vertical: AppDesignSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: tint,
                      borderRadius: BorderRadius.circular(AppDesignRadii.sm),
                    ),
                    child: Text(
                      label,
                      style: AppDesignTypography.labelSm.copyWith(color: accent),
                    ),
                  ),
                  const Spacer(),
                  const AppIcon(
                    AppIcons.chevronRight,
                    size: 16,
                    color: AppDesignColors.textSecondary,
                  ),
                ],
              ),
              const SizedBox(height: AppDesignSpacing.xs),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatPKR(amount, hideZeroDecimals: true),
                  style: AppDesignTypography.currencyRow.copyWith(
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionsRow extends StatelessWidget {
  const _QuickActionsRow({
    required this.access,
    this.onNewSale,
    this.onOpenKhata,
    this.onViewSales,
    this.onOpenSyncCenter,
  });

  final UserAccess access;
  final VoidCallback? onNewSale;
  final void Function(PartyType type)? onOpenKhata;
  final VoidCallback? onViewSales;
  final VoidCallback? onOpenSyncCenter;

  @override
  Widget build(BuildContext context) {
    final actions = <Widget>[
      if (access.can(Perm.salesCreate) && onNewSale != null)
        _QuickActionPill(
          icon: AppIcons.posList,
          label: 'New sale',
          onTap: onNewSale!,
        ),
      if (access.can(Perm.khataView) && onOpenKhata != null)
        _QuickActionPill(
          icon: AppIcons.navKhata,
          label: 'Khata',
          onTap: () => onOpenKhata!(PartyType.customer),
        ),
      if (access.can(Perm.salesView) && onViewSales != null)
        _QuickActionPill(
          icon: AppIcons.navSales,
          label: 'Sales',
          onTap: onViewSales!,
        ),
      if (onOpenSyncCenter != null)
        _QuickActionPill(
          icon: AppIcons.sync,
          label: 'Sync',
          onTap: onOpenSyncCenter!,
        ),
    ];

    if (actions.isEmpty) return const SizedBox.shrink();

    return AppHorizontalFade(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: AppDesignSpacing.screenHorizontal,
        ),
        child: Row(
          children: [
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0) const SizedBox(width: AppDesignSpacing.xs),
              actions[i],
            ],
          ],
        ),
      ),
    );
  }
}

class _QuickActionPill extends StatelessWidget {
  const _QuickActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final AppIcons icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppDesignColors.surfaceCard,
      borderRadius: BorderRadius.circular(AppDesignRadii.input),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDesignRadii.input),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(
            horizontal: AppDesignSpacing.md,
            vertical: AppDesignSpacing.xs,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppDesignRadii.input),
            border: Border.all(color: AppDesignColors.borderSubtle),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(icon, size: 16, color: AppDesignColors.primary),
              const SizedBox(width: AppDesignSpacing.xs),
              Text(label, style: AppDesignTypography.labelMd),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    this.subtitle,
    required this.child,
  });

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppDesignSpacing.md),
      decoration: BoxDecoration(
        color: AppDesignColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppDesignRadii.card),
        border: Border.all(color: AppDesignColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, style: AppDesignTypography.titleMd),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: AppDesignTypography.labelSm.copyWith(
                    color: AppDesignColors.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppDesignSpacing.md),
          child,
        ],
      ),
    );
  }
}

class _TopProductsCard extends StatelessWidget {
  const _TopProductsCard({required this.products});

  final List<TopProductModel> products;

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) {
      return _SectionCard(
        title: 'Top products',
        child: Text(
          'No product sales recorded in this period.',
          style: AppDesignTypography.bodySm.copyWith(
            color: AppDesignColors.textSecondary,
          ),
        ),
      );
    }

    final maxRev = products.fold<double>(
      0,
      (prev, item) => item.revenue > prev ? item.revenue : prev,
    );

    return _SectionCard(
      title: 'Top products',
      subtitle: 'Top ${products.length}',
      child: Column(
        children: [
          for (var i = 0; i < products.length; i++) ...[
            if (i > 0) const SizedBox(height: AppDesignSpacing.sm),
            _TopProductRow(
              rank: i + 1,
              item: products[i],
              ratio: maxRev <= 0 ? 0 : (products[i].revenue / maxRev).clamp(0, 1),
            ),
          ],
        ],
      ),
    );
  }
}

class _TopProductRow extends StatelessWidget {
  const _TopProductRow({
    required this.rank,
    required this.item,
    required this.ratio,
  });

  final int rank;
  final TopProductModel item;
  final double ratio;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppDesignColors.primaryTint,
                borderRadius: BorderRadius.circular(AppDesignRadii.sm),
              ),
              child: Text(
                '$rank',
                style: AppDesignTypography.labelSm.tnum.copyWith(
                  color: AppDesignColors.primary,
                ),
              ),
            ),
            const SizedBox(width: AppDesignSpacing.sm),
            Expanded(
              child: Text(
                item.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppDesignTypography.bodyMd,
              ),
            ),
            const SizedBox(width: AppDesignSpacing.sm),
            Text(
              formatPKR(item.revenue, hideZeroDecimals: true),
              style: AppDesignTypography.labelMd.tnum,
            ),
          ],
        ),
        const SizedBox(height: AppDesignSpacing.xs),
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppDesignRadii.pill),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 5,
                  backgroundColor: AppDesignColors.canvas,
                  color: AppDesignColors.primary,
                ),
              ),
            ),
            const SizedBox(width: AppDesignSpacing.sm),
            Text(
              '${item.unitsSold} sold',
              style: AppDesignTypography.labelSm.tnum.copyWith(
                color: AppDesignColors.textSecondary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _InventoryAlertsCard extends StatelessWidget {
  const _InventoryAlertsCard({
    required this.insights,
    required this.outOfStockCount,
    this.expiry,
  });

  final InventoryInsightsModel insights;
  final int outOfStockCount;
  final ExpiryReport? expiry;

  @override
  Widget build(BuildContext context) {
    final expiredCount = expiry?.expired.length ?? 0;
    final nearExpiryCount = expiry?.nearExpiry.length ?? 0;
    final allClear =
        insights.lowStockCount == 0 &&
        outOfStockCount == 0 &&
        expiredCount == 0 &&
        nearExpiryCount == 0;

    return _SectionCard(
      title: 'Stock & expiry alerts',
      child: allClear
          ? Row(
              children: [
                const AppIcon(
                  AppIcons.check,
                  size: 16,
                  color: AppDesignColors.jama,
                ),
                const SizedBox(width: AppDesignSpacing.xs),
                Text(
                  'All stock and expiry levels look healthy.',
                  style: AppDesignTypography.bodySm.copyWith(
                    color: AppDesignColors.textSecondary,
                  ),
                ),
              ],
            )
          : Wrap(
              spacing: AppDesignSpacing.sm,
              runSpacing: AppDesignSpacing.sm,
              children: [
                _AlertBadge(
                  label: 'Low stock',
                  count: insights.lowStockCount,
                  color: AppDesignColors.warning,
                  tint: AppDesignColors.warningTint,
                ),
                _AlertBadge(
                  label: 'Out of stock',
                  count: outOfStockCount,
                  color: AppDesignColors.udhaar,
                  tint: AppDesignColors.udhaarTint,
                ),
                if (expiry != null) ...[
                  _AlertBadge(
                    label: 'Expired',
                    count: expiredCount,
                    color: AppDesignColors.udhaar,
                    tint: AppDesignColors.udhaarTint,
                  ),
                  _AlertBadge(
                    label: 'Near expiry (30d)',
                    count: nearExpiryCount,
                    color: AppDesignColors.warning,
                    tint: AppDesignColors.warningTint,
                  ),
                ],
              ],
            ),
    );
  }
}

class _AlertBadge extends StatelessWidget {
  const _AlertBadge({
    required this.label,
    required this.count,
    required this.color,
    required this.tint,
  });

  final String label;
  final int count;
  final Color color;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDesignSpacing.md,
        vertical: AppDesignSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: count > 0 ? tint : AppDesignColors.canvas,
        borderRadius: BorderRadius.circular(AppDesignRadii.input),
        border: Border.all(
          color: count > 0
              ? color.withValues(alpha: 0.35)
              : AppDesignColors.borderSubtle,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$count',
            style: AppDesignTypography.currencyRow.copyWith(
              color: count > 0 ? color : AppDesignColors.textSecondary,
            ),
          ),
          const SizedBox(width: AppDesignSpacing.xs),
          Text(
            label,
            style: AppDesignTypography.labelMd.copyWith(
              color: AppDesignColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardSkeleton extends StatelessWidget {
  const _DashboardSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(AppDesignSpacing.screenHorizontal),
      child: Column(
        children: [
          AppSkeletonBox(width: double.infinity, height: 112),
          SizedBox(height: AppDesignSpacing.sm),
          Row(
            children: [
              Expanded(child: AppSkeletonBox(width: double.infinity, height: 84)),
              SizedBox(width: AppDesignSpacing.sm),
              Expanded(child: AppSkeletonBox(width: double.infinity, height: 84)),
            ],
          ),
          SizedBox(height: AppDesignSpacing.sm),
          AppSkeletonBox(width: double.infinity, height: 210),
          SizedBox(height: AppDesignSpacing.sm),
          AppSkeletonBox(width: double.infinity, height: 150),
        ],
      ),
    );
  }
}
