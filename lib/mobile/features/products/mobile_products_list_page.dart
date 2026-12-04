import 'dart:async';

import 'package:frantend/core/utils/image_urls.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/features/products/data/models/product_list_item_model.dart';
import 'package:frantend/features/products/presentation/cubit/brands_cubit.dart';
import 'package:frantend/features/products/presentation/cubit/brands_state.dart';
import 'package:frantend/features/products/presentation/cubit/categories_cubit.dart';
import 'package:frantend/features/products/presentation/cubit/categories_state.dart';
import 'package:frantend/features/products/presentation/cubit/products_list_cubit.dart';
import 'package:frantend/features/products/presentation/cubit/products_list_state.dart';
import 'package:frantend/mobile/features/products/mobile_price_lists_page.dart';
import 'package:frantend/mobile/features/products/mobile_product_detail_page.dart';
import 'package:frantend/mobile/features/products/mobile_product_form_page.dart';
import 'package:frantend/mobile/features/products/mobile_product_import_page.dart';
import 'package:frantend/mobile/features/products/mobile_quick_add_page.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// M5-S1 Products catalog list screen (search, category/brand filters,
/// status chips, grid/list toggle, infinite scroll, `"Not synced yet"` badges).
class MobileProductsListPage extends StatefulWidget {
  const MobileProductsListPage({
    super.key,
    required this.access,
    this.cubit,
    this.categoriesCubit,
    this.brandsCubit,
  });

  final UserAccess access;
  final ProductsListCubit? cubit;
  final CategoriesCubit? categoriesCubit;
  final BrandsCubit? brandsCubit;

  static Future<void> open(
    BuildContext context, {
    required UserAccess access,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => MobileProductsListPage(access: access),
      ),
    );
  }

  @override
  State<MobileProductsListPage> createState() => _MobileProductsListPageState();
}

class _MobileProductsListPageState extends State<MobileProductsListPage> {
  late final ProductsListCubit _cubit =
      widget.cubit ?? sl<ProductsListCubit>();
  late final CategoriesCubit? _categoriesCubit =
      widget.categoriesCubit ??
      (sl.isRegistered<CategoriesCubit>() ? sl<CategoriesCubit>() : null);
  late final BrandsCubit? _brandsCubit =
      widget.brandsCubit ??
      (sl.isRegistered<BrandsCubit>() ? sl<BrandsCubit>() : null);

  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  bool _isGrid = false;

  @override
  void initState() {
    super.initState();
    if (widget.cubit == null || _cubit.state is ProductsListInitial) {
      unawaited(_cubit.loadProducts());
    }
    if (widget.categoriesCubit == null) {
      unawaited(_categoriesCubit?.load() ?? Future<void>.value());
    }
    if (widget.brandsCubit == null) {
      unawaited(_brandsCubit?.load() ?? Future<void>.value());
    }
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    if (widget.cubit == null) unawaited(_cubit.close());
    if (widget.categoriesCubit == null) {
      unawaited(_categoriesCubit?.close() ?? Future<void>.value());
    }
    if (widget.brandsCubit == null) {
      unawaited(_brandsCubit?.close() ?? Future<void>.value());
    }
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent - 320) {
      unawaited(_cubit.loadMore());
    }
  }

  Future<void> _openCreate() async {
    final saved = await MobileProductFormPage.open(
      context,
      access: widget.access,
    );
    if (saved == true && mounted) {
      unawaited(_cubit.refresh());
    }
  }

  Future<void> _openDetail(ProductListItemModel item) async {
    final changed = await MobileProductDetailPage.open(
      context,
      productId: item.id,
      access: widget.access,
    );
    if (changed == true && mounted) {
      unawaited(_cubit.refresh());
    }
  }

  Future<void> _openFilterSheet(ProductsListLoaded? loaded) async {
    final cats = switch (_categoriesCubit?.state) {
      CategoriesLoaded(:final categories) => categories,
      _ => const [],
    };
    final brands = switch (_brandsCubit?.state) {
      BrandsLoaded(:final brands) => brands,
      _ => const [],
    };
    var catId = loaded?.currentCategoryId;
    var brandId = loaded?.currentBrandId;

    await showAppBottomSheet<void>(
      context: context,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            AppDesignSpacing.md,
            AppDesignSpacing.sm,
            AppDesignSpacing.md,
            AppDesignSpacing.md + MediaQuery.viewPaddingOf(ctx).bottom,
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
                        'Filter products',
                        style: AppDesignTypography.headlineSm,
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        setSheetState(() {
                          catId = null;
                          brandId = null;
                        });
                      },
                      child: const Text('Reset'),
                    ),
                  ],
                ),
                const SizedBox(height: AppDesignSpacing.sm),
                Text('Category', style: AppDesignTypography.labelMd),
                const SizedBox(height: AppDesignSpacing.xs),
                Wrap(
                  spacing: AppDesignSpacing.xs,
                  runSpacing: AppDesignSpacing.xs,
                  children: [
                    _ChipPill(
                      label: 'All',
                      selected: catId == null,
                      onTap: () => setSheetState(() => catId = null),
                    ),
                    for (final c in cats)
                      _ChipPill(
                        label: c.name,
                        selected: catId == c.id,
                        onTap: () => setSheetState(() => catId = c.id),
                      ),
                  ],
                ),
                const SizedBox(height: AppDesignSpacing.md),
                Text('Brand', style: AppDesignTypography.labelMd),
                const SizedBox(height: AppDesignSpacing.xs),
                Wrap(
                  spacing: AppDesignSpacing.xs,
                  runSpacing: AppDesignSpacing.xs,
                  children: [
                    _ChipPill(
                      label: 'All',
                      selected: brandId == null,
                      onTap: () => setSheetState(() => brandId = null),
                    ),
                    for (final b in brands)
                      _ChipPill(
                        label: b.name,
                        selected: brandId == b.id,
                        onTap: () => setSheetState(() => brandId = b.id),
                      ),
                  ],
                ),
                const SizedBox(height: AppDesignSpacing.md),
                AppButton(
                  label: 'Apply filters',
                  onPressed: () {
                    Navigator.of(sheetCtx).pop();
                    _cubit.filterByCategory(catId);
                    _cubit.filterByBrand(brandId);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = widget.access.can(Perm.productsCreate);
    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      appBar: AppBar(
        backgroundColor: AppDesignColors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const AppIcon(AppIcons.back, size: 22),
        ),
        title: const Text('Products'),
        actions: [
          IconButton(
            tooltip: _isGrid ? 'List view' : 'Grid view',
            onPressed: () => setState(() => _isGrid = !_isGrid),
            icon: AppIcon(
              _isGrid ? AppIcons.posList : AppIcons.posGrid,
              size: 20,
            ),
          ),
          BlocBuilder<ProductsListCubit, ProductsListState>(
            bloc: _cubit,
            builder: (context, state) => IconButton(
              tooltip: 'Filter products',
              onPressed: () =>
                  _openFilterSheet(state is ProductsListLoaded ? state : null),
              icon: const AppIcon(AppIcons.filter, size: 20),
            ),
          ),
          if (canCreate)
            IconButton(
              tooltip: 'Add product',
              onPressed: _openCreate,
              icon: const AppIcon(
                AppIcons.plus,
                size: 22,
                color: AppDesignColors.primary,
              ),
            ),
        ],
      ),
      body: BlocBuilder<ProductsListCubit, ProductsListState>(
        bloc: _cubit,
        builder: (context, state) {
          return RefreshIndicator(
            color: AppDesignColors.primary,
            onRefresh: _cubit.refresh,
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
                    child: AppSearchField(
                      controller: _searchCtrl,
                      hint: 'Search name, SKU, or barcode',
                      onChanged: _cubit.search,
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: _ToolsStrip(
                    access: widget.access,
                    onQuickAdd: () => MobileQuickAddPage.open(
                      context,
                      access: widget.access,
                    ),
                    onImport: () => MobileProductImportPage.open(context),
                    onPriceLists: () => MobilePriceListsPage.open(
                      context,
                      access: widget.access,
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: _StatusFilterStrip(
                    state: state is ProductsListLoaded ? state : null,
                    needsDetailsOnly: _cubit.needsDetailsOnly,
                    onAll: () {
                      _cubit.filterNeedsDetails(false);
                      _cubit.filterByActiveStatus(null);
                    },
                    onActive: () {
                      _cubit.filterNeedsDetails(false);
                      _cubit.filterByActiveStatus(true);
                    },
                    onInactive: () {
                      _cubit.filterNeedsDetails(false);
                      _cubit.filterByActiveStatus(false);
                    },
                    onNeedsDetails: () => _cubit.filterNeedsDetails(true),
                  ),
                ),
                ..._buildSlivers(state),
              ],
            ),
          );
        },
      ),
    );
  }

  List<Widget> _buildSlivers(ProductsListState state) {
    return switch (state) {
      ProductsListInitial() || ProductsListLoading() => const [
        SliverPadding(
          padding: EdgeInsets.all(AppDesignSpacing.screenHorizontal),
          sliver: SliverToBoxAdapter(
            child: Column(
              children: [
                AppSkeletonBox(width: double.infinity, height: 76),
                SizedBox(height: AppDesignSpacing.sm),
                AppSkeletonBox(width: double.infinity, height: 76),
                SizedBox(height: AppDesignSpacing.sm),
                AppSkeletonBox(width: double.infinity, height: 76),
              ],
            ),
          ),
        ),
      ],
      ProductsListError(:final message) => [
        SliverPadding(
          padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
          sliver: SliverToBoxAdapter(
            child: AppErrorState(
              message: message,
              onRetry: _cubit.loadProducts,
            ),
          ),
        ),
      ],
      ProductsListLoaded(:final items, :final isLoadingMore) => () {
        if (items.isEmpty) {
          return [
            SliverPadding(
              padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
              sliver: SliverToBoxAdapter(
                child: AppEmptyState(
                  illustration: AppIllustrations.emptyCatalog,
                  message: _cubit.hasActiveFilters
                      ? 'No products match these filters.'
                      : 'No products in your catalog yet.',
                  actionLabel: _cubit.hasActiveFilters
                      ? 'Clear filters'
                      : (widget.access.can(Perm.productsCreate)
                            ? 'Add product'
                            : null),
                  onAction: _cubit.hasActiveFilters
                      ? () {
                          _searchCtrl.clear();
                          _cubit.clearFilters();
                        }
                      : _openCreate,
                ),
              ),
            ),
          ];
        }

        if (_isGrid) {
          return [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppDesignSpacing.screenHorizontal,
                AppDesignSpacing.xs,
                AppDesignSpacing.screenHorizontal,
                AppDesignSpacing.xl,
              ),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: AppDesignSpacing.sm,
                  crossAxisSpacing: AppDesignSpacing.sm,
                  childAspectRatio: 0.92,
                ),
                itemCount: items.length,
                itemBuilder: (context, index) => _ProductGridTile(
                  item: items[index],
                  onTap: () => _openDetail(items[index]),
                ),
              ),
            ),
          ];
        }

        return [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppDesignSpacing.screenHorizontal,
              AppDesignSpacing.xs,
              AppDesignSpacing.screenHorizontal,
              AppDesignSpacing.xl,
            ),
            sliver: SliverList.builder(
              itemCount: items.length + (isLoadingMore ? 1 : 0),
              itemBuilder: (context, index) {
                if (index >= items.length) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppDesignSpacing.md),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final item = items[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppDesignSpacing.sm),
                  child: _ProductListRow(
                    item: item,
                    onTap: () => _openDetail(item),
                  ),
                );
              },
            ),
          ),
        ];
      }(),
    };
  }
}

class _ToolsStrip extends StatelessWidget {
  const _ToolsStrip({
    required this.access,
    required this.onQuickAdd,
    required this.onImport,
    required this.onPriceLists,
  });

  final UserAccess access;
  final VoidCallback onQuickAdd;
  final VoidCallback onImport;
  final VoidCallback onPriceLists;

  @override
  Widget build(BuildContext context) {
    final canCreate = access.can(Perm.productsCreate);
    return AppHorizontalFade(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(
          AppDesignSpacing.screenHorizontal,
          AppDesignSpacing.xs,
          AppDesignSpacing.screenHorizontal,
          0,
        ),
        child: Row(
          children: [
            if (canCreate) ...[
              _ToolPill(
                icon: AppIcons.posBarcode,
                label: 'Quick Add',
                onTap: onQuickAdd,
              ),
              const SizedBox(width: AppDesignSpacing.xs),
              _ToolPill(
                icon: AppIcons.posList,
                label: 'Import',
                onTap: onImport,
              ),
              const SizedBox(width: AppDesignSpacing.xs),
            ],
            _ToolPill(
              icon: AppIcons.payCash,
              label: 'Price lists',
              onTap: onPriceLists,
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolPill extends StatelessWidget {
  const _ToolPill({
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
          constraints: const BoxConstraints(minHeight: 38),
          padding: const EdgeInsets.symmetric(
            horizontal: AppDesignSpacing.md12,
            vertical: AppDesignSpacing.xs,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppDesignRadii.input),
            border: Border.all(color: AppDesignColors.borderSubtle),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(icon, size: 15, color: AppDesignColors.primary),
              const SizedBox(width: AppDesignSpacing.xs),
              Text(label, style: AppDesignTypography.labelMd),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusFilterStrip extends StatelessWidget {
  const _StatusFilterStrip({
    required this.state,
    required this.needsDetailsOnly,
    required this.onAll,
    required this.onActive,
    required this.onInactive,
    required this.onNeedsDetails,
  });

  final ProductsListLoaded? state;
  final bool needsDetailsOnly;
  final VoidCallback onAll;
  final VoidCallback onActive;
  final VoidCallback onInactive;
  final VoidCallback onNeedsDetails;

  @override
  Widget build(BuildContext context) {
    final isActive = state?.currentIsActive;
    return AppHorizontalFade(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: AppDesignSpacing.screenHorizontal,
          vertical: AppDesignSpacing.xs,
        ),
        child: Row(
          children: [
            _ChipPill(
              label: 'All',
              selected: !needsDetailsOnly && isActive == null,
              onTap: onAll,
            ),
            const SizedBox(width: AppDesignSpacing.xs),
            _ChipPill(
              label: 'Active',
              selected: !needsDetailsOnly && isActive == true,
              onTap: onActive,
            ),
            const SizedBox(width: AppDesignSpacing.xs),
            _ChipPill(
              label: 'Inactive',
              selected: !needsDetailsOnly && isActive == false,
              onTap: onInactive,
            ),
            const SizedBox(width: AppDesignSpacing.xs),
            _ChipPill(
              label: 'Needs details',
              selected: needsDetailsOnly,
              onTap: onNeedsDetails,
            ),
          ],
        ),
      ),
    );
  }
}

class _ChipPill extends StatelessWidget {
  const _ChipPill({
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
      color: selected ? AppDesignColors.primaryTint : AppDesignColors.surfaceCard,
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

class _ProductListRow extends StatelessWidget {
  const _ProductListRow({required this.item, required this.onTap});

  final ProductListItemModel item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isLocalPending = item.id.startsWith('local_');
    final swatch = AppDesignColors.initialsSwatchFor(item.id);
    final trimmed = item.name.trim();
    final initials = trimmed.isEmpty
        ? 'PR'
        : trimmed.substring(0, trimmed.length.clamp(0, 2)).toUpperCase();

    return Material(
      color: AppDesignColors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppDesignRadii.card),
        side: const BorderSide(color: AppDesignColors.borderSubtle),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDesignRadii.card),
        child: Padding(
          padding: const EdgeInsets.all(AppDesignSpacing.md12),
          child: Row(
            children: [
              item.imageUrl != null && item.imageUrl!.isNotEmpty
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(AppDesignRadii.sm),
                      child: CachedNetworkImage(
                        imageUrl: ImageUrls.thumbnail(item.imageUrl!)!,
                        fadeInDuration: const Duration(milliseconds: 150),
                        placeholder: (_, _) =>
                          const AppSkeletonBox(height: double.infinity, radius: 0),
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        errorWidget: (_, _, _) => Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: swatch.bg,
                            borderRadius: BorderRadius.circular(
                              AppDesignRadii.sm,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            initials,
                            style: AppDesignTypography.labelMd.copyWith(
                              color: swatch.fg,
                            ),
                          ),
                        ),
                      ),
                    )
                  : Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: swatch.bg,
                        borderRadius: BorderRadius.circular(AppDesignRadii.sm),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        initials,
                        style: AppDesignTypography.labelMd.copyWith(
                          color: swatch.fg,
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
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppDesignTypography.titleMd,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (item.categoryName != null) item.categoryName!,
                        if (item.brandName != null) item.brandName!,
                        if (item.sku != null && item.sku!.isNotEmpty) item.sku!,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppDesignTypography.bodySm,
                    ),
                    if (isLocalPending || !item.isActive || item.needsAttention) ...[
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: AppDesignSpacing.xs,
                        children: [
                          if (isLocalPending)
                            const _MiniBadge(
                              label: 'Not synced yet',
                              color: AppDesignColors.warning,
                              tint: AppDesignColors.warningTint,
                            ),
                          if (!item.isActive)
                            const _MiniBadge(
                              label: 'Inactive',
                              color: AppDesignColors.textSecondary,
                              tint: AppDesignColors.surfaceWell,
                            ),
                          if (item.needsAttention)
                            const _MiniBadge(
                              label: 'Needs details',
                              color: AppDesignColors.info,
                              tint: AppDesignColors.infoTint,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const AppIcon(
                AppIcons.chevronRight,
                size: 18,
                color: AppDesignColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductGridTile extends StatelessWidget {
  const _ProductGridTile({required this.item, required this.onTap});

  final ProductListItemModel item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final swatch = AppDesignColors.initialsSwatchFor(item.id);
    final trimmed = item.name.trim();
    final initials = trimmed.isEmpty
        ? 'PR'
        : trimmed.substring(0, trimmed.length.clamp(0, 2)).toUpperCase();
    return Material(
      color: AppDesignColors.surfaceCard,
      borderRadius: BorderRadius.circular(AppDesignRadii.card),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDesignRadii.card),
        child: Container(
          padding: const EdgeInsets.all(AppDesignSpacing.sm),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppDesignRadii.card),
            border: Border.all(color: AppDesignColors.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppDesignRadii.input),
                  child: item.imageUrl != null && item.imageUrl!.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: ImageUrls.thumbnail(item.imageUrl!)!,
                          fadeInDuration: const Duration(milliseconds: 150),
                          placeholder: (_, _) =>
                          const AppSkeletonBox(height: double.infinity, radius: 0),
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => Container(
                            color: swatch.bg,
                            alignment: Alignment.center,
                            child: Text(
                              initials,
                              style: AppDesignTypography.headlineSm.copyWith(
                                color: swatch.fg,
                              ),
                            ),
                          ),
                        )
                      : Container(
                          color: swatch.bg,
                          alignment: Alignment.center,
                          child: Text(
                            initials,
                            style: AppDesignTypography.headlineSm.copyWith(
                              color: swatch.fg,
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: AppDesignSpacing.xs),
              Text(
                item.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppDesignTypography.labelMd,
              ),
              if (item.categoryName != null)
                Text(
                  item.categoryName!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppDesignTypography.bodySm,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({
    required this.label,
    required this.color,
    required this.tint,
  });

  final String label;
  final Color color;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(AppDesignRadii.pill),
      ),
      child: Text(
        label,
        style: AppDesignTypography.labelSm.copyWith(color: color),
      ),
    );
  }
}
