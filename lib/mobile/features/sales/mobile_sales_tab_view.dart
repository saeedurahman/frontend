import 'dart:async';

import 'package:frantend/core/sync/sync_engine.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/app_error_mapper.dart';
import 'package:frantend/core/network/dio_client.dart';
import 'package:frantend/core/offline/local_history.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/platform/file_share_service.dart';
import 'package:frantend/core/session/access_cubit.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/sales/data/models/sale_list_item_model.dart';
import 'package:frantend/features/sales/domain/usecases/sales_usecases.dart';
import 'package:frantend/features/sales/presentation/cubit/sales_list_cubit.dart';
import 'package:frantend/features/sales/presentation/cubit/sales_list_state.dart';
import 'package:frantend/mobile/features/pos/mobile_receipt_preview_sheet.dart';
import 'package:frantend/mobile/features/sales/mobile_sale_detail_page.dart';
import 'package:frantend/mobile/features/sales/mobile_sales_controller.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:intl/intl.dart';

/// M4-S2 Sales list view: day-grouped, status chips, search & filters,
/// infinite scroll, sale detail navigation, and Excel/CSV/PDF share export.
class MobileSalesTabView extends StatefulWidget {
  const MobileSalesTabView({
    super.key,
    required this.cubit,
    this.autoInit = true,
    this.onExportOverride,
  });

  final SalesListCubit cubit;
  final bool autoInit;
  final Future<void> Function(String format, SalesListLoaded? state)?
  onExportOverride;

  @override
  State<MobileSalesTabView> createState() => _MobileSalesTabViewState();
}

class _MobileSalesTabViewState extends State<MobileSalesTabView> {
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  MobileSalesFilter _filter = const MobileSalesFilter();
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    if (widget.autoInit && widget.cubit.state is SalesListInitial) {
      widget.cubit.init();
    }
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent - 320) {
      unawaited(widget.cubit.loadMore());
    }
  }

  void _selectStatusChip(MobileSaleStatusChip chip) {
    setState(() => _filter = _filter.copyWith(statusChip: chip));
    widget.cubit.applyStatusFilter(MobileSalesLogic.serverStatusForChip(chip));
  }

  Future<void> _openFilterSheet(SalesListLoaded? loaded) async {
    final customerCtrl = TextEditingController(text: _filter.customerQuery);
    final cashierCtrl = TextEditingController(text: _filter.cashierQuery);
    var method = _filter.paymentMethod;
    var dateFrom = _filter.dateFrom ?? loaded?.dateFrom;
    var dateTo = _filter.dateTo ?? loaded?.dateTo;

    final applied = await showAppBottomSheet<bool>(
      context: context,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            AppDesignSpacing.md,
            AppDesignSpacing.sm,
            AppDesignSpacing.md,
            AppDesignSpacing.md + MediaQuery.viewInsetsOf(ctx).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Filter sales',
                        style: AppDesignTypography.headlineSm,
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        customerCtrl.clear();
                        cashierCtrl.clear();
                        setSheetState(() {
                          method = '';
                          dateFrom = null;
                          dateTo = null;
                        });
                      },
                      child: const Text('Reset'),
                    ),
                  ],
                ),
                const SizedBox(height: AppDesignSpacing.sm),
                Text('Date range', style: AppDesignTypography.labelMd),
                const SizedBox(height: AppDesignSpacing.xs),
                Wrap(
                  spacing: AppDesignSpacing.xs,
                  runSpacing: AppDesignSpacing.xs,
                  children: [
                    _ChipOption(
                      label: 'Today',
                      selected: false,
                      onTap: () {
                        final now = DateTime.now();
                        setSheetState(() {
                          dateFrom = DateTime(now.year, now.month, now.day);
                          dateTo = DateTime(now.year, now.month, now.day);
                        });
                      },
                    ),
                    _ChipOption(
                      label: 'Last 7 days',
                      selected: false,
                      onTap: () {
                        final now = DateTime.now();
                        setSheetState(() {
                          dateTo = DateTime(now.year, now.month, now.day);
                          dateFrom = dateTo!.subtract(const Duration(days: 6));
                        });
                      },
                    ),
                    _ChipOption(
                      label: 'This month',
                      selected: false,
                      onTap: () {
                        final now = DateTime.now();
                        setSheetState(() {
                          dateFrom = DateTime(now.year, now.month, 1);
                          dateTo = DateTime(now.year, now.month, now.day);
                        });
                      },
                    ),
                    _ChipOption(
                      label: dateFrom != null && dateTo != null
                          ? '${dateFrom!.day}/${dateFrom!.month}–${dateTo!.day}/${dateTo!.month}'
                          : 'Custom',
                      selected: dateFrom != null && dateTo != null,
                      onTap: () async {
                        final now = DateTime.now();
                        final picked = await showDateRangePicker(
                          context: ctx,
                          firstDate: DateTime(now.year - 2),
                          lastDate: now,
                        );
                        if (picked != null) {
                          setSheetState(() {
                            dateFrom = picked.start;
                            dateTo = picked.end;
                          });
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: AppDesignSpacing.md),
                TextField(
                  controller: customerCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Customer name',
                    hintText: 'Any customer',
                  ),
                ),
                const SizedBox(height: AppDesignSpacing.sm),
                TextField(
                  controller: cashierCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Cashier name',
                    hintText: 'Any cashier',
                  ),
                ),
                const SizedBox(height: AppDesignSpacing.md),
                Text('Payment method', style: AppDesignTypography.labelMd),
                const SizedBox(height: AppDesignSpacing.xs),
                Wrap(
                  spacing: AppDesignSpacing.xs,
                  runSpacing: AppDesignSpacing.xs,
                  children: [
                    for (final opt in const [
                      ('', 'All'),
                      ('cash', 'Cash'),
                      ('card', 'Card'),
                      ('bank', 'Bank'),
                      ('mobile', 'Mobile'),
                      ('credit', 'Credit'),
                    ])
                      _ChipOption(
                        label: opt.$2,
                        selected: method == opt.$1,
                        onTap: () => setSheetState(() => method = opt.$1),
                      ),
                  ],
                ),
                const SizedBox(height: AppDesignSpacing.md),
                AppButton(
                  label: 'Apply filters',
                  onPressed: () => Navigator.of(sheetCtx).pop(true),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (applied == true && mounted) {
      setState(() {
        _filter = _filter.copyWith(
          customerQuery: customerCtrl.text,
          cashierQuery: cashierCtrl.text,
          paymentMethod: method,
          dateFrom: dateFrom,
          dateTo: dateTo,
          clearDates: dateFrom == null && dateTo == null,
        );
      });
      if (dateFrom != null && dateTo != null) {
        widget.cubit.applyDateRange(dateFrom!, dateTo!);
      } else {
        widget.cubit.clearFilters();
      }
    }
    customerCtrl.dispose();
    cashierCtrl.dispose();
  }

  Future<void> _openExportSheet(SalesListLoaded? loaded) async {
    final format = await showAppBottomSheet<String>(
      context: context,
      builder: (sheetCtx) => Padding(
        padding: EdgeInsets.fromLTRB(
          AppDesignSpacing.md,
          AppDesignSpacing.sm,
          AppDesignSpacing.md,
          AppDesignSpacing.md + MediaQuery.viewPaddingOf(sheetCtx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Export & Share sales', style: AppDesignTypography.headlineSm),
            const SizedBox(height: AppDesignSpacing.xs),
            Text(
              'Shares the filtered sales dataset through your share sheet.',
              style: AppDesignTypography.bodySm,
            ),
            const SizedBox(height: AppDesignSpacing.md),
            AppButton(
              label: 'Share Excel (.xlsx)',
              leadingIcon: AppIcons.share,
              onPressed: () => Navigator.of(sheetCtx).pop('xlsx'),
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            AppButton(
              label: 'Share CSV (.csv)',
              leadingIcon: AppIcons.share,
              variant: AppButtonVariant.secondary,
              onPressed: () => Navigator.of(sheetCtx).pop('csv'),
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            AppButton(
              label: 'Share PDF (.pdf)',
              leadingIcon: AppIcons.share,
              variant: AppButtonVariant.secondary,
              onPressed: () => Navigator.of(sheetCtx).pop('pdf'),
            ),
          ],
        ),
      ),
    );
    if (format == null || !mounted) return;

    if (widget.onExportOverride != null) {
      await widget.onExportOverride!(format, loaded);
      return;
    }

    if (!sl.isRegistered<DioClient>() || !sl.isRegistered<FileShareService>()) {
      return;
    }

    setState(() => _exporting = true);
    try {
      final filters = <String, String>{
        if (loaded?.statusFilter != null) 'status': loaded!.statusFilter!,
        if (loaded?.searchQuery != null && loaded!.searchQuery!.isNotEmpty)
          'search': loaded.searchQuery!,
      };
      await MobileSalesLogic.exportAndShare(
        dio: sl<DioClient>().dio,
        share: sl<FileShareService>(),
        format: format,
        dateFrom: loaded?.dateFrom,
        dateTo: loaded?.dateTo,
        branchId: loaded?.branchIdFilter,
        filters: filters.isEmpty ? null : filters,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(AppErrorMapper.map(e).message)));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _openSale(SaleListItemModel item) async {
    final badge = SaleSyncBadges.of(item.id);
    if (badge != SaleSyncBadge.none) {
      if (!sl.isRegistered<GetSaleByIdUseCase>()) return;
      final res = await sl<GetSaleByIdUseCase>()(item.id);
      if (!mounted) return;
      await res.fold((failure) async {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(AppErrorMapper.map(failure).message)),
          );
      }, (sale) => MobileReceiptPreviewSheet.show(context, sale: sale));
      return;
    }

    final changed = await MobileSaleDetailPage.open(context, saleId: item.id);
    if (changed == true && mounted) {
      unawaited(widget.cubit.refresh());
    }
  }

  @override
  Widget build(BuildContext context) {
    final access = context.read<AccessCubit?>()?.state.access;
    final canExport = access?.can(Perm.reportsExport) ?? true;

    return BlocBuilder<SalesListCubit, SalesListState>(
      bloc: widget.cubit,
      builder: (context, state) {
        final loaded = state is SalesListLoaded ? state : null;
        return RefreshIndicator(
          color: AppDesignColors.primary,
          onRefresh: widget.cubit.refresh,
          child: CustomScrollView(
            controller: _scrollCtrl,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppDesignSpacing.screenHorizontal,
                  AppDesignSpacing.sm,
                  AppDesignSpacing.screenHorizontal,
                  AppDesignSpacing.xs,
                ),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Sales',
                              style: AppDesignTypography.headlineMd,
                            ),
                          ),
                          if (_exporting)
                            const Padding(
                              padding: EdgeInsets.only(
                                right: AppDesignSpacing.sm,
                              ),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            ),
                          AppIconCircleButton(
                            icon: AppIcons.filter,
                            semanticLabel: 'Filter sales',
                            onPressed: () => _openFilterSheet(loaded),
                          ),
                          if (canExport) ...[
                            const SizedBox(width: AppDesignSpacing.xs),
                            AppIconCircleButton(
                              icon: AppIcons.share,
                              semanticLabel: 'Export sales',
                              onPressed: () => _openExportSheet(loaded),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: AppDesignSpacing.sm),
                      AppSearchField(
                        controller: _searchCtrl,
                        hint: 'Search receipt or customer',
                        onChanged: widget.cubit.search,
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: _StatusChipStrip(
                  selected: _filter.statusChip,
                  onSelect: _selectStatusChip,
                ),
              ),
              ..._buildSlivers(context, state),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildSlivers(BuildContext context, SalesListState state) {
    return switch (state) {
      SalesListInitial() || SalesListLoading() => const [
        SliverPadding(
          padding: EdgeInsets.all(AppDesignSpacing.screenHorizontal),
          sliver: SliverToBoxAdapter(
            child: Column(
              children: [
                AppSkeletonBox(width: double.infinity, height: 84),
                SizedBox(height: AppDesignSpacing.sm),
                AppSkeletonBox(width: double.infinity, height: 84),
                SizedBox(height: AppDesignSpacing.sm),
                AppSkeletonBox(width: double.infinity, height: 84),
              ],
            ),
          ),
        ),
      ],
      SalesListError(:final message) => [
        SliverPadding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDesignSpacing.screenHorizontal,
          ),
          sliver: SliverToBoxAdapter(
            child: AppErrorState(
              message: message,
              onRetry: widget.cubit.loadSales,
            ),
          ),
        ),
      ],
      SalesListLoaded(:final items, :final isLoadingMore) => () {
        final filtered = items
            .where((item) => MobileSalesLogic.matchesFilter(item, _filter))
            .toList(growable: false);
        if (filtered.isEmpty) {
          return [
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDesignSpacing.screenHorizontal,
              ),
              sliver: SliverToBoxAdapter(
                child: SyncReadinessBuilder(
                  builder: (context, sync) => !sync.hasData
                      ? AppPreparingShop(
                          state: sync,
                          title: 'Preparing your sales history…',
                          message:
                              'Your recent sales are downloading. New sales '
                              'appear here as soon as you make them.',
                          onRetry: sl.isRegistered<SyncEngine>()
                              ? () => sl<SyncEngine>().syncNow(manual: true)
                              : null,
                        )
                      : AppEmptyState(
                          illustration: AppIllustrations.emptyCatalog,
                          message: 'No sales match these filters.',
                          actionLabel:
                              _filter.hasExtraFilters ||
                                  _filter.statusChip != MobileSaleStatusChip.all
                              ? 'Clear filters'
                              : null,
                          onAction: () {
                            setState(() => _filter = const MobileSalesFilter());
                            widget.cubit.clearFilters();
                          },
                        ),
                ),
              ),
            ),
          ];
        }

        final entries = MobileSalesLogic.groupByDay(filtered);
        return [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppDesignSpacing.screenHorizontal,
              AppDesignSpacing.xs,
              AppDesignSpacing.screenHorizontal,
              AppDesignSpacing.xl,
            ),
            sliver: SliverList.builder(
              itemCount: entries.length + (isLoadingMore ? 1 : 0),
              itemBuilder: (context, index) {
                if (index >= entries.length) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(
                      vertical: AppDesignSpacing.md,
                    ),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final entry = entries[index];
                return switch (entry) {
                  MobileSalesDayHeader(:final label) => Padding(
                    padding: const EdgeInsets.only(
                      top: AppDesignSpacing.md12,
                      bottom: AppDesignSpacing.xs,
                    ),
                    child: Text(
                      label,
                      style: AppDesignTypography.labelMd.copyWith(
                        color: AppDesignColors.textSecondary,
                      ),
                    ),
                  ),
                  MobileSalesItemEntry(:final item) => Padding(
                    padding: const EdgeInsets.only(bottom: AppDesignSpacing.sm),
                    child: _SaleHistoryRow(
                      item: item,
                      onTap: () => _openSale(item),
                    ),
                  ),
                };
              },
            ),
          ),
        ];
      }(),
    };
  }
}

class _StatusChipStrip extends StatelessWidget {
  const _StatusChipStrip({required this.selected, required this.onSelect});

  final MobileSaleStatusChip selected;
  final ValueChanged<MobileSaleStatusChip> onSelect;

  @override
  Widget build(BuildContext context) {
    const chips = [
      (MobileSaleStatusChip.all, 'All'),
      (MobileSaleStatusChip.paid, 'Paid'),
      (MobileSaleStatusChip.partial, 'Partial'),
      (MobileSaleStatusChip.credit, 'Credit'),
      (MobileSaleStatusChip.returned, 'Returned'),
      (MobileSaleStatusChip.voided, 'Voided'),
      (MobileSaleStatusChip.notSynced, 'Not synced yet'),
    ];
    return AppHorizontalFade(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: AppDesignSpacing.screenHorizontal,
          vertical: AppDesignSpacing.xs,
        ),
        child: Row(
          children: [
            for (var i = 0; i < chips.length; i++) ...[
              if (i > 0) const SizedBox(width: AppDesignSpacing.xs),
              _ChipOption(
                label: chips[i].$2,
                selected: selected == chips[i].$1,
                onTap: () => onSelect(chips[i].$1),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ChipOption extends StatelessWidget {
  const _ChipOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppDesignColors.primaryTint
          : AppDesignColors.surfaceCard,
      borderRadius: BorderRadius.circular(AppDesignRadii.pill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDesignRadii.pill),
        child: Container(
          constraints: const BoxConstraints(minHeight: 38),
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
          child: Center(
            child: Text(
              label,
              style: AppDesignTypography.labelMd.copyWith(
                color: selected
                    ? AppDesignColors.primary
                    : AppDesignColors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SaleHistoryRow extends StatelessWidget {
  const _SaleHistoryRow({required this.item, required this.onTap});

  final SaleListItemModel item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final badge = SaleSyncBadges.of(item.id);
    final total = Decimal.tryParse(item.totalAmount ?? '0') ?? Decimal.zero;
    final due = Decimal.tryParse(item.balanceDue ?? '0') ?? Decimal.zero;
    final dt = DateTime.tryParse(item.soldAt)?.toLocal();
    final timeLabel = dt == null ? '' : DateFormat('hh:mm a').format(dt);
    final status = item.status.toLowerCase();

    final (statusLabel, statusColor, statusTint) = switch (badge) {
      SaleSyncBadge.needsAttention => (
        'Needs attention',
        AppDesignColors.udhaar,
        AppDesignColors.udhaarTint,
      ),
      SaleSyncBadge.notSynced => (
        'Not synced yet',
        AppDesignColors.warning,
        AppDesignColors.warningTint,
      ),
      SaleSyncBadge.none => switch (status) {
        'voided' => (
          'Voided',
          AppDesignColors.udhaar,
          AppDesignColors.udhaarTint,
        ),
        'cancelled' => (
          'Cancelled',
          AppDesignColors.udhaar,
          AppDesignColors.udhaarTint,
        ),
        'returned' => (
          'Returned',
          AppDesignColors.warning,
          AppDesignColors.warningTint,
        ),
        'partially_paid' => (
          'Partial',
          AppDesignColors.warning,
          AppDesignColors.warningTint,
        ),
        _ when due > Decimal.zero || item.saleType.toLowerCase() == 'credit' =>
          ('Credit', AppDesignColors.info, AppDesignColors.infoTint),
        _ => ('Paid', AppDesignColors.jama, AppDesignColors.jamaTint),
      },
    };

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
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            item.saleNumber,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppDesignTypography.titleMd.tnum,
                          ),
                        ),
                        const SizedBox(width: AppDesignSpacing.xs),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppDesignSpacing.sm,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: statusTint,
                            borderRadius: BorderRadius.circular(
                              AppDesignRadii.pill,
                            ),
                          ),
                          child: Text(
                            statusLabel,
                            style: AppDesignTypography.labelSm.copyWith(
                              color: statusColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppDesignSpacing.xs),
                    Text(
                      '${item.customerName ?? 'Walk-in customer'}'
                      '${item.cashierName != null && item.cashierName!.isNotEmpty ? ' · ${item.cashierName}' : ''}'
                      '${timeLabel.isNotEmpty ? ' · $timeLabel' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppDesignTypography.bodySm,
                    ),
                    if (item.paymentMethods.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        item.paymentMethods.join(', ').toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppDesignTypography.labelSm.copyWith(
                          color: AppDesignColors.textTertiary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppDesignSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatPKR(total, hideZeroDecimals: true),
                    style: AppDesignTypography.currencyRow.copyWith(
                      color: status == 'voided'
                          ? AppDesignColors.textSecondary
                          : AppDesignColors.primary,
                      decoration: status == 'voided'
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  if (due > Decimal.zero)
                    Text(
                      'Due ${formatPKR(due, hideZeroDecimals: true)}',
                      style: AppDesignTypography.labelSm.tnum.copyWith(
                        color: AppDesignColors.udhaar,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
