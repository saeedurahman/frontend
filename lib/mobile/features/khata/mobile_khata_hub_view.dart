import 'package:decimal/decimal.dart';
import 'package:frantend/core/sync/sync_engine.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/app_error_mapper.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/khata/data/khata_remote_datasource.dart';
import 'package:frantend/features/khata/data/models/khata_p1_models.dart';
import 'package:frantend/features/khata/domain/khata_format.dart';
import 'package:frantend/features/khata/domain/party_type.dart';
import 'package:frantend/features/khata/domain/text/khata_settings_text.dart';
import 'package:frantend/features/khata/domain/text/khata_ui_text.dart';
import 'package:frantend/features/khata/presentation/cubit/khata_hub_cubit.dart';
import 'package:frantend/features/khata/presentation/cubit/khata_message_cubit.dart';
import 'package:frantend/mobile/features/home/mobile_pay_supplier_sheet.dart';
import 'package:frantend/mobile/features/home/mobile_receive_payment_sheet.dart';
import 'package:frantend/mobile/features/khata/mobile_khata_settings_pages.dart';
import 'package:frantend/mobile/features/khata/mobile_party_detail_page.dart';
import 'package:frantend/mobile/features/khata/mobile_reminder_sheet.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// M3-S1 Khata Hub screen: `To receive` / `To pay` summary cards with aging
/// bars, segmented tabs, aging filter chips, debounced search, sort sheet,
/// offline "as of" badge, and party cards with oldest-bill/reminder/promise
/// chips and always-visible quick actions.
class MobileKhataHubView extends StatefulWidget {
  const MobileKhataHubView({
    super.key,
    required this.cubit,
    this.autoLoad = true,
    this.userAccess,
    this.onOpenParty,
    this.onRemindParty,
  });

  final KhataHubCubit cubit;
  final bool autoLoad;
  final UserAccess? userAccess;
  final void Function(PartyType type, HubRow row)? onOpenParty;
  final void Function(PartyType type, HubRow row)? onRemindParty;

  @override
  State<MobileKhataHubView> createState() => _MobileKhataHubViewState();
}

class _MobileKhataHubViewState extends State<MobileKhataHubView> {
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    if (widget.autoLoad &&
        widget.cubit.state.list == null &&
        widget.cubit.state.error == null) {
      widget.cubit.load();
    }
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent - 240) {
      widget.cubit.loadMore();
    }
  }

  Future<void> _openSortSheet(HubSort current) async {
    final picked = await showAppBottomSheet<HubSort>(
      context: context,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          AppDesignSpacing.md,
          AppDesignSpacing.sm,
          AppDesignSpacing.md,
          AppDesignSpacing.md + MediaQuery.viewPaddingOf(ctx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Sort parties',
                    style: AppDesignTypography.headlineSm,
                  ),
                ),
                AppIconCircleButton(
                  icon: AppIcons.close,
                  semanticLabel: 'Close',
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            for (final opt in const [
              (sort: HubSort.amount, label: 'Highest balance'),
              (sort: HubSort.age, label: 'Oldest bill first'),
              (sort: HubSort.name, label: 'Name (A–Z)'),
            ]) ...[
              AppCard(
                onTap: () => Navigator.of(ctx).pop(opt.sort),
                backgroundColor: current == opt.sort
                    ? AppDesignColors.primaryTint
                    : AppDesignColors.surfaceCard,
                borderColor: current == opt.sort
                    ? AppDesignColors.primary
                    : AppDesignColors.borderSubtle,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDesignSpacing.md,
                  vertical: AppDesignSpacing.md12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        opt.label,
                        style: AppDesignTypography.labelLg,
                      ),
                    ),
                    if (current == opt.sort)
                      const AppIcon(
                        AppIcons.check,
                        size: 18,
                        color: AppDesignColors.primary,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppDesignSpacing.xs),
            ],
          ],
        ),
      ),
    );
    if (picked != null && mounted) {
      widget.cubit.setSort(picked);
    }
  }

  Future<void> _handlePayOrReceive(PartyType type, HubRow row) async {
    if (type.isCustomer) {
      final ok = await MobileReceivePaymentSheet.show(
        context,
        customerId: row.id,
        customerName: row.name,
      );
      if (ok && mounted) {
        widget.cubit.refresh();
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text('Payment received from ${row.name}')),
          );
      }
      return;
    }

    final access = widget.userAccess;
    final canPay =
        access == null ||
        access.can(Perm.suppliersPaymentsCreate) ||
        access.can(Perm.suppliersLedgerPayment);
    if (!canPay) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('You do not have permission to pay suppliers.'),
          ),
        );
      return;
    }
    final ok = await MobilePaySupplierSheet.show(
      context,
      supplierId: row.id,
      supplierName: row.name,
      supplierPhone: row.phone,
    );
    if (ok && mounted) {
      widget.cubit.refresh();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Payment recorded for ${row.name}')),
        );
    }
  }

  Future<void> _handleOpenParty(PartyType type, HubRow row) async {
    if (widget.onOpenParty != null) {
      widget.onOpenParty!(type, row);
      return;
    }
    await MobilePartyDetailPage.open(
      context,
      partyType: type,
      partyId: row.id,
      partyName: row.name,
      partyPhone: row.phone,
      branchId: widget.cubit.branchId,
      userAccess: widget.userAccess,
    );
    if (mounted) widget.cubit.refresh();
  }

  Future<void> _handleRemindParty(PartyType type, HubRow row) async {
    if (widget.onRemindParty != null) {
      widget.onRemindParty!(type, row);
      return;
    }
    final sent = await MobileReminderSheet.show(
      context,
      request: MessageRequest(
        partyType: type,
        partyId: row.id,
        name: row.name,
        phone: row.phone,
        branchId: widget.cubit.branchId,
        knownDue: row.balanceOwed,
      ),
    );
    if (sent && mounted) widget.cubit.refresh();
  }

  Future<void> _openKhataSettings() async {
    await showAppBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          AppDesignSpacing.md,
          AppDesignSpacing.sm,
          AppDesignSpacing.md,
          AppDesignSpacing.md + MediaQuery.viewPaddingOf(ctx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Khata settings',
                    style: AppDesignTypography.headlineSm,
                  ),
                ),
                AppIconCircleButton(
                  icon: AppIcons.close,
                  semanticLabel: KhataUiText.close,
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            AppButton(
              label: KhataSettingsText.paymentsTitle,
              variant: AppButtonVariant.secondary,
              onPressed: () {
                Navigator.of(ctx).pop();
                MobilePaymentDetailsPage.open(context);
              },
            ),
            const SizedBox(height: AppDesignSpacing.xs),
            AppButton(
              label: KhataSettingsText.messagesTitle,
              variant: AppButtonVariant.secondary,
              onPressed: () {
                Navigator.of(ctx).pop();
                MobileKhataMessagesPage.open(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<KhataHubCubit, KhataHubState>(
      bloc: widget.cubit,
      builder: (context, state) {
        if (_searchCtrl.text != state.search && state.search.isEmpty) {
          _searchCtrl.clear();
        }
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
                  0,
                ),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _HeaderRow(
                        state: state,
                        onSettingsTap: _openKhataSettings,
                      ),
                      const SizedBox(height: AppDesignSpacing.sm),
                      _SummaryRow(
                        state: state,
                        onSelectTab: widget.cubit.setTab,
                      ),
                      const SizedBox(height: AppDesignSpacing.md12),
                      AppSegmentedTabs<PartyType>(
                        selected: state.tab,
                        onChanged: widget.cubit.setTab,
                        items: const [
                          AppSegmentedTabItem(
                            value: PartyType.customer,
                            label: KhataUiText.toReceive,
                            icon: AppIcons.khataReceive,
                          ),
                          AppSegmentedTabItem(
                            value: PartyType.supplier,
                            label: KhataUiText.toPay,
                            icon: AppIcons.khataPay,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppDesignSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: AppSearchField(
                              controller: _searchCtrl,
                              hint: 'Search name or phone',
                              onChanged: widget.cubit.setSearch,
                            ),
                          ),
                          const SizedBox(width: AppDesignSpacing.xs),
                          AppIconCircleButton(
                            icon: AppIcons.filter,
                            semanticLabel: 'Sort parties',
                            onPressed: () => _openSortSheet(state.sort),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppDesignSpacing.sm),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: _AgingFilterRow(
                  selected: state.bucket,
                  onSelect: widget.cubit.setBucket,
                ),
              ),
              const SliverToBoxAdapter(
                child: SizedBox(height: AppDesignSpacing.sm),
              ),
              ..._buildListSlivers(context, state),
              const SliverToBoxAdapter(
                child: SizedBox(height: AppDesignSpacing.lg),
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildListSlivers(BuildContext context, KhataHubState state) {
    if (state.loading && state.list == null) {
      return const [_HubSkeletonSliver()];
    }

    if (state.error != null && state.list == null) {
      return [
        SliverPadding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDesignSpacing.screenHorizontal,
          ),
          sliver: SliverToBoxAdapter(
            child: state.errorIsOffline
                ? AppEmptyState(
                    illustration: AppIllustrations.emptyLedger,
                    message: HubText.offlineNoCopy,
                    actionLabel: KhataUiText.retry,
                    onAction: widget.cubit.load,
                  )
                : AppErrorState(
                    message: AppErrorMapper.map(state.error!).message,
                    onRetry: widget.cubit.load,
                  ),
          ),
        ),
      ];
    }

    final list = state.list;
    if (list == null || list.rows.isEmpty) {
      final hasFilters = state.hasFilters;
      final emptyMsg = hasFilters
          ? '${HubText.emptyFilterTitle} · ${HubText.emptyFilterBody}'
          : state.tab.isCustomer
          ? HubText.emptyCustomersTitle
          : HubText.emptySuppliersTitle;
      return [
        SliverPadding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDesignSpacing.screenHorizontal,
          ),
          sliver: SliverToBoxAdapter(
            child: SyncReadinessBuilder(
              builder: (context, sync) => !sync.hasData && !hasFilters
                  ? AppPreparingShop(
                      state: sync,
                      title: 'Preparing your khata…',
                      message:
                          'Balances and recent entries are downloading. '
                          'This happens once.',
                      onRetry: sl.isRegistered<SyncEngine>()
                          ? () => sl<SyncEngine>().syncNow(manual: true)
                          : null,
                    )
                  : AppEmptyState(
                      illustration: AppIllustrations.emptyLedger,
                      message: emptyMsg,
                      actionLabel: hasFilters ? HubText.clearFilters : null,
                      onAction: hasFilters
                          ? () {
                              _searchCtrl.clear();
                              widget.cubit.clearFilters();
                            }
                          : null,
                    ),
            ),
          ),
        ),
      ];
    }

    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDesignSpacing.screenHorizontal,
        ),
        sliver: SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: AppDesignSpacing.xs),
            child: Text(
              HubText.shownOf(list.rows.length, list.page.total),
              style: AppDesignTypography.bodySm.tnum,
            ),
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDesignSpacing.screenHorizontal,
        ),
        sliver: SliverList.separated(
          itemCount: list.rows.length,
          separatorBuilder: (_, __) =>
              const SizedBox(height: AppDesignSpacing.sm),
          itemBuilder: (context, index) {
            final row = list.rows[index];
            return RepaintBoundary(
              child: _KhataHubPartyCard(
                type: state.tab,
                row: row,
                onTap: () => _handleOpenParty(state.tab, row),
                onPrimaryAction: () => _handlePayOrReceive(state.tab, row),
                onRemind: state.tab.isCustomer
                    ? () => _handleRemindParty(state.tab, row)
                    : null,
              ),
            );
          },
        ),
      ),
      if (state.loadingMore)
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(AppDesignSpacing.md),
            child: Center(child: CircularProgressIndicator()),
          ),
        )
      else if (state.loadMoreFailed)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(AppDesignSpacing.md),
            child: AppButton(
              label: '${HubText.loadMoreFailed} · ${KhataUiText.retry}',
              variant: AppButtonVariant.secondary,
              onPressed: widget.cubit.loadMore,
            ),
          ),
        ),
    ];
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({required this.state, required this.onSettingsTap});

  final KhataHubState state;
  final VoidCallback onSettingsTap;

  @override
  Widget build(BuildContext context) {
    final asOf = state.offlineAsOf;
    return Row(
      children: [
        Expanded(
          child: Text(HubText.title, style: AppDesignTypography.headlineMd),
        ),
        if (asOf != null)
          AppStatusPill(
            label: KhataUiText.asOf(KhataFormat.asOf(asOf)),
            tone: AppStatusTone.warning,
          )
        else if (state.supplierAllBranches && !state.tab.isCustomer)
          const AppStatusPill(label: 'All branches', tone: AppStatusTone.info),
        const SizedBox(width: AppDesignSpacing.xs),
        AppIconCircleButton(
          icon: AppIcons.settings,
          semanticLabel: 'Khata settings',
          onPressed: onSettingsTap,
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.state, required this.onSelectTab});

  final KhataHubState state;
  final ValueChanged<PartyType> onSelectTab;

  @override
  Widget build(BuildContext context) {
    final overview = state.overview?.value;
    final loading = state.loading && overview == null;

    if (loading) {
      return const Row(
        children: [
          Expanded(child: AppSkeletonBox(width: double.infinity, height: 112)),
          SizedBox(width: AppDesignSpacing.sm),
          Expanded(child: AppSkeletonBox(width: double.infinity, height: 112)),
        ],
      );
    }

    final rec = overview?.receivable ?? KhataSide.empty;
    final pay = overview?.payable ?? KhataSide.empty;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _SummarySideCard(
            title: KhataUiText.toReceive,
            countLabel: rec.known ? KhataUiText.customerCount(rec.count) : '—',
            side: rec,
            isReceivable: true,
            selected: state.tab.isCustomer,
            onTap: () => onSelectTab(PartyType.customer),
          ),
        ),
        const SizedBox(width: AppDesignSpacing.sm),
        Expanded(
          child: _SummarySideCard(
            title: KhataUiText.toPay,
            countLabel: pay.known ? KhataUiText.supplierCount(pay.count) : '—',
            side: pay,
            isReceivable: false,
            selected: !state.tab.isCustomer,
            onTap: () => onSelectTab(PartyType.supplier),
          ),
        ),
      ],
    );
  }
}

class _SummarySideCard extends StatelessWidget {
  const _SummarySideCard({
    required this.title,
    required this.countLabel,
    required this.side,
    required this.isReceivable,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String countLabel;
  final KhataSide side;
  final bool isReceivable;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = isReceivable ? AppDesignColors.jama : AppDesignColors.udhaar;
    final tint = isReceivable
        ? AppDesignColors.jamaTint
        : AppDesignColors.udhaarTint;

    return AppCard(
      onTap: onTap,
      backgroundColor: selected ? tint : AppDesignColors.surfaceCard,
      borderColor: selected ? accent : AppDesignColors.borderSubtle,
      padding: const EdgeInsets.all(AppDesignSpacing.md12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppDesignTypography.labelMd,
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              side.known ? formatPKR(side.total, hideZeroDecimals: true) : '—',
              style: AppDesignTypography.headlineSm
                  .copyWith(color: accent)
                  .tnum,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            countLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppDesignTypography.bodySm,
          ),
          const SizedBox(height: AppDesignSpacing.xs),
          AppAgingBar(
            days0to30: side.buckets[AgeBucket.upTo30].toDouble(),
            days31to60: side.buckets[AgeBucket.upTo60].toDouble(),
            days61to90: side.buckets[AgeBucket.upTo90].toDouble(),
            days90Plus: side.buckets[AgeBucket.over90].toDouble(),
          ),
        ],
      ),
    );
  }
}

class _AgingFilterRow extends StatelessWidget {
  const _AgingFilterRow({required this.selected, required this.onSelect});

  final AgeBucket? selected;
  final ValueChanged<AgeBucket?> onSelect;

  @override
  Widget build(BuildContext context) {
    return AppHorizontalFade(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: AppDesignSpacing.screenHorizontal,
        ),
        child: Row(
          children: [
            AppCategoryChip(
              label: KhataUiText.allBuckets,
              selected: selected == null,
              onTap: () => onSelect(null),
            ),
            const SizedBox(width: AppDesignSpacing.xs),
            for (final b in AgeBucket.values) ...[
              AppCategoryChip(
                label: KhataUiText.bucketLabel(b.apiValue),
                selected: selected == b,
                onTap: () => onSelect(selected == b ? null : b),
              ),
              const SizedBox(width: AppDesignSpacing.xs),
            ],
          ],
        ),
      ),
    );
  }
}

class _KhataHubPartyCard extends StatelessWidget {
  const _KhataHubPartyCard({
    required this.type,
    required this.row,
    required this.onTap,
    required this.onPrimaryAction,
    this.onRemind,
  });

  final PartyType type;
  final HubRow row;
  final VoidCallback onTap;
  final VoidCallback onPrimaryAction;
  final VoidCallback? onRemind;

  @override
  Widget build(BuildContext context) {
    final swatch = AppDesignColors.initialsSwatchFor(row.id);
    final isCustomer = type.isCustomer;
    final amountColor = isCustomer
        ? AppDesignColors.jama
        : AppDesignColors.udhaar;
    final oldestTone = switch (AgeBucket.of(row.oldestAgeDays)) {
      AgeBucket.upTo30 => AppStatusTone.positive,
      AgeBucket.upTo60 => AppStatusTone.warning,
      AgeBucket.upTo90 => AppStatusTone.warning,
      AgeBucket.over90 => AppStatusTone.danger,
    };

    final now = DateTime.now();
    final promise = row.promiseDate;
    final promiseOverdue =
        promise != null && KhataFormat.daysBetween(promise, now) > 0;

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppDesignSpacing.md12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: swatch.bg,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    KhataFormat.initials(row.name),
                    style: AppDesignTypography.labelSm.copyWith(
                      color: swatch.fg,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppDesignSpacing.md12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppDesignTypography.labelLg,
                    ),
                    if (row.phone != null && row.phone!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        row.phone!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppDesignTypography.bodySm.tnum,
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
                    formatPKR(row.balanceOwed, hideZeroDecimals: true),
                    style: AppDesignTypography.labelLg
                        .copyWith(color: amountColor)
                        .tnum,
                  ),
                  Text(
                    isCustomer ? KhataUiText.toReceive : KhataUiText.toPay,
                    style: AppDesignTypography.labelSm.copyWith(
                      color: AppDesignColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (row.oldestAgeDays > 0 ||
              row.lastReminderAt != null ||
              promise != null) ...[
            const SizedBox(height: AppDesignSpacing.sm),
            Wrap(
              spacing: AppDesignSpacing.xs,
              runSpacing: AppDesignSpacing.xs,
              children: [
                if (row.oldestAgeDays > 0)
                  AppStatusPill(
                    label: KhataUiText.oldestBill(
                      KhataFormat.days(row.oldestAgeDays),
                    ),
                    tone: oldestTone,
                  ),
                if (row.lastReminderAt != null)
                  AppStatusPill(
                    label: KhataUiText.remindedAgo(
                      KhataFormat.ago(row.lastReminderAt!, now: now),
                    ),
                    tone: AppStatusTone.info,
                  ),
                if (promise != null)
                  AppStatusPill(
                    label: promiseOverdue
                        ? KhataUiText.promisePassed(
                            KhataFormat.day(promise, now: now),
                          )
                        : KhataUiText.promised(
                            KhataFormat.day(promise, now: now),
                          ),
                    tone: promiseOverdue
                        ? AppStatusTone.danger
                        : AppStatusTone.positive,
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppDesignSpacing.sm),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: isCustomer ? 'Receive' : 'Pay',
                  leadingIcon: isCustomer
                      ? AppIcons.khataReceive
                      : AppIcons.khataPay,
                  height: 44,
                  variant: AppButtonVariant.secondary,
                  onPressed: row.balanceOwed > Decimal.zero
                      ? onPrimaryAction
                      : null,
                ),
              ),
              if (onRemind != null) ...[
                const SizedBox(width: AppDesignSpacing.xs),
                Expanded(
                  child: AppButton(
                    label: 'Remind',
                    leadingIcon: AppIcons.whatsapp,
                    height: 44,
                    variant: AppButtonVariant.ghost,
                    onPressed: onRemind,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _HubSkeletonSliver extends StatelessWidget {
  const _HubSkeletonSliver();

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDesignSpacing.screenHorizontal,
      ),
      sliver: SliverList.separated(
        itemCount: 4,
        separatorBuilder: (_, __) =>
            const SizedBox(height: AppDesignSpacing.sm),
        itemBuilder: (_, __) =>
            const AppSkeletonBox(width: double.infinity, height: 118),
      ),
    );
  }
}
