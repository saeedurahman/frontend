import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/branches/presentation/cubit/branch_selector_cubit.dart';
import 'package:frantend/features/inventory/data/expiry_report.dart';
import 'package:frantend/features/inventory/domain/usecases/inventory_usecases.dart';
import 'package:frantend/features/inventory/presentation/cubit/inventory_stock_cubit.dart';
import 'package:frantend/features/inventory/presentation/cubit/inventory_stock_state.dart';
import 'package:frantend/mobile/features/inventory/mobile_stock_adjustment_sheet.dart';
import 'package:frantend/mobile/features/inventory/mobile_stock_movements_page.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

enum MobileInventoryTab { stock, lowStock, expiry }

/// M5-S3 Inventory screen: Stock levels, Low stock, and FEFO Expiry batches,
/// with Stock Adjustment and Movements.
class MobileInventoryPage extends StatefulWidget {
  const MobileInventoryPage({
    super.key,
    required this.access,
    this.initialTab = MobileInventoryTab.stock,
    this.stockCubit,
    this.expiryLoader,
    this.createAdjustment,
  });

  final UserAccess access;
  final MobileInventoryTab initialTab;
  final InventoryStockCubit? stockCubit;
  final ExpiryReportLoader? expiryLoader;
  final CreateStockAdjustmentUseCase? createAdjustment;

  static Future<void> open(
    BuildContext context, {
    required UserAccess access,
    MobileInventoryTab initialTab = MobileInventoryTab.stock,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => MobileInventoryPage(
          access: access,
          initialTab: initialTab,
        ),
      ),
    );
  }

  @override
  State<MobileInventoryPage> createState() => _MobileInventoryPageState();
}

class _MobileInventoryPageState extends State<MobileInventoryPage> {
  late final InventoryStockCubit _stockCubit =
      widget.stockCubit ?? sl<InventoryStockCubit>();
  late MobileInventoryTab _tab = widget.initialTab;
  final _searchCtrl = TextEditingController();

  int _expiryDays = 30;
  bool _expiryLoading = false;
  String? _expiryError;
  ExpiryReport? _expiryReport;

  @override
  void initState() {
    super.initState();
    if (widget.stockCubit == null || _stockCubit.state is InventoryStockInitial) {
      unawaited(_stockCubit.load());
    }
    unawaited(_loadExpiry());
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    if (widget.stockCubit == null) unawaited(_stockCubit.close());
    super.dispose();
  }

  Future<void> _loadExpiry() async {
    setState(() {
      _expiryLoading = true;
      _expiryError = null;
    });
    try {
      final branchId = sl.isRegistered<BranchSelectorCubit>()
          ? sl<BranchSelectorCubit>().state.selectedBranchId
          : null;
      final loader = widget.expiryLoader ?? sl<ExpiryReportApi>().load;
      final report = await loader(withinDays: _expiryDays, branchId: branchId);
      if (!mounted) return;
      setState(() {
        _expiryLoading = false;
        _expiryReport = report;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _expiryLoading = false;
        _expiryError = e.toString();
      });
    }
  }

  Future<void> _openAdjust(StockDisplayRow row) async {
    final saved = await MobileStockAdjustmentSheet.show(
      context,
      row: row,
      createAdjustment: widget.createAdjustment,
      branchIdOverride: row.balance.branchId,
    );
    if (saved == true && mounted) {
      unawaited(_stockCubit.refresh());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      appBar: AppBar(
        backgroundColor: AppDesignColors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const AppIcon(AppIcons.back, size: 22),
        ),
        title: const Text('Inventory & Stock'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDesignSpacing.screenHorizontal,
              AppDesignSpacing.sm,
              AppDesignSpacing.screenHorizontal,
              AppDesignSpacing.sm,
            ),
            child: AppSegmentedTabs<MobileInventoryTab>(
              selected: _tab,
              onChanged: (t) => setState(() => _tab = t),
              items: const [
                AppSegmentedTabItem(
                  value: MobileInventoryTab.stock,
                  label: 'Stock',
                  icon: AppIcons.allProducts,
                ),
                AppSegmentedTabItem(
                  value: MobileInventoryTab.lowStock,
                  label: 'Low stock',
                  icon: AppIcons.warning,
                ),
                AppSegmentedTabItem(
                  value: MobileInventoryTab.expiry,
                  label: 'Expiry',
                  icon: AppIcons.calendar,
                ),
              ],
            ),
          ),
          Expanded(
            child: switch (_tab) {
              MobileInventoryTab.stock => _buildStockTab(lowOnly: false),
              MobileInventoryTab.lowStock => _buildStockTab(lowOnly: true),
              MobileInventoryTab.expiry => _buildExpiryTab(),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStockTab({required bool lowOnly}) {
    final canAdjust = widget.access.can(Perm.inventoryAdjust);
    return BlocBuilder<InventoryStockCubit, InventoryStockState>(
      bloc: _stockCubit,
      builder: (context, state) {
        return switch (state) {
          InventoryStockInitial() || InventoryStockLoading() => const Padding(
              padding: EdgeInsets.all(AppDesignSpacing.screenHorizontal),
              child: AppProductGridSkeleton(itemCount: 6),
            ),
          InventoryStockError(:final message) => AppErrorState(
              message: 'Could not load stock',
              subtitle: message,
              onRetry: _stockCubit.load,
            ),
          InventoryStockLoaded(
            :final allRows,
            :final filteredRows,
            :final outOfStockOnly,
          ) =>
            Column(
              children: [
                if (!lowOnly) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDesignSpacing.screenHorizontal,
                    ),
                    child: AppSearchField(
                      controller: _searchCtrl,
                      hint: 'Search product, SKU, variation',
                      onChanged: _stockCubit.search,
                    ),
                  ),
                  const SizedBox(height: AppDesignSpacing.xs),
                  SizedBox(
                    height: 48,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppDesignSpacing.screenHorizontal,
                      ),
                      children: [
                        AppCategoryChip(
                          label: 'All (${allRows.length})',
                          selected: !outOfStockOnly,
                          onTap: () => _stockCubit.toggleOutOfStock(false),
                        ),
                        const SizedBox(width: AppDesignSpacing.xs),
                        AppCategoryChip(
                          label: 'Out of stock',
                          selected: outOfStockOnly,
                          onTap: () =>
                              _stockCubit.toggleOutOfStock(!outOfStockOnly),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppDesignSpacing.xs),
                ],
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final rows = lowOnly
                          ? allRows
                              .where((r) => r.isLowStock || r.isOutOfStock)
                              .toList()
                          : filteredRows;
                      if (rows.isEmpty) {
                        return AppEmptyState(
                          illustration: AppIllustrations.emptyCatalog,
                          message: lowOnly
                              ? 'All items are stocked above minimum levels.'
                              : 'No matching stock items.',
                        );
                      }
                      return RefreshIndicator(
                        onRefresh: _stockCubit.refresh,
                        child: ListView.separated(
                          padding: const EdgeInsets.all(
                            AppDesignSpacing.screenHorizontal,
                          ),
                          itemCount: rows.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: AppDesignSpacing.sm),
                          itemBuilder: (context, index) {
                            final row = rows[index];
                            return _StockRowCard(
                              row: row,
                              canAdjust: canAdjust,
                              onAdjust: () => _openAdjust(row),
                              onMovements: () => MobileStockMovementsPage.open(
                                context,
                                productId: row.product.id,
                                productName: row.product.name,
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
        };
      },
    );
  }

  Widget _buildExpiryTab() {
    if (_expiryLoading && _expiryReport == null) {
      return const Padding(
        padding: EdgeInsets.all(AppDesignSpacing.screenHorizontal),
        child: AppProductGridSkeleton(itemCount: 6),
      );
    }
    if (_expiryError != null && _expiryReport == null) {
      return AppErrorState(
        message: 'Could not load expiry report',
        subtitle: _expiryError!,
        onRetry: _loadExpiry,
      );
    }

    final report = _expiryReport;
    final expired = report?.expired ?? const <ExpiryRow>[];
    final near = [...(report?.nearExpiry ?? const <ExpiryRow>[])]
      ..sort((a, b) => a.daysToExpiry.compareTo(b.daysToExpiry));

    return RefreshIndicator(
      onRefresh: _loadExpiry,
      child: ListView(
        padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
        children: [
          Wrap(
            spacing: AppDesignSpacing.xs,
            runSpacing: AppDesignSpacing.xs,
            children: [
              for (final d in [30, 60, 90])
                AppCategoryChip(
                  label: 'Next $d days',
                  selected: _expiryDays == d,
                  onTap: () {
                    setState(() => _expiryDays = d);
                    unawaited(_loadExpiry());
                  },
                ),
            ],
          ),
          if (report != null) ...[
            const SizedBox(height: AppDesignSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: _ExpirySummaryTile(
                    label: 'Expired',
                    qty: report.totals.expiredQty,
                    value: formatPKR(
                      double.tryParse(report.totals.expiredValue) ?? 0,
                    ),
                    tone: AppStatusTone.danger,
                  ),
                ),
                const SizedBox(width: AppDesignSpacing.sm),
                Expanded(
                  child: _ExpirySummaryTile(
                    label: 'Expiring (${_expiryDays}d)',
                    qty: report.totals.nearExpiryQty,
                    value: formatPKR(
                      double.tryParse(report.totals.nearExpiryValue) ?? 0,
                    ),
                    tone: AppStatusTone.warning,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppDesignSpacing.md),
          if (expired.isEmpty && near.isEmpty)
            AppEmptyState(
              illustration: AppIllustrations.emptyCatalog,
              message: 'No batches expire within $_expiryDays days.',
            )
          else ...[
            if (expired.isNotEmpty) ...[
              Text(
                'Expired (${expired.length})',
                style: AppDesignTypography.titleMd.copyWith(
                  color: AppDesignColors.udhaar,
                ),
              ),
              const SizedBox(height: AppDesignSpacing.xs),
              for (final r in expired) ...[
                _ExpiryBatchCard(row: r),
                const SizedBox(height: AppDesignSpacing.sm),
              ],
            ],
            if (near.isNotEmpty) ...[
              Text(
                'Expiring soon · FEFO (${near.length})',
                style: AppDesignTypography.titleMd,
              ),
              const SizedBox(height: AppDesignSpacing.xs),
              for (final r in near) ...[
                _ExpiryBatchCard(row: r),
                const SizedBox(height: AppDesignSpacing.sm),
              ],
            ],
          ],
        ],
      ),
    );
  }
}

class _StockRowCard extends StatelessWidget {
  const _StockRowCard({
    required this.row,
    required this.canAdjust,
    required this.onAdjust,
    required this.onMovements,
  });

  final StockDisplayRow row;
  final bool canAdjust;
  final VoidCallback onAdjust;
  final VoidCallback onMovements;

  @override
  Widget build(BuildContext context) {
    final pill = row.isOutOfStock
        ? const AppStatusPill(label: 'Out of stock', tone: AppStatusTone.danger)
        : row.isLowStock
            ? const AppStatusPill(label: 'Low stock', tone: AppStatusTone.warning)
            : null;

    return Container(
      padding: const EdgeInsets.all(AppDesignSpacing.md12),
      decoration: BoxDecoration(
        color: AppDesignColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppDesignRadii.card),
        border: Border.all(color: AppDesignColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppDesignTypography.titleMd,
                    ),
                    if (row.variationName != null || row.product.sku != null)
                      Text(
                        [
                          if (row.variationName != null) row.variationName!,
                          if (row.product.sku != null) row.product.sku!,
                        ].join(' · '),
                        style: AppDesignTypography.bodySm,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppDesignSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${row.balance.currentQty} ${row.unitName ?? ''}'.trim(),
                    style: AppDesignTypography.titleMd.tnum.copyWith(
                      color: row.isOutOfStock
                          ? AppDesignColors.udhaar
                          : AppDesignColors.textPrimary,
                    ),
                  ),
                  if (row.minStockLevel != null)
                    Text(
                      'Min: ${row.minStockLevel}',
                      style: AppDesignTypography.bodySm.tnum,
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppDesignSpacing.sm),
          Wrap(
            spacing: AppDesignSpacing.xs,
            runSpacing: AppDesignSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (pill != null) pill,
              AppCategoryChip(
                label: 'Movements',
                selected: false,
                onTap: onMovements,
              ),
              if (canAdjust)
                AppCategoryChip(
                  label: 'Adjust',
                  selected: true,
                  onTap: onAdjust,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ExpirySummaryTile extends StatelessWidget {
  const _ExpirySummaryTile({
    required this.label,
    required this.qty,
    required this.value,
    required this.tone,
  });

  final String label;
  final String qty;
  final String value;
  final AppStatusTone tone;

  @override
  Widget build(BuildContext context) {
    final color = tone == AppStatusTone.danger
        ? AppDesignColors.udhaar
        : AppDesignColors.warning;
    return Container(
      padding: const EdgeInsets.all(AppDesignSpacing.md12),
      decoration: BoxDecoration(
        color: AppDesignColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppDesignRadii.card),
        border: Border.all(color: AppDesignColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppDesignTypography.bodySm),
          const SizedBox(height: 2),
          Text(
            '$qty units',
            style: AppDesignTypography.titleMd.tnum.copyWith(color: color),
          ),
          Text(value, style: AppDesignTypography.bodySm.tnum),
        ],
      ),
    );
  }
}

class _ExpiryBatchCard extends StatelessWidget {
  const _ExpiryBatchCard({required this.row});

  final ExpiryRow row;

  @override
  Widget build(BuildContext context) {
    final days = row.daysToExpiry;
    final badgeLabel =
        days < 0 ? 'Expired ${days.abs()}d ago' : '${days}d left';
    final tone =
        days < 0 ? AppStatusTone.danger : AppStatusTone.warning;

    return Container(
      padding: const EdgeInsets.all(AppDesignSpacing.md12),
      decoration: BoxDecoration(
        color: AppDesignColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppDesignRadii.card),
        border: Border.all(color: AppDesignColors.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.variation == null
                      ? row.product
                      : '${row.product} · ${row.variation}',
                  style: AppDesignTypography.titleMd,
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (row.batchNo != null && row.batchNo!.isNotEmpty)
                      'Batch ${row.batchNo}',
                    'Exp ${row.expiryDate}',
                  ].join(' · '),
                  style: AppDesignTypography.bodySm,
                ),
                const SizedBox(height: 4),
                AppStatusPill(label: badgeLabel, tone: tone),
              ],
            ),
          ),
          const SizedBox(width: AppDesignSpacing.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${row.qty} qty', style: AppDesignTypography.titleMd.tnum),
              Text(
                formatPKR(double.tryParse(row.value) ?? 0),
                style: AppDesignTypography.bodySm.tnum,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
