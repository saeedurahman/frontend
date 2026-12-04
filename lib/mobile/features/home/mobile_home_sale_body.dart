import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/app_error_mapper.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/session/access_cubit.dart';
import 'package:frantend/core/sync/sync_engine.dart';
import 'package:frantend/core/tax/tax_settings.dart';
import 'package:frantend/core/utils/decimal_utils.dart';
import 'package:frantend/features/pos/domain/utils/tax_rate_resolver.dart';
import 'package:frantend/features/pos/presentation/cubit/customer_picker_cubit.dart';
import 'package:frantend/features/pos/presentation/cubit/pos_cubit.dart';
import 'package:frantend/features/pos/presentation/cubit/pos_state.dart';
import 'package:frantend/features/products/data/models/product_list_item_model.dart';
import 'package:frantend/mobile/features/pos/camera_barcode_scanner_service.dart';
import 'package:frantend/mobile/features/pos/mobile_cart_sheet.dart';
import 'package:frantend/mobile/features/pos/mobile_customer_picker_sheet.dart';
import 'package:frantend/mobile/features/pos/mobile_held_orders_sheet.dart';
import 'package:frantend/mobile/features/pos/mobile_payment_sheet.dart';
import 'package:frantend/mobile/features/pos/mobile_pos_add_helper.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:frantend/shared/widgets/permission_gate.dart';

/// Virtualized POS Sale catalog + shift row + Add-item quantity calculator +
/// floating real-cart dock + M2-S2 Cart/Barcode/Hold/Payment flows backed by [PosCubit].
class MobileHomeSaleBody extends StatelessWidget {
  const MobileHomeSaleBody({
    super.key,
    required this.posCubit,
    required this.headerTop,
    required this.searchController,
    required this.isGrid,
    required this.columns,
    required this.counterName,
    required this.onToggleViewMode,
    this.userAccess,
    this.customerPickerCubit,
    this.onBarcodeTap,
    this.onChangeCustomer,
    this.onReviewCart,
    this.onViewSalesHistory,
  });

  final PosCubit posCubit;
  final Widget headerTop;
  final TextEditingController searchController;
  final bool isGrid;
  final int columns;
  final String counterName;
  final VoidCallback onToggleViewMode;
  final UserAccess? userAccess;
  final CustomerPickerCubit? customerPickerCubit;
  final VoidCallback? onBarcodeTap;
  final VoidCallback? onChangeCustomer;
  final VoidCallback? onReviewCart;
  final VoidCallback? onViewSalesHistory;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textScale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(
      1.0,
      2.0,
    );

    return BlocBuilder<PosCubit, PosState>(
      bloc: posCubit,
      builder: (_, state) {
        final hasCart = state.cartItems.isNotEmpty;
        final scrollBottomPadding =
            (hasCart
                ? AppStickyCartDock.reservedBottomScrollPadding
                : AppDesignSpacing.lg) +
            (14 * (textScale - 1));

        final categoryLabels = [
          'All Products',
          for (final cat in state.categories) cat.name,
        ];
        final selectedIndex = state.selectedCategoryId == null
            ? 0
            : (state.categories.indexWhere(
                    (c) => c.id == state.selectedCategoryId,
                  ) +
                  1);

        final shiftRegisterName = _resolveRegisterName(state, counterName);
        final cartItemCount = _cartDisplayItemCount(state);

        return Stack(
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification.metrics.extentAfter < 360 &&
                    state.hasMoreProducts &&
                    !state.isLoadingMoreProducts &&
                    !state.isLoadingProducts) {
                  unawaited(posCubit.loadMoreProducts());
                }
                return false;
              },
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: AppDesignSpacing.xs),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppDesignSpacing.screenHorizontal,
                            ),
                            child: Column(
                              children: [
                                headerTop,
                                AppSearchField(
                                  hint:
                                      l10n?.searchProductHint ??
                                      'Search or scan',
                                  controller: searchController,
                                  onChanged: (q) {
                                    posCubit.setSearchQueryImmediate(q);
                                    posCubit.searchProducts(q);
                                  },
                                  isGridMode: isGrid,
                                  onBarcodeTap:
                                      onBarcodeTap ??
                                      () => MobileCameraScannerSheet.show(
                                        context,
                                        posCubit: posCubit,
                                        onReviewCart: () =>
                                            _openCartSheet(context),
                                        onSearchCode: (code) {
                                          searchController.text = code;
                                          posCubit.setSearchQueryImmediate(
                                            code,
                                          );
                                          posCubit.searchProducts(code);
                                        },
                                      ),
                                  onToggleViewMode: onToggleViewMode,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          AppCategoryChipRow(
                            categories: categoryLabels,
                            selectedIndex: selectedIndex < 0
                                ? 0
                                : selectedIndex,
                            onSelected: (i) {
                              final nextId = i == 0
                                  ? null
                                  : state.categories[i - 1].id;
                              posCubit.selectCategory(nextId);
                            },
                          ),
                          const SizedBox(height: 4),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppDesignSpacing.screenHorizontal,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: AppShiftStatusRow(
                                    counterName: shiftRegisterName,
                                    isOpen: state.activeShift != null,
                                    isChecking: state.isCheckingShift,
                                  ),
                                ),
                                if (state.heldOrders.isNotEmpty)
                                  GestureDetector(
                                    onTap: () => MobileHeldOrdersSheet.show(
                                      context,
                                      posCubit: posCubit,
                                    ),
                                    child: AppStatusPill(
                                      label:
                                          'Held (${state.heldOrders.length})',
                                      tone: AppStatusTone.info,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppDesignSpacing.sm),
                        ],
                      ),
                    ),
                  ),
                  ..._buildCatalogSlivers(
                    context: context,
                    state: state,
                    textScale: textScale,
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      AppDesignSpacing.screenHorizontal,
                      AppDesignSpacing.md12,
                      AppDesignSpacing.screenHorizontal,
                      scrollBottomPadding,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        children: [
                          if (state.isLoadingMoreProducts)
                            const Padding(
                              padding: EdgeInsets.only(
                                bottom: AppDesignSpacing.md12,
                              ),
                              child: Center(
                                child: SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                            ),
                          AppCustomerQuickBar(
                            customerName: state.selectedCustomer?.name,
                            onChangeTap:
                                onChangeCustomer ??
                                () => _pickCustomer(context, state),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (hasCart)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: AppStickyCartDock(
                  itemCount: cartItemCount,
                  totalAmount: state.displayGrandTotal.toDouble(),
                  onReviewTap: onReviewCart ?? () => _openCartSheet(context),
                ),
              ),
          ],
        );
      },
    );
  }

  List<Widget> _buildCatalogSlivers({
    required BuildContext context,
    required PosState state,
    required double textScale,
  }) {
    final hasFilter =
        state.productSearchQuery.trim().isNotEmpty ||
        state.selectedCategoryId != null;

    // Nothing to show yet: while the first download is still bringing the
    // catalog this is "Preparing your shop", never "No products". The grid
    // re-reads by itself as soon as the products land.
    if (state.products.isEmpty && !hasFilter) {
      return [
        SliverPadding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDesignSpacing.screenHorizontal,
          ),
          sliver: SliverToBoxAdapter(
            child: SyncReadinessBuilder(
              builder: (context, sync) {
                if (!sync.catalogReady) {
                  return AppPreparingShop(
                    state: sync,
                    skeleton: const AppProductGridSkeleton(),
                    onRetry: sl.isRegistered<SyncEngine>()
                        ? () => sl<SyncEngine>().syncNow(manual: true)
                        : null,
                  );
                }
                if (state.isLoadingProducts) {
                  return const AppProductGridSkeleton();
                }
                if (state.productsError != null) {
                  return AppErrorState(
                    message: AppErrorMapper.map(
                      ServerFailure(state.productsError!),
                    ).message,
                    onRetry: posCubit.retryProducts,
                  );
                }
                return const AppEmptyState(
                  key: Key('home-no-products'),
                  illustration: AppIllustrations.emptyCatalog,
                  message: 'No products in this branch yet.',
                );
              },
            ),
          ),
        ),
      ];
    }

    if (state.isLoadingProducts && state.products.isEmpty) {
      return const [
        SliverPadding(
          padding: EdgeInsets.symmetric(
            horizontal: AppDesignSpacing.screenHorizontal,
          ),
          sliver: SliverToBoxAdapter(child: AppProductGridSkeleton()),
        ),
      ];
    }

    if (state.productsError != null && state.products.isEmpty) {
      final mapped = AppErrorMapper.map(ServerFailure(state.productsError!));
      return [
        SliverPadding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDesignSpacing.screenHorizontal,
          ),
          sliver: SliverToBoxAdapter(
            child: AppErrorState(
              message: mapped.message,
              onRetry: posCubit.retryProducts,
            ),
          ),
        ),
      ];
    }

    if (state.products.isEmpty) {
      return [
        SliverPadding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDesignSpacing.screenHorizontal,
          ),
          sliver: SliverToBoxAdapter(
            child: AppEmptyState(
              illustration: AppIllustrations.emptyCatalog,
              message: 'No products match this search or category.',
              actionLabel: 'Clear filters',
              onAction: () {
                searchController.clear();
                posCubit.setSearchQueryImmediate('');
                posCubit.selectCategory(null);
              },
            ),
          ),
        ),
      ];
    }

    final products = state.products;

    if (isGrid) {
      final screenW = MediaQuery.sizeOf(context).width;
      final totalGaps = (columns - 1) * AppDesignSpacing.sm;
      final cardWidth = (screenW - 32 - totalGaps) / columns;
      final thumbSize = columns == 2
          ? 96.0
          : (cardWidth - 18).clamp(72.0, 96.0);
      final extent = AppProductGridCard.gridExtent(
        imageSize: thumbSize,
        textScale: textScale,
      );

      return [
        SliverPadding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDesignSpacing.screenHorizontal,
          ),
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: AppDesignSpacing.sm,
              mainAxisSpacing: AppDesignSpacing.sm,
              mainAxisExtent: extent,
            ),
            delegate: SliverChildBuilderDelegate(
              (_, i) {
                final item = products[i];
                final price = posCubit.getDisplayPrice(item.id);
                final stock = _parseStock(posCubit.getDisplayStock(item.id));
                return RepaintBoundary(
                  child: AppProductGridCard(
                    productId: item.id,
                    category: item.categoryName,
                    name: item.name,
                    price: price?.toDouble() ?? 0,
                    stockLabel: stock.label,
                    isLowStock: stock.isLow,
                    imageUrl: item.imageUrl,
                    imageSize: thumbSize,
                    onTapCard: () => _openQtySheet(context, state, item),
                    onQuickAdd: () => unawaited(
                      MobilePosAddHelper.add(
                        context,
                        posCubit,
                        item,
                        qty: Decimal.one,
                      ),
                    ),
                  ),
                );
              },
              childCount: products.length,
              addAutomaticKeepAlives: false,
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
        sliver: SliverList.separated(
          itemCount: products.length,
          separatorBuilder: (_, __) =>
              const SizedBox(height: AppDesignSpacing.sm),
          itemBuilder: (_, i) {
            final item = products[i];
            final price = posCubit.getDisplayPrice(item.id);
            final stock = _parseStock(posCubit.getDisplayStock(item.id));
            return RepaintBoundary(
              child: AppProductListTile(
                productId: item.id,
                category: item.categoryName,
                name: item.name,
                pack: item.nameSecondary,
                price: price?.toDouble() ?? 0,
                stockLabel: stock.label,
                isLowStock: stock.isLow,
                imageUrl: item.imageUrl,
                onTapRow: () => _openQtySheet(context, state, item),
                onQuickAdd: () => unawaited(
                  MobilePosAddHelper.add(
                    context,
                    posCubit,
                    item,
                    qty: Decimal.one,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ];
  }

  Future<void> _openQtySheet(
    BuildContext context,
    PosState state,
    ProductListItemModel product,
  ) async {
    final unitPrice = posCubit.getDisplayPrice(product.id) ?? Decimal.zero;
    if (unitPrice <= Decimal.zero) {
      await MobilePosAddHelper.add(
        context,
        posCubit,
        product,
        qty: Decimal.one,
      );
      return;
    }

    final stock = _parseStock(posCubit.getDisplayStock(product.id));
    final taxRate = TaxRateResolver.forProduct(
      tax: TaxSettingsHolder.current,
      taxExempt: product.isTaxExempt,
      ownRateId: product.taxRateId,
      rates: state.taxRates,
      defaultRate: state.defaultTaxRate,
    );
    final ratePercent = double.tryParse(taxRate?.rate ?? '') ?? 0;

    if (!context.mounted) return;
    await showAppBottomSheet<void>(
      context: context,
      builder: (sheetCtx) => AppQuantityCalculatorSheet(
        productId: product.id,
        category: product.categoryName,
        productName: product.name,
        unitPrice: unitPrice,
        unitLabel: product.nameSecondary,
        stockText: '${stock.rawNumber} in stock',
        imageUrl: product.imageUrl,
        taxRatePercent: ratePercent,
        taxLabel: taxRate?.name,
        taxInclusive: TaxSettingsHolder.current.inclusive,
        onConfirm: (qty) {
          Navigator.of(sheetCtx).pop();
          unawaited(
            MobilePosAddHelper.add(context, posCubit, product, qty: qty),
          );
        },
      ),
    );
  }

  bool _can(BuildContext context, String permKey) {
    final override = userAccess;
    if (override != null) return override.can(permKey);
    if (sl.isRegistered<AccessCubit>()) {
      return sl<AccessCubit>().state.can(permKey);
    }
    return hasPermission(context, permKey);
  }

  Future<void> _pickCustomer(BuildContext context, PosState state) async {
    final selection = await MobileCustomerPickerSheet.show(
      context,
      cubit: customerPickerCubit,
      selectedCustomerId: state.selectedCustomer?.id,
      canSeeBalances: _can(context, Perm.customersBalanceView),
    );
    if (!context.mounted || selection == null) return;
    switch (selection) {
      case MobileWalkInSelected():
        await posCubit.selectCustomer(null);
      case MobileCustomerSelected(:final customer):
        await posCubit.selectCustomer(customer);
    }
  }

  Future<void> _openCartSheet(BuildContext context) async {
    await MobileCartSheet.show(
      context,
      posCubit: posCubit,
      userAccess: userAccess,
      customerPickerCubit: customerPickerCubit,
      onSaleCompleted: (rawSale) {
        if (!context.mounted) return;
        unawaited(
          MobileSaleCompleteSheet.show(
            context,
            sale: rawSale,
            onViewSalesHistory: onViewSalesHistory,
          ),
        );
      },
    );
  }

  static String _resolveRegisterName(PosState state, String fallback) {
    final activeId =
        state.activeShift?.cashRegisterId ?? state.selectedRegisterId;
    if (activeId != null) {
      for (final r in state.registers) {
        if (r.id == activeId && r.name.trim().isNotEmpty) {
          return r.name.trim();
        }
      }
    }
    return fallback;
  }

  static int _cartDisplayItemCount(PosState state) => state.cartItems.length;

  static _StockDisplay _parseStock(String? rawStock) {
    final parsed = Decimal.tryParse(rawStock ?? '');
    if (parsed == null) {
      return const _StockDisplay(label: '—', rawNumber: '0', isLow: false);
    }
    final formatted = parsed == parsed.truncate()
        ? parsed.toBigInt().toString()
        : DecimalUtils.format(parsed, fractionDigits: 2);
    final isLow = parsed <= Decimal.fromInt(5);
    return _StockDisplay(
      label: isLow ? 'Low · $formatted' : formatted,
      rawNumber: formatted,
      isLow: isLow,
    );
  }
}

class _StockDisplay {
  const _StockDisplay({
    required this.label,
    required this.rawNumber,
    required this.isLow,
  });

  final String label;
  final String rawNumber;
  final bool isLow;
}
