import 'package:decimal/decimal.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/sync/sync_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/app_error_mapper.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/session/access_cubit.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/customers/presentation/cubit/customers_list_cubit.dart';
import 'package:frantend/features/customers/presentation/cubit/customers_list_state.dart';
import 'package:frantend/features/khata/domain/party_type.dart';
import 'package:frantend/features/suppliers/presentation/cubit/suppliers_list_cubit.dart';
import 'package:frantend/features/suppliers/presentation/cubit/suppliers_list_state.dart';
import 'package:frantend/mobile/features/khata/mobile_party_detail_page.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Shared directory UI for Home's `Purchase` (Suppliers) and `Customers` tabs,
/// backed by real [SuppliersListCubit] and [CustomersListCubit].
class MobileHomePartiesBody extends StatelessWidget {
  const MobileHomePartiesBody.suppliers({
    super.key,
    required SuppliersListCubit cubit,
    required this.headerTop,
    required this.searchController,
  }) : _isSuppliers = true,
       _suppliersCubit = cubit,
       _customersCubit = null;

  const MobileHomePartiesBody.customers({
    super.key,
    required CustomersListCubit cubit,
    required this.headerTop,
    required this.searchController,
  }) : _isSuppliers = false,
       _suppliersCubit = null,
       _customersCubit = cubit;

  final bool _isSuppliers;
  final SuppliersListCubit? _suppliersCubit;
  final CustomersListCubit? _customersCubit;
  final Widget headerTop;
  final TextEditingController searchController;

  @override
  Widget build(BuildContext context) {
    if (_isSuppliers && _suppliersCubit != null) {
      return BlocBuilder<SuppliersListCubit, SuppliersListState>(
        bloc: _suppliersCubit,
        builder: (context, state) {
          return switch (state) {
            SuppliersListInitial() || SuppliersListLoading() => _PartyShell(
              headerTop: headerTop,
              searchHint: 'Search suppliers',
              searchController: searchController,
              onSearchChanged: _suppliersCubit.search,
              bodySliver: const _PartySkeletonSliver(),
            ),
            SuppliersListError(:final message) => _PartyShell(
              headerTop: headerTop,
              searchHint: 'Search suppliers',
              searchController: searchController,
              onSearchChanged: _suppliersCubit.search,
              bodySliver: SliverPadding(
                padding: const EdgeInsets.all(
                  AppDesignSpacing.screenHorizontal,
                ),
                sliver: SliverToBoxAdapter(
                  child: _PreparingOr(
                    ready: (sync) => sync.suppliersReady,
                    who: 'suppliers',
                    child: AppErrorState(
                      message: AppErrorMapper.map(
                        ServerFailure(message),
                      ).message,
                      onRetry: _suppliersCubit.load,
                    ),
                  ),
                ),
              ),
            ),
            SuppliersListLoaded(:final filteredItems) => _PartyShell(
              headerTop: headerTop,
              searchHint: 'Search suppliers',
              searchController: searchController,
              onSearchChanged: _suppliersCubit.search,
              bodySliver: filteredItems.isEmpty
                  ? SliverPadding(
                      padding: const EdgeInsets.all(
                        AppDesignSpacing.screenHorizontal,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: _PreparingOr(
                          ready: (sync) =>
                              sync.suppliersReady ||
                              (state.searchQuery?.isNotEmpty ?? false),
                          who: 'suppliers',
                          child: AppEmptyState(
                            illustration: AppIllustrations.emptyLedger,
                            message: (state.searchQuery?.isNotEmpty ?? false)
                                ? 'No suppliers match your search.'
                                : 'No suppliers added yet.',
                            actionLabel:
                                (state.searchQuery?.isNotEmpty ?? false)
                                ? 'Clear search'
                                : null,
                            onAction: (state.searchQuery?.isNotEmpty ?? false)
                                ? () {
                                    searchController.clear();
                                    _suppliersCubit.search('');
                                  }
                                : null,
                          ),
                        ),
                      ),
                    )
                  : _PartyListSliver(
                      rows: [
                        for (final row in filteredItems)
                          _PartyRowData(
                            id: row.supplier.id,
                            name: row.supplier.name,
                            phone: row.supplier.phone,
                            subtitle: _partySubtitle(
                              row.supplier.phone,
                              row.supplier.city,
                            ),
                            balance: row.balance,
                            balanceLoading: row.balanceLoading,
                            isSupplier: true,
                          ),
                      ],
                      onTapItem: (item) => _onTapSupplier(context, item),
                    ),
            ),
          };
        },
      );
    }

    if (!_isSuppliers && _customersCubit != null) {
      return BlocBuilder<CustomersListCubit, CustomersListState>(
        bloc: _customersCubit,
        builder: (context, state) {
          return switch (state) {
            CustomersListInitial() || CustomersListLoading() => _PartyShell(
              headerTop: headerTop,
              searchHint: 'Search customers',
              searchController: searchController,
              onSearchChanged: _customersCubit.search,
              bodySliver: const _PartySkeletonSliver(),
            ),
            CustomersListError(:final message) => _PartyShell(
              headerTop: headerTop,
              searchHint: 'Search customers',
              searchController: searchController,
              onSearchChanged: _customersCubit.search,
              bodySliver: SliverPadding(
                padding: const EdgeInsets.all(
                  AppDesignSpacing.screenHorizontal,
                ),
                sliver: SliverToBoxAdapter(
                  child: _PreparingOr(
                    ready: (sync) => sync.catalogReady,
                    who: 'customers',
                    child: AppErrorState(
                      message: AppErrorMapper.map(
                        ServerFailure(message),
                      ).message,
                      onRetry: _customersCubit.load,
                    ),
                  ),
                ),
              ),
            ),
            CustomersListLoaded(:final filteredItems) => _PartyShell(
              headerTop: headerTop,
              searchHint: 'Search customers',
              searchController: searchController,
              onSearchChanged: _customersCubit.search,
              bodySliver: filteredItems.isEmpty
                  ? SliverPadding(
                      padding: const EdgeInsets.all(
                        AppDesignSpacing.screenHorizontal,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: _PreparingOr(
                          ready: (sync) =>
                              sync.catalogReady ||
                              (state.searchQuery?.isNotEmpty ?? false),
                          who: 'customers',
                          child: AppEmptyState(
                            illustration: AppIllustrations.emptyLedger,
                            message: (state.searchQuery?.isNotEmpty ?? false)
                                ? 'No customers match your search.'
                                : 'No customers added yet.',
                            actionLabel:
                                (state.searchQuery?.isNotEmpty ?? false)
                                ? 'Clear search'
                                : null,
                            onAction: (state.searchQuery?.isNotEmpty ?? false)
                                ? () {
                                    searchController.clear();
                                    _customersCubit.search('');
                                  }
                                : null,
                          ),
                        ),
                      ),
                    )
                  : _PartyListSliver(
                      rows: [
                        for (final row in filteredItems)
                          _PartyRowData(
                            id: row.customer.id,
                            name: row.customer.name,
                            phone: row.customer.phone,
                            subtitle: _partySubtitle(
                              row.customer.phone,
                              row.customer.city,
                            ),
                            balance: row.balance,
                            balanceLoading: row.balanceLoading,
                            isSupplier: false,
                          ),
                      ],
                      onTapItem: (item) => _onTapCustomer(context, item),
                    ),
            ),
          };
        },
      );
    }

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: headerTop),
        SliverPadding(
          padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
          sliver: SliverToBoxAdapter(
            child: AppEmptyState(
              illustration: AppIllustrations.emptyLedger,
              message:
                  AppLocalizations.of(context)?.offlineBannerText ??
                  'Directory available once session loads.',
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _onTapSupplier(BuildContext context, _PartyRowData item) async {
    final access = context.read<AccessCubit?>()?.state.access;
    await MobilePartyDetailPage.open(
      context,
      partyType: PartyType.supplier,
      partyId: item.id,
      partyName: item.name,
      partyPhone: item.phone,
      userAccess: access,
    );
    if (context.mounted) _suppliersCubit?.load();
  }

  Future<void> _onTapCustomer(BuildContext context, _PartyRowData item) async {
    final access = context.read<AccessCubit?>()?.state.access;
    await MobilePartyDetailPage.open(
      context,
      partyType: PartyType.customer,
      partyId: item.id,
      partyName: item.name,
      partyPhone: item.phone,
      userAccess: access,
    );
    if (context.mounted) _customersCubit?.load();
  }

  static String _partySubtitle(String? phone, String? city) {
    final p = phone?.trim() ?? '';
    final c = city?.trim() ?? '';
    if (p.isNotEmpty && c.isNotEmpty) return '$p · $c';
    if (p.isNotEmpty) return p;
    if (c.isNotEmpty) return c;
    return 'No phone saved';
  }
}

class _PartyShell extends StatelessWidget {
  const _PartyShell({
    required this.headerTop,
    required this.searchHint,
    required this.searchController,
    required this.onSearchChanged,
    required this.bodySliver,
  });

  final Widget headerTop;
  final String searchHint;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final Widget bodySliver;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDesignSpacing.screenHorizontal,
              AppDesignSpacing.xs,
              AppDesignSpacing.screenHorizontal,
              AppDesignSpacing.sm,
            ),
            child: Column(
              children: [
                headerTop,
                AppSearchField(
                  hint: searchHint,
                  controller: searchController,
                  onChanged: onSearchChanged,
                ),
              ],
            ),
          ),
        ),
        bodySliver,
        const SliverToBoxAdapter(child: SizedBox(height: AppDesignSpacing.lg)),
      ],
    );
  }
}

/// [child] once the parties are on this device; until then (first download
/// still running) "Preparing your shop" over skeleton rows.
class _PreparingOr extends StatelessWidget {
  const _PreparingOr({
    required this.ready,
    required this.who,
    required this.child,
  });

  final bool Function(SyncEngineState sync) ready;
  final String who;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SyncReadinessBuilder(
      builder: (context, sync) => ready(sync)
          ? child
          : AppPreparingShop(
              state: sync,
              message:
                  'Downloading your $who. This happens once; after '
                  'that everything opens instantly.',
              onRetry: sl.isRegistered<SyncEngine>()
                  ? () => sl<SyncEngine>().syncNow(manual: true)
                  : null,
            ),
    );
  }
}

class _PartySkeletonSliver extends StatelessWidget {
  const _PartySkeletonSliver();

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDesignSpacing.screenHorizontal,
      ),
      sliver: SliverList.separated(
        itemCount: 5,
        separatorBuilder: (_, __) =>
            const SizedBox(height: AppDesignSpacing.sm),
        itemBuilder: (_, __) => Container(
          height: 68,
          padding: const EdgeInsets.all(AppDesignSpacing.md12),
          decoration: BoxDecoration(
            color: AppDesignColors.surfaceCard,
            borderRadius: AppDesignRadii.cardRadius,
            border: Border.all(color: AppDesignColors.borderSubtle),
          ),
          child: const Row(
            children: [
              AppSkeletonBox(width: 40, height: 40, radius: 20),
              SizedBox(width: AppDesignSpacing.md12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppSkeletonBox(width: 140, height: 14),
                    SizedBox(height: 6),
                    AppSkeletonBox(width: 96, height: 12),
                  ],
                ),
              ),
              AppSkeletonBox(width: 68, height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _PartyRowData {
  const _PartyRowData({
    required this.id,
    required this.name,
    this.phone,
    required this.subtitle,
    required this.balance,
    required this.balanceLoading,
    required this.isSupplier,
  });

  final String id;
  final String name;
  final String? phone;
  final String subtitle;
  final String? balance;
  final bool balanceLoading;
  final bool isSupplier;
}

class _PartyListSliver extends StatelessWidget {
  const _PartyListSliver({required this.rows, required this.onTapItem});

  final List<_PartyRowData> rows;
  final ValueChanged<_PartyRowData> onTapItem;

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDesignSpacing.screenHorizontal,
      ),
      sliver: SliverList.separated(
        itemCount: rows.length,
        separatorBuilder: (_, __) =>
            const SizedBox(height: AppDesignSpacing.sm),
        itemBuilder: (_, i) {
          final item = rows[i];
          final swatch = AppDesignColors.initialsSwatchFor(item.id);
          final parsed = Decimal.tryParse(item.balance ?? '');
          final isZero = parsed == null || parsed == Decimal.zero;
          final balanceText = item.balanceLoading
              ? '…'
              : parsed == null
              ? (item.balance ?? '—')
              : formatPKR(parsed.abs(), hideZeroDecimals: true);
          final directionLabel = isZero
              ? 'Settled'
              : item.isSupplier
              ? 'To pay'
              : 'To receive';
          final amountColor = isZero
              ? AppDesignColors.textSecondary
              : item.isSupplier
              ? AppDesignColors.udhaar
              : AppDesignColors.jama;

          return RepaintBoundary(
            child: AppCard(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDesignSpacing.md12,
                vertical: 10,
              ),
              onTap: () => onTapItem(item),
              child: Row(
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
                        _initials(item.name),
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
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppDesignTypography.labelMd,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppDesignTypography.bodySm.tnum,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppDesignSpacing.sm),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        balanceText,
                        style: AppDesignTypography.labelMd
                            .copyWith(color: amountColor)
                            .tnum,
                      ),
                      Text(
                        directionLabel,
                        style: AppDesignTypography.labelSm.copyWith(
                          color: AppDesignColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  static String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first
          .substring(0, parts.first.length >= 2 ? 2 : 1)
          .toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }
}
