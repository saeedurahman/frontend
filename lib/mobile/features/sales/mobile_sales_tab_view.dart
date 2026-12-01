import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/app_error_mapper.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/offline/local_history.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/session/access_cubit.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/sales/data/models/sale_list_item_model.dart';
import 'package:frantend/features/sales/domain/usecases/sales_usecases.dart';
import 'package:frantend/features/sales/presentation/cubit/sales_list_cubit.dart';
import 'package:frantend/features/sales/presentation/cubit/sales_list_state.dart';
import 'package:frantend/features/sales/presentation/utils/sale_calculations.dart';
import 'package:frantend/mobile/features/pos/mobile_receipt_preview_sheet.dart';
import 'package:frantend/mobile/features/sales/mobile_return_sheet.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// M2-S2 offline-capable Sales history view inside [MobileShellPage].
/// Displays synced invoices and locally queued offline sales tagged with
/// `"Not synced yet"` / `"Needs attention"` via [SaleSyncBadges].
class MobileSalesTabView extends StatefulWidget {
  const MobileSalesTabView({
    super.key,
    required this.cubit,
    this.autoInit = true,
  });

  final SalesListCubit cubit;
  final bool autoInit;

  @override
  State<MobileSalesTabView> createState() => _MobileSalesTabViewState();
}

class _MobileSalesTabViewState extends State<MobileSalesTabView> {
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.autoInit && widget.cubit.state is SalesListInitial) {
      widget.cubit.init();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openSaleActions(
    BuildContext context,
    SaleListItemModel item,
  ) async {
    final badge = SaleSyncBadges.of(item.id);
    final access = context.read<AccessCubit?>()?.state.access;
    final canReturn =
        (access?.can(Perm.returnsCreate) ?? true) &&
        SaleStatus.canReturn(item.status) &&
        badge == SaleSyncBadge.none;
    final total = Decimal.tryParse(item.totalAmount ?? '0') ?? Decimal.zero;

    await showAppBottomSheet<void>(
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
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.saleNumber,
                        style: AppDesignTypography.headlineSm.tnum,
                      ),
                      Text(
                        '${item.customerName ?? 'Walk-in customer'} · ${formatPKR(total, hideZeroDecimals: true)}',
                        style: AppDesignTypography.bodySm.tnum,
                      ),
                    ],
                  ),
                ),
                AppIconCircleButton(
                  icon: AppIcons.close,
                  semanticLabel: 'Close',
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                ),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.md),
            AppButton(
              label: 'Receipt & Share',
              leadingIcon: AppIcons.share,
              variant: AppButtonVariant.secondary,
              onPressed: () {
                Navigator.of(sheetCtx).pop();
                _openReceiptPreview(context, item);
              },
            ),
            if (canReturn) ...[
              const SizedBox(height: AppDesignSpacing.sm),
              AppButton(
                label: 'Return items',
                leadingIcon: AppIcons.backspace,
                variant: AppButtonVariant.secondary,
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  _openReturnSheet(context, item);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _openReceiptPreview(
    BuildContext context,
    SaleListItemModel item,
  ) async {
    if (!sl.isRegistered<GetSaleByIdUseCase>()) return;
    final res = await sl<GetSaleByIdUseCase>()(item.id);
    if (!context.mounted) return;
    await res.fold(
      (failure) async {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(AppErrorMapper.map(failure).message)),
          );
      },
      (sale) => MobileReceiptPreviewSheet.show(context, sale: sale),
    );
  }

  Future<void> _openReturnSheet(
    BuildContext context,
    SaleListItemModel item,
  ) async {
    final returned = await MobileReturnSheet.show(
      context,
      saleId: item.id,
      saleNumber: item.saleNumber,
    );
    if (returned != null && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Return ${returned.returnNumber} recorded'),
          ),
        );
      widget.cubit.loadSales();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocBuilder<SalesListCubit, SalesListState>(
      bloc: widget.cubit,
      builder: (context, state) {
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppDesignSpacing.screenHorizontal,
                AppDesignSpacing.sm,
                AppDesignSpacing.screenHorizontal,
                AppDesignSpacing.md12,
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Recent Sales', style: AppDesignTypography.headlineSm),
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
            ..._buildSlivers(context, state, l10n),
          ],
        );
      },
    );
  }

  List<Widget> _buildSlivers(
    BuildContext context,
    SalesListState state,
    AppLocalizations? l10n,
  ) {
    return switch (state) {
      SalesListInitial() || SalesListLoading() => const [
        SliverPadding(
          padding: EdgeInsets.symmetric(
            horizontal: AppDesignSpacing.screenHorizontal,
          ),
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: AppDesignSpacing.xl),
              child: Center(child: CircularProgressIndicator()),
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
      SalesListLoaded(:final items) when items.isEmpty => const [
        SliverPadding(
          padding: EdgeInsets.symmetric(
            horizontal: AppDesignSpacing.screenHorizontal,
          ),
          sliver: SliverToBoxAdapter(
            child: AppEmptyState(
              illustration: AppIllustrations.emptyCatalog,
              message: 'No sales recorded yet.',
            ),
          ),
        ),
      ],
      SalesListLoaded(:final items) => [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppDesignSpacing.screenHorizontal,
            0,
            AppDesignSpacing.screenHorizontal,
            AppDesignSpacing.lg,
          ),
          sliver: SliverList.separated(
            itemCount: items.length,
            separatorBuilder: (_, __) =>
                const SizedBox(height: AppDesignSpacing.sm),
            itemBuilder: (context, index) => _MobileSaleTile(
              item: items[index],
              notSyncedLabel: l10n?.notSyncedYetLabel ?? 'Not synced yet',
              onTap: () => _openSaleActions(context, items[index]),
            ),
          ),
        ),
      ],
    };
  }
}

class _MobileSaleTile extends StatelessWidget {
  const _MobileSaleTile({
    required this.item,
    required this.notSyncedLabel,
    this.onTap,
  });

  final SaleListItemModel item;
  final String notSyncedLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final badge = SaleSyncBadges.of(item.id);
    final total = Decimal.tryParse(item.totalAmount ?? '0') ?? Decimal.zero;
    final customer = item.customerName?.trim().isNotEmpty == true
        ? item.customerName!.trim()
        : 'Walk-in customer';
    final methods = item.paymentMethods.isEmpty
        ? 'Cash'
        : item.paymentMethods
            .map((m) => m == 'credit' ? 'Udhaar' : m)
            .join(' + ');

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppDesignSpacing.md12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      item.saleNumber,
                      style: AppDesignTypography.labelLg.tnum,
                    ),
                    if (badge == SaleSyncBadge.notSynced)
                      AppStatusPill(
                        label: notSyncedLabel,
                        tone: AppStatusTone.warning,
                      )
                    else if (badge == SaleSyncBadge.needsAttention)
                      const AppStatusPill(
                        label: 'Needs attention',
                        tone: AppStatusTone.danger,
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '$customer · $methods',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppDesignTypography.bodySm,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppDesignSpacing.sm),
          Text(
            formatPKR(total, hideZeroDecimals: true),
            style: AppDesignTypography.labelLg
                .copyWith(color: AppDesignColors.primary)
                .tnum,
          ),
        ],
      ),
    );
  }
}
