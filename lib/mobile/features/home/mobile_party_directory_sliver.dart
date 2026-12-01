import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/app_error_mapper.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/customers/presentation/cubit/customers_list_cubit.dart';
import 'package:frantend/features/customers/presentation/cubit/customers_list_state.dart';
import 'package:frantend/features/suppliers/presentation/cubit/suppliers_list_cubit.dart';
import 'package:frantend/features/suppliers/presentation/cubit/suppliers_list_state.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Lazy-scrolled supplier directory for the Home `Purchase` tab using real local data.
class MobileSuppliersSliver extends StatelessWidget {
  const MobileSuppliersSliver({
    super.key,
    required this.cubit,
    this.searchQuery = '',
    this.onTapSupplier,
  });

  final SuppliersListCubit? cubit;
  final String searchQuery;
  final ValueChanged<SupplierListRow>? onTapSupplier;

  @override
  Widget build(BuildContext context) {
    final target = cubit;
    if (target == null) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(AppDesignSpacing.screenHorizontal),
          child: AppEmptyState(
            illustration: AppIllustrations.emptyLedger,
            message: 'Sign in to load suppliers and payable balances.',
          ),
        ),
      );
    }

    return BlocBuilder<SuppliersListCubit, SuppliersListState>(
      bloc: target,
      builder: (context, state) {
        return switch (state) {
          SuppliersListInitial() || SuppliersListLoading() =>
            const _DirectorySkeletonSliver(),
          SuppliersListError(:final message) => SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
              child: AppErrorState(
                message: AppErrorMapper.map(ServerFailure(message)).message,
                onRetry: target.load,
              ),
            ),
          ),
          SuppliersListLoaded(:final filteredItems) =>
            filteredItems.isEmpty
                ? SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(
                        AppDesignSpacing.screenHorizontal,
                      ),
                      child: AppEmptyState(
                        illustration: AppIllustrations.emptyLedger,
                        message: searchQuery.trim().isNotEmpty
                            ? 'No suppliers match "$searchQuery".'
                            : 'No suppliers saved on this device yet.',
                        actionLabel: 'Refresh',
                        onAction: target.refresh,
                      ),
                    ),
                  )
                : SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDesignSpacing.screenHorizontal,
                    ),
                    sliver: SliverList.separated(
                      itemCount: filteredItems.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppDesignSpacing.sm),
                      itemBuilder: (_, index) {
                        final row = filteredItems[index];
                        return _PartyDirectoryTile(
                          id: row.supplier.id,
                          name: row.supplier.name,
                          subtitle:
                              row.supplier.phone ??
                              row.supplier.city ??
                              'Supplier',
                          balanceRaw: row.balance,
                          balanceLoading: row.balanceLoading,
                          positiveLabel: 'To pay',
                          positiveIsDanger: true,
                          onTap: onTapSupplier == null
                              ? null
                              : () => onTapSupplier!(row),
                        );
                      },
                    ),
                  ),
        };
      },
    );
  }
}

/// Lazy-scrolled customer directory for the Home `Customers` tab using real local data.
class MobileCustomersSliver extends StatelessWidget {
  const MobileCustomersSliver({
    super.key,
    required this.cubit,
    this.searchQuery = '',
    this.onTapCustomer,
  });

  final CustomersListCubit? cubit;
  final String searchQuery;
  final ValueChanged<CustomerListRow>? onTapCustomer;

  @override
  Widget build(BuildContext context) {
    final target = cubit;
    if (target == null) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(AppDesignSpacing.screenHorizontal),
          child: AppEmptyState(
            illustration: AppIllustrations.emptyLedger,
            message: 'Sign in to load customers and udhaar balances.',
          ),
        ),
      );
    }

    return BlocBuilder<CustomersListCubit, CustomersListState>(
      bloc: target,
      builder: (context, state) {
        return switch (state) {
          CustomersListInitial() || CustomersListLoading() =>
            const _DirectorySkeletonSliver(),
          CustomersListError(:final message) => SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
              child: AppErrorState(
                message: AppErrorMapper.map(ServerFailure(message)).message,
                onRetry: target.load,
              ),
            ),
          ),
          CustomersListLoaded(:final filteredItems) =>
            filteredItems.isEmpty
                ? SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(
                        AppDesignSpacing.screenHorizontal,
                      ),
                      child: AppEmptyState(
                        illustration: AppIllustrations.emptyLedger,
                        message: searchQuery.trim().isNotEmpty
                            ? 'No customers match "$searchQuery".'
                            : 'No customers saved on this device yet.',
                        actionLabel: 'Refresh',
                        onAction: target.refresh,
                      ),
                    ),
                  )
                : SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDesignSpacing.screenHorizontal,
                    ),
                    sliver: SliverList.separated(
                      itemCount: filteredItems.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppDesignSpacing.sm),
                      itemBuilder: (_, index) {
                        final row = filteredItems[index];
                        return _PartyDirectoryTile(
                          id: row.customer.id,
                          name: row.customer.name,
                          subtitle: row.customer.phone ?? 'Customer',
                          balanceRaw: row.balance,
                          balanceLoading: row.balanceLoading,
                          positiveLabel: 'To receive',
                          positiveIsDanger: false,
                          onTap: onTapCustomer == null
                              ? null
                              : () => onTapCustomer!(row),
                        );
                      },
                    ),
                  ),
        };
      },
    );
  }
}

class _DirectorySkeletonSliver extends StatelessWidget {
  const _DirectorySkeletonSliver();

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDesignSpacing.screenHorizontal,
      ),
      sliver: SliverList.separated(
        itemCount: 5,
        separatorBuilder: (_, __) => const SizedBox(height: AppDesignSpacing.sm),
        itemBuilder: (_, __) => Container(
          height: 68,
          padding: const EdgeInsets.all(AppDesignSpacing.md12),
          decoration: BoxDecoration(
            color: AppDesignColors.surfaceCard,
            borderRadius: AppDesignRadii.cardRadius,
            border: AppDesignElevation.cardBorder,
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
                    AppSkeletonBox(width: 140, height: 14, radius: 6),
                    SizedBox(height: 6),
                    AppSkeletonBox(width: 90, height: 12, radius: 6),
                  ],
                ),
              ),
              AppSkeletonBox(width: 72, height: 16, radius: 6),
            ],
          ),
        ),
      ),
    );
  }
}

class _PartyDirectoryTile extends StatelessWidget {
  const _PartyDirectoryTile({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.balanceRaw,
    required this.balanceLoading,
    required this.positiveLabel,
    required this.positiveIsDanger,
    this.onTap,
  });

  final String id;
  final String name;
  final String subtitle;
  final String? balanceRaw;
  final bool balanceLoading;
  final String positiveLabel;
  final bool positiveIsDanger;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final swatch = AppDesignColors.initialsSwatchFor(id);
    final initials = _initialsFor(name);
    final parsed = Decimal.tryParse(balanceRaw ?? '');
    final hasPositive = parsed != null && parsed > Decimal.zero;
    final hasAdvance = parsed != null && parsed < Decimal.zero;

    final balanceColor = hasPositive
        ? (positiveIsDanger ? AppDesignColors.udhaar : AppDesignColors.jama)
        : hasAdvance
        ? AppDesignColors.info
        : AppDesignColors.textSecondary;
    final balanceText = balanceLoading
        ? '…'
        : parsed == null
        ? '—'
        : parsed == Decimal.zero
        ? 'Settled'
        : formatPKR(parsed.abs(), hideZeroDecimals: true);

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDesignSpacing.md12,
        vertical: AppDesignSpacing.md12,
      ),
      onTap: onTap,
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
                initials,
                style: AppDesignTypography.labelMd.copyWith(color: swatch.fg),
              ),
            ),
          ),
          const SizedBox(width: AppDesignSpacing.md12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppDesignTypography.labelMd,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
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
                balanceText,
                style: AppDesignTypography.currencyRow
                    .copyWith(color: balanceColor)
                    .tnum,
              ),
              if (hasPositive)
                Text(
                  positiveLabel,
                  style: AppDesignTypography.bodySm.copyWith(
                    color: balanceColor,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static String _initialsFor(String raw) {
    final parts = raw
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      final s = parts.first;
      return (s.length >= 2 ? s.substring(0, 2) : s).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }
}
