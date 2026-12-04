import 'dart:async';

import 'package:frantend/core/utils/image_urls.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/app_error_mapper.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/features/products/data/models/product_model.dart';
import 'package:frantend/features/products/domain/usecases/delete_product_usecase.dart';
import 'package:frantend/features/products/domain/usecases/get_product_by_id_usecase.dart';
import 'package:frantend/mobile/features/products/mobile_product_form_page.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// M5-S1 Product detail screen.
class MobileProductDetailPage extends StatefulWidget {
  const MobileProductDetailPage({
    super.key,
    required this.productId,
    required this.access,
    this.getProductById,
    this.deleteProduct,
  });

  final String productId;
  final UserAccess access;
  final GetProductByIdUseCase? getProductById;
  final DeleteProductUseCase? deleteProduct;

  static Future<bool?> open(
    BuildContext context, {
    required String productId,
    required UserAccess access,
  }) {
    return Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MobileProductDetailPage(
          productId: productId,
          access: access,
        ),
      ),
    );
  }

  @override
  State<MobileProductDetailPage> createState() =>
      _MobileProductDetailPageState();
}

class _MobileProductDetailPageState extends State<MobileProductDetailPage> {
  ProductModel? _product;
  String? _error;
  bool _loading = true;
  bool _deleting = false;
  bool _changed = false;

  GetProductByIdUseCase? get _getProduct =>
      widget.getProductById ??
      (sl.isRegistered<GetProductByIdUseCase>()
          ? sl<GetProductByIdUseCase>()
          : null);

  DeleteProductUseCase? get _deleteProduct =>
      widget.deleteProduct ??
      (sl.isRegistered<DeleteProductUseCase>()
          ? sl<DeleteProductUseCase>()
          : null);

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final getter = _getProduct;
    if (getter == null) {
      setState(() {
        _loading = false;
        _error = 'Product service unavailable.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await getter(widget.productId);
    if (!mounted) return;
    res.fold(
      (f) => setState(() {
        _loading = false;
        _error = AppErrorMapper.map(f).message;
      }),
      (p) => setState(() {
        _loading = false;
        _product = p;
      }),
    );
  }

  Future<void> _edit() async {
    final p = _product;
    if (p == null) return;
    final saved = await MobileProductFormPage.open(
      context,
      productId: p.id,
      access: widget.access,
    );
    if (saved == true && mounted) {
      _changed = true;
      await _load();
    }
  }

  Future<void> _confirmDelete() async {
    final p = _product;
    final deleter = _deleteProduct;
    if (p == null || deleter == null) return;
    final ok = await showAppConfirmDialog(
      context: context,
      title: 'Delete ${p.name}?',
      message: 'This removes the product from your active catalog.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (ok != true || !mounted) return;
    setState(() => _deleting = true);
    final res = await deleter(p.id);
    if (!mounted) return;
    res.fold(
      (f) {
        setState(() => _deleting = false);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(AppErrorMapper.map(f).message)));
      },
      (_) {
        Navigator.of(context).pop(true);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final canUpdate = widget.access.can(Perm.productsUpdate);
    final canDelete = widget.access.can(Perm.productsDelete);
    final isLocalPending = widget.productId.startsWith('local_');

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        backgroundColor: AppDesignColors.canvas,
        appBar: AppBar(
          backgroundColor: AppDesignColors.surfaceCard,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            onPressed: () => Navigator.of(context).pop(_changed),
            icon: const AppIcon(AppIcons.back, size: 22),
          ),
          title: const Text('Product detail'),
          actions: [
            if (canUpdate && _product != null)
              IconButton(
                tooltip: 'Edit product',
                onPressed: _edit,
                icon: const AppIcon(AppIcons.edit, size: 20),
              ),
            if (canDelete && _product != null)
              IconButton(
                tooltip: 'Delete product',
                onPressed: _deleting ? null : _confirmDelete,
                icon: const AppIcon(
                  AppIcons.trash,
                  size: 20,
                  color: AppDesignColors.udhaar,
                ),
              ),
          ],
        ),
        body: _loading
            ? const _DetailSkeleton()
            : _error != null || _product == null
            ? Padding(
                padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
                child: AppErrorState(
                  message: _error ?? 'Product not found.',
                  onRetry: _load,
                ),
              )
            : _buildBody(_product!, isLocalPending),
      ),
    );
  }

  Widget _buildBody(ProductModel p, bool isLocalPending) {
    final swatch = AppDesignColors.initialsSwatchFor(p.id);
    return ListView(
      padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
      children: [
        Container(
          padding: const EdgeInsets.all(AppDesignSpacing.md),
          decoration: BoxDecoration(
            color: AppDesignColors.surfaceCard,
            borderRadius: BorderRadius.circular(AppDesignRadii.card),
            border: Border.all(color: AppDesignColors.borderSubtle),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppDesignRadii.input),
                child: p.imageUrl != null && p.imageUrl!.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: ImageUrls.thumbnail(p.imageUrl!)!,
                        fadeInDuration: const Duration(milliseconds: 150),
                        placeholder: (_, _) =>
                          const AppSkeletonBox(height: double.infinity, radius: 0),
                        width: 72,
                        height: 72,
                        fit: BoxFit.cover,
                        errorWidget: (_, _, _) => _fallbackThumb(swatch, p.name),
                      )
                    : _fallbackThumb(swatch, p.name),
              ),
              const SizedBox(width: AppDesignSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name, style: AppDesignTypography.headlineSm),
                    if (p.sku != null && p.sku!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'SKU: ${p.sku}',
                        style: AppDesignTypography.bodySm.tnum,
                      ),
                    ],
                    const SizedBox(height: AppDesignSpacing.xs),
                    Wrap(
                      spacing: AppDesignSpacing.xs,
                      runSpacing: AppDesignSpacing.xs,
                      children: [
                        _StatusBadge(
                          label: p.isActive ? 'Active' : 'Inactive',
                          color: p.isActive
                              ? AppDesignColors.jama
                              : AppDesignColors.textSecondary,
                          tint: p.isActive
                              ? AppDesignColors.jamaTint
                              : AppDesignColors.surfaceWell,
                        ),
                        if (isLocalPending)
                          const _StatusBadge(
                            label: 'Not synced yet',
                            color: AppDesignColors.warning,
                            tint: AppDesignColors.warningTint,
                          ),
                        if (p.trackExpiry)
                          const _StatusBadge(
                            label: 'Expiry tracked',
                            color: AppDesignColors.info,
                            tint: AppDesignColors.infoTint,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppDesignSpacing.sm),
        _InfoCard(
          title: 'Catalog & Stock',
          rows: [
            ('Category', p.category?.name ?? 'Uncategorized'),
            ('Brand', p.brand?.name ?? 'No brand'),
            ('Base unit', p.baseUnit?.name ?? '—'),
            (
              'Tax',
              p.isTaxExempt
                  ? 'Tax-free (exempt)'
                  : (p.taxRate != null ? '${p.taxRate}%' : 'Business default'),
            ),
            if (p.trackExpiry && p.shelfLifeDays != null)
              ('Shelf life', '${p.shelfLifeDays} days'),
            if (p.minStockLevel != null) ('Min stock', p.minStockLevel!),
            if (p.maxStockLevel != null) ('Max stock', p.maxStockLevel!),
          ],
        ),
        const SizedBox(height: AppDesignSpacing.sm),
        _BarcodesCard(barcodes: p.barcodes),
        const SizedBox(height: AppDesignSpacing.sm),
        _VariationsCard(variations: p.variations),
      ],
    );
  }

  Widget _fallbackThumb(({Color bg, Color fg}) swatch, String name) {
    final trimmed = name.trim();
    final initials = trimmed.isEmpty
        ? 'PR'
        : trimmed.substring(0, trimmed.length.clamp(0, 2)).toUpperCase();
    return Container(
      width: 72,
      height: 72,
      color: swatch.bg,
      alignment: Alignment.center,
      child: Text(
        initials,
        style: AppDesignTypography.titleMd.copyWith(color: swatch.fg),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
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
      padding: const EdgeInsets.symmetric(
        horizontal: AppDesignSpacing.sm,
        vertical: 2,
      ),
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

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.rows});

  final String title;
  final List<(String, String)> rows;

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
          Text(title, style: AppDesignTypography.titleMd),
          const SizedBox(height: AppDesignSpacing.sm),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      row.$1,
                      style: AppDesignTypography.bodySm,
                    ),
                  ),
                  Flexible(
                    child: Text(
                      row.$2,
                      textAlign: TextAlign.end,
                      style: AppDesignTypography.labelMd.tnum,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _BarcodesCard extends StatelessWidget {
  const _BarcodesCard({required this.barcodes});

  final List<dynamic> barcodes;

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
          Text('Barcodes (${barcodes.length})', style: AppDesignTypography.titleMd),
          const SizedBox(height: AppDesignSpacing.sm),
          if (barcodes.isEmpty)
            Text('No barcodes assigned.', style: AppDesignTypography.bodySm)
          else
            for (final b in barcodes)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    const AppIcon(AppIcons.posBarcode, size: 16),
                    const SizedBox(width: AppDesignSpacing.sm),
                    Expanded(
                      child: Text(
                        '${b.barcode} (${b.barcodeType})',
                        style: AppDesignTypography.bodyMd.tnum,
                      ),
                    ),
                    if (b.isPrimary == true)
                      const _StatusBadge(
                        label: 'Primary',
                        color: AppDesignColors.primary,
                        tint: AppDesignColors.primaryTint,
                      ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _VariationsCard extends StatelessWidget {
  const _VariationsCard({required this.variations});

  final List<dynamic> variations;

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
          Text(
            'Variations (${variations.length})',
            style: AppDesignTypography.titleMd,
          ),
          const SizedBox(height: AppDesignSpacing.sm),
          if (variations.isEmpty)
            Text('Standard single item.', style: AppDesignTypography.bodySm)
          else
            for (final v in variations)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${v.name}${v.sku != null && (v.sku as String).isNotEmpty ? ' · ${v.sku}' : ''}',
                        style: AppDesignTypography.bodyMd,
                      ),
                    ),
                    if (v.isDefault == true)
                      const _StatusBadge(
                        label: 'Default',
                        color: AppDesignColors.primary,
                        tint: AppDesignColors.primaryTint,
                      ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _DetailSkeleton extends StatelessWidget {
  const _DetailSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(AppDesignSpacing.screenHorizontal),
      child: Column(
        children: [
          AppSkeletonBox(width: double.infinity, height: 108),
          SizedBox(height: AppDesignSpacing.sm),
          AppSkeletonBox(width: double.infinity, height: 180),
          SizedBox(height: AppDesignSpacing.sm),
          AppSkeletonBox(width: double.infinity, height: 100),
        ],
      ),
    );
  }
}
