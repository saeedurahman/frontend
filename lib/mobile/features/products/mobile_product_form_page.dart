import 'dart:async';
import 'package:frantend/core/utils/image_urls.dart';
import 'package:frantend/shared/widgets/picked_image.dart';
import 'package:cached_network_image/cached_network_image.dart';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/features/products/presentation/cubit/brands_cubit.dart';
import 'package:frantend/features/products/presentation/cubit/brands_state.dart';
import 'package:frantend/features/products/presentation/cubit/categories_cubit.dart';
import 'package:frantend/features/products/presentation/cubit/categories_state.dart';
import 'package:frantend/features/products/presentation/cubit/product_form_cubit.dart';
import 'package:frantend/features/products/presentation/cubit/product_form_state.dart';
import 'package:frantend/features/products/presentation/cubit/units_cubit.dart';
import 'package:frantend/features/products/presentation/cubit/units_state.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// M5-S1 Product Create / Edit screen backed by shared [ProductFormCubit].
class MobileProductFormPage extends StatefulWidget {
  const MobileProductFormPage({
    super.key,
    required this.access,
    this.productId,
    this.cubit,
    this.categoriesCubit,
    this.brandsCubit,
    this.unitsCubit,
  });

  final UserAccess access;
  final String? productId;
  final ProductFormCubit? cubit;
  final CategoriesCubit? categoriesCubit;
  final BrandsCubit? brandsCubit;
  final UnitsCubit? unitsCubit;

  static Future<bool?> open(
    BuildContext context, {
    required UserAccess access,
    String? productId,
  }) {
    return Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MobileProductFormPage(
          access: access,
          productId: productId,
        ),
      ),
    );
  }

  @override
  State<MobileProductFormPage> createState() => _MobileProductFormPageState();
}

class _MobileProductFormPageState extends State<MobileProductFormPage> {
  late final ProductFormCubit _cubit = widget.cubit ?? sl<ProductFormCubit>();
  late final CategoriesCubit? _categoriesCubit =
      widget.categoriesCubit ??
      (sl.isRegistered<CategoriesCubit>() ? sl<CategoriesCubit>() : null);
  late final BrandsCubit? _brandsCubit =
      widget.brandsCubit ??
      (sl.isRegistered<BrandsCubit>() ? sl<BrandsCubit>() : null);
  late final UnitsCubit? _unitsCubit =
      widget.unitsCubit ??
      (sl.isRegistered<UnitsCubit>() ? sl<UnitsCubit>() : null);

  final _nameCtrl = TextEditingController();
  final _skuCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _shelfLifeCtrl = TextEditingController();
  final _minStockCtrl = TextEditingController();
  final _maxStockCtrl = TextEditingController();
  bool _syncedControllers = false;

  @override
  void initState() {
    super.initState();
    if (widget.productId != null) {
      unawaited(_cubit.loadForEdit(widget.productId!));
    } else if (widget.cubit == null) {
      _cubit.initCreate();
    }
    if (widget.categoriesCubit == null) {
      unawaited(_categoriesCubit?.load() ?? Future<void>.value());
    }
    if (widget.brandsCubit == null) {
      unawaited(_brandsCubit?.load() ?? Future<void>.value());
    }
    if (widget.unitsCubit == null) {
      unawaited(_unitsCubit?.load() ?? Future<void>.value());
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _skuCtrl.dispose();
    _descCtrl.dispose();
    _priceCtrl.dispose();
    _shelfLifeCtrl.dispose();
    _minStockCtrl.dispose();
    _maxStockCtrl.dispose();
    if (widget.cubit == null) unawaited(_cubit.close());
    if (widget.categoriesCubit == null) {
      unawaited(_categoriesCubit?.close() ?? Future<void>.value());
    }
    if (widget.brandsCubit == null) {
      unawaited(_brandsCubit?.close() ?? Future<void>.value());
    }
    if (widget.unitsCubit == null) {
      unawaited(_unitsCubit?.close() ?? Future<void>.value());
    }
    super.dispose();
  }

  void _syncFromState(ProductFormState state) {
    if (_syncedControllers || state.isLoading) return;
    _syncedControllers = true;
    _nameCtrl.text = state.name;
    _skuCtrl.text = state.sku ?? '';
    _descCtrl.text = state.description ?? '';
    _priceCtrl.text = state.retailUnitPrice ?? '';
    _shelfLifeCtrl.text = state.shelfLifeDays?.toString() ?? '';
    _minStockCtrl.text = state.minStockLevel ?? '';
    _maxStockCtrl.text = state.maxStockLevel ?? '';
  }

  Future<void> _pickImage() async {
    final source = await showAppBottomSheet<ImageSource>(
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
            Text('Product photo', style: AppDesignTypography.headlineSm),
            const SizedBox(height: AppDesignSpacing.md),
            AppButton(
              label: 'Take photo (Camera)',
              leadingIcon: AppIcons.posBarcode,
              onPressed: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            AppButton(
              label: 'Choose from Gallery',
              leadingIcon: AppIcons.posGrid,
              variant: AppButtonVariant.secondary,
              onPressed: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    await _cubit.pickAndUploadImage(source: source);
  }

  Future<void> _scanBarcodeIntoRow(int index, BarcodeFormItem current) async {
    var popped = false;
    final code = await showAppBottomSheet<String>(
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
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Scan barcode',
                    style: AppDesignTypography.headlineSm,
                  ),
                ),
                AppIconCircleButton(
                  icon: AppIcons.close,
                  semanticLabel: 'Close',
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                ),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppDesignRadii.card),
              child: SizedBox(
                height: 240,
                width: double.infinity,
                child: MobileScanner(
                  onDetect: (capture) {
                    if (popped) return;
                    final raw = capture.barcodes.firstOrNull?.rawValue?.trim();
                    if (raw != null && raw.isNotEmpty) {
                      popped = true;
                      Navigator.of(sheetCtx).pop(raw);
                    }
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (code != null && code.isNotEmpty && mounted) {
      _cubit.updateBarcodeRow(index, current.copyWith(barcode: code));
    }
  }

  Future<void> _quickAddCategory() async {
    final cubit = _categoriesCubit;
    if (cubit == null) return;
    final name = await _promptText('New category', 'Category name');
    if (name == null || name.trim().isEmpty || !mounted) return;
    final created = await cubit.create(name.trim());
    if (created != null && mounted) {
      _cubit.updateCategoryId(created.id);
    }
  }

  Future<void> _quickAddBrand() async {
    final cubit = _brandsCubit;
    if (cubit == null) return;
    final name = await _promptText('New brand', 'Brand name');
    if (name == null || name.trim().isEmpty || !mounted) return;
    final created = await cubit.create(name.trim());
    if (created != null && mounted) {
      _cubit.updateBrandId(created.id);
    }
  }

  Future<void> _quickAddUnit() async {
    final cubit = _unitsCubit;
    if (cubit == null) return;
    final nameCtrl = TextEditingController();
    final symCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New unit'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Unit name (e.g. Strip)'),
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            TextField(
              controller: symCtrl,
              decoration: const InputDecoration(labelText: 'Symbol (e.g. str)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    final name = nameCtrl.text.trim();
    final sym = symCtrl.text.trim();
    nameCtrl.dispose();
    symCtrl.dispose();
    if (ok != true || name.isEmpty || sym.isEmpty || !mounted) return;
    final created = await cubit.create(name: name, symbol: sym);
    if (created != null && mounted) {
      _cubit.updateBaseUnitId(created.id);
    }
  }

  Future<String?> _promptText(String title, String label) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          decoration: InputDecoration(labelText: label),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    final value = ctrl.text;
    ctrl.dispose();
    return ok == true ? value : null;
  }

  Future<void> _submit(ProductFormState state) async {
    final savedId = await _cubit.submit();
    if (!mounted) return;
    if (savedId != null) {
      final priceText = _priceCtrl.text.trim();
      if (widget.access.can(Perm.productsManagePrices) && priceText.isNotEmpty) {
        await _cubit.saveProductPrice(
          productId: savedId,
          unitPrice: priceText,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.productId != null;
    final canPrice = widget.access.can(Perm.productsManagePrices);

    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      appBar: AppBar(
        backgroundColor: AppDesignColors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(false),
          icon: const AppIcon(AppIcons.back, size: 22),
        ),
        title: Text(isEdit ? 'Edit product' : 'New product'),
      ),
      body: BlocBuilder<ProductFormCubit, ProductFormState>(
        bloc: _cubit,
        builder: (context, state) {
          if (state.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          _syncFromState(state);
          if (state.retailUnitPrice != null &&
              _priceCtrl.text.isEmpty &&
              !state.isSavingPrice) {
            _priceCtrl.text = state.retailUnitPrice!;
          }

          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
                  children: [
                    if (state.errors['_general'] != null) ...[
                      _ErrorBanner(state.errors['_general']!),
                      const SizedBox(height: AppDesignSpacing.sm),
                    ],
                    _ImageSection(
                      imageUrl: state.imageUrl,
                      localImagePath: state.localImagePath,
                      uploading: state.isUploadingImage,
                      error: state.imageUploadError,
                      onPick: _pickImage,
                    ),
                    const SizedBox(height: AppDesignSpacing.sm),
                    _FormCard(
                      title: 'Basic details',
                      children: [
                        TextField(
                          controller: _nameCtrl,
                          onChanged: _cubit.updateName,
                          decoration: InputDecoration(
                            labelText: 'Product name *',
                            errorText: state.errors['name'],
                          ),
                        ),
                        const SizedBox(height: AppDesignSpacing.sm),
                        TextField(
                          controller: _skuCtrl,
                          onChanged: _cubit.updateSku,
                          decoration: const InputDecoration(
                            labelText: 'SKU / Pack code',
                          ),
                        ),
                        const SizedBox(height: AppDesignSpacing.sm),
                        TextField(
                          controller: _descCtrl,
                          onChanged: _cubit.updateDescription,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Description',
                          ),
                        ),
                        const SizedBox(height: AppDesignSpacing.sm),
                        _buildUnitPicker(state),
                        const SizedBox(height: AppDesignSpacing.sm),
                        _buildCategoryPicker(state),
                        const SizedBox(height: AppDesignSpacing.sm),
                        _buildBrandPicker(state),
                      ],
                    ),
                    const SizedBox(height: AppDesignSpacing.sm),
                    _FormCard(
                      title: 'Pricing & Tax',
                      children: [
                        if (canPrice) ...[
                          TextField(
                            controller: _priceCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: 'Retail sale price (Rs.)',
                              errorText: state.priceError,
                            ),
                          ),
                          const SizedBox(height: AppDesignSpacing.sm),
                        ],
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Tax-free (exempt)'),
                          value: state.isTaxExempt,
                          onChanged: _cubit.updateIsTaxExempt,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppDesignSpacing.sm),
                    _BarcodesFormCard(
                      barcodes: state.barcodes,
                      errors: state.errors,
                      onAdd: _cubit.addBarcodeRow,
                      onUpdate: _cubit.updateBarcodeRow,
                      onRemove: _cubit.removeBarcodeRow,
                      onPrimary: _cubit.setPrimaryBarcode,
                      onScan: _scanBarcodeIntoRow,
                    ),
                    const SizedBox(height: AppDesignSpacing.sm),
                    _VariationsFormCard(
                      variations: state.variations,
                      onAdd: _cubit.addVariationRow,
                      onUpdate: _cubit.updateVariationRow,
                      onRemove: _cubit.removeVariationRow,
                      onDefault: _cubit.setDefaultVariation,
                    ),
                    const SizedBox(height: AppDesignSpacing.sm),
                    _FormCard(
                      title: 'Pharmacy / Expiry & Stock',
                      children: [
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Track expiry & batch'),
                          value: state.trackExpiry,
                          onChanged: (v) {
                            _cubit.updateTrackExpiry(v);
                            _cubit.updateTrackingType(v ? 'expiry' : 'none');
                          },
                        ),
                        if (state.trackExpiry) ...[
                          const SizedBox(height: AppDesignSpacing.xs),
                          TextField(
                            controller: _shelfLifeCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (v) =>
                                _cubit.updateShelfLifeDays(int.tryParse(v)),
                            decoration: const InputDecoration(
                              labelText: 'Shelf life (days)',
                            ),
                          ),
                        ],
                        const SizedBox(height: AppDesignSpacing.sm),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _minStockCtrl,
                                keyboardType: TextInputType.number,
                                onChanged: _cubit.updateMinStockLevel,
                                decoration: const InputDecoration(
                                  labelText: 'Min stock',
                                ),
                              ),
                            ),
                            const SizedBox(width: AppDesignSpacing.sm),
                            Expanded(
                              child: TextField(
                                controller: _maxStockCtrl,
                                keyboardType: TextInputType.number,
                                onChanged: _cubit.updateMaxStockLevel,
                                decoration: const InputDecoration(
                                  labelText: 'Max stock',
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (isEdit) ...[
                          const SizedBox(height: AppDesignSpacing.xs),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Active in catalog'),
                            value: state.isActive,
                            onChanged: _cubit.updateIsActive,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppDesignSpacing.lg),
                  ],
                ),
              ),
              Container(
                width: double.infinity,
                padding: EdgeInsets.fromLTRB(
                  AppDesignSpacing.screenHorizontal,
                  AppDesignSpacing.sm,
                  AppDesignSpacing.screenHorizontal,
                  AppDesignSpacing.sm + MediaQuery.viewPaddingOf(context).bottom,
                ),
                decoration: const BoxDecoration(
                  color: AppDesignColors.surfaceCard,
                  border: Border(
                    top: BorderSide(color: AppDesignColors.borderSubtle),
                  ),
                ),
                child: AppButton(
                  label: state.isSubmitting
                      ? 'Saving…'
                      : (isEdit ? 'Save changes' : 'Create product'),
                  loading: state.isSubmitting,
                  onPressed: state.isSubmitting ? null : () => _submit(state),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildUnitPicker(ProductFormState state) {
    if (_unitsCubit == null) return const SizedBox.shrink();
    return BlocBuilder<UnitsCubit, UnitsState>(
      bloc: _unitsCubit,
      builder: (context, uState) {
        final units = switch (uState) {
          UnitsLoaded(:final units) => units,
          _ => const [],
        };
        final validId = units.any((u) => u.id == state.selectedBaseUnitId)
            ? state.selectedBaseUnitId
            : null;
        return Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String?>(
                initialValue: validId,
                decoration: InputDecoration(
                  labelText: 'Base unit *',
                  errorText: state.errors['baseUnit'],
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Select unit'),
                  ),
                  for (final u in units)
                    DropdownMenuItem<String?>(
                      value: u.id,
                      child: Text('${u.name} (${u.symbol})'),
                    ),
                ],
                onChanged: _cubit.updateBaseUnitId,
              ),
            ),
            IconButton(
              tooltip: 'Quick add unit',
              onPressed: _quickAddUnit,
              icon: const AppIcon(AppIcons.plus, size: 20),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCategoryPicker(ProductFormState state) {
    if (_categoriesCubit == null) return const SizedBox.shrink();
    return BlocBuilder<CategoriesCubit, CategoriesState>(
      bloc: _categoriesCubit,
      builder: (context, cState) {
        final cats = switch (cState) {
          CategoriesLoaded(:final categories) => categories,
          _ => const [],
        };
        final validId = cats.any((c) => c.id == state.selectedCategoryId)
            ? state.selectedCategoryId
            : null;
        return Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String?>(
                initialValue: validId,
                decoration: const InputDecoration(labelText: 'Category'),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('No category'),
                  ),
                  for (final c in cats)
                    DropdownMenuItem<String?>(
                      value: c.id,
                      child: Text(c.name),
                    ),
                ],
                onChanged: _cubit.updateCategoryId,
              ),
            ),
            IconButton(
              tooltip: 'Quick add category',
              onPressed: _quickAddCategory,
              icon: const AppIcon(AppIcons.plus, size: 20),
            ),
          ],
        );
      },
    );
  }

  Widget _buildBrandPicker(ProductFormState state) {
    if (_brandsCubit == null) return const SizedBox.shrink();
    return BlocBuilder<BrandsCubit, BrandsState>(
      bloc: _brandsCubit,
      builder: (context, bState) {
        final brands = switch (bState) {
          BrandsLoaded(:final brands) => brands,
          _ => const [],
        };
        final validId = brands.any((b) => b.id == state.selectedBrandId)
            ? state.selectedBrandId
            : null;
        return Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String?>(
                initialValue: validId,
                decoration: const InputDecoration(labelText: 'Brand'),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('No brand'),
                  ),
                  for (final b in brands)
                    DropdownMenuItem<String?>(
                      value: b.id,
                      child: Text(b.name),
                    ),
                ],
                onChanged: _cubit.updateBrandId,
              ),
            ),
            IconButton(
              tooltip: 'Quick add brand',
              onPressed: _quickAddBrand,
              icon: const AppIcon(AppIcons.plus, size: 20),
            ),
          ],
        );
      },
    );
  }
}

class _ImageSection extends StatelessWidget {
  const _ImageSection({
    required this.imageUrl,
    required this.localImagePath,
    required this.uploading,
    required this.error,
    required this.onPick,
  });

  final String? imageUrl;
  final String? localImagePath;
  final bool uploading;
  final String? error;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppDesignSpacing.md),
      decoration: BoxDecoration(
        color: AppDesignColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppDesignRadii.card),
        border: Border.all(color: AppDesignColors.borderSubtle),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppDesignRadii.input),
            child: localImagePath != null
                ? PickedImage(
                    localImagePath!,
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                  )
                : (imageUrl != null && imageUrl!.isNotEmpty)
                ? CachedNetworkImage(
                    imageUrl: ImageUrls.thumbnail(imageUrl!)!,
                    fadeInDuration: const Duration(milliseconds: 150),
                    placeholder: (_, _) =>
                          const AppSkeletonBox(height: double.infinity, radius: 0),
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                  )
                : Container(
                    width: 64,
                    height: 64,
                    color: AppDesignColors.surfaceWell,
                    alignment: Alignment.center,
                    child: const AppIcon(AppIcons.catGeneric, size: 26),
                  ),
          ),
          const SizedBox(width: AppDesignSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Product image', style: AppDesignTypography.titleMd),
                const SizedBox(height: 2),
                Text(
                  uploading
                      ? 'Compressing & uploading…'
                      : (error ?? 'Camera or gallery (auto-compressed)'),
                  style: AppDesignTypography.bodySm.copyWith(
                    color: error != null
                        ? AppDesignColors.udhaar
                        : AppDesignColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          AppButton(
            label: 'Photo',
            variant: AppButtonVariant.secondary,
            onPressed: uploading ? null : onPick,
          ),
        ],
      ),
    );
  }
}

class _FormCard extends StatelessWidget {
  const _FormCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppDesignColors.surfaceCard,
      borderRadius: BorderRadius.circular(AppDesignRadii.card),
      child: Container(
        padding: const EdgeInsets.all(AppDesignSpacing.md),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppDesignRadii.card),
          border: Border.all(color: AppDesignColors.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: AppDesignTypography.titleMd),
            const SizedBox(height: AppDesignSpacing.sm),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _BarcodesFormCard extends StatelessWidget {
  const _BarcodesFormCard({
    required this.barcodes,
    required this.errors,
    required this.onAdd,
    required this.onUpdate,
    required this.onRemove,
    required this.onPrimary,
    required this.onScan,
  });

  final List<BarcodeFormItem> barcodes;
  final Map<String, String> errors;
  final VoidCallback onAdd;
  final void Function(int, BarcodeFormItem) onUpdate;
  final void Function(int) onRemove;
  final void Function(int) onPrimary;
  final Future<void> Function(int, BarcodeFormItem) onScan;

  @override
  Widget build(BuildContext context) {
    return _FormCard(
      title: 'Barcodes',
      children: [
        for (var i = 0; i < barcodes.length; i++) ...[
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  key: ValueKey('bc-$i-${barcodes[i].barcode}'),
                  initialValue: barcodes[i].barcode,
                  onChanged: (v) => onUpdate(i, barcodes[i].copyWith(barcode: v)),
                  decoration: InputDecoration(
                    labelText: barcodes[i].isPrimary
                        ? 'Primary barcode'
                        : 'Barcode ${i + 1}',
                    errorText: errors['barcode_$i'],
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Scan barcode',
                onPressed: () => onScan(i, barcodes[i]),
                icon: const AppIcon(AppIcons.posBarcode, size: 20),
              ),
              IconButton(
                tooltip: 'Set primary',
                onPressed: () => onPrimary(i),
                icon: AppIcon(
                  AppIcons.check,
                  size: 18,
                  color: barcodes[i].isPrimary
                      ? AppDesignColors.primary
                      : AppDesignColors.textTertiary,
                ),
              ),
              IconButton(
                tooltip: 'Remove barcode',
                onPressed: () => onRemove(i),
                icon: const AppIcon(
                  AppIcons.trash,
                  size: 18,
                  color: AppDesignColors.udhaar,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppDesignSpacing.xs),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: onAdd,
            icon: const AppIcon(AppIcons.plus, size: 16),
            label: const Text('Add barcode'),
          ),
        ),
      ],
    );
  }
}

class _VariationsFormCard extends StatelessWidget {
  const _VariationsFormCard({
    required this.variations,
    required this.onAdd,
    required this.onUpdate,
    required this.onRemove,
    required this.onDefault,
  });

  final List<VariationFormItem> variations;
  final VoidCallback onAdd;
  final void Function(int, VariationFormItem) onUpdate;
  final void Function(int) onRemove;
  final void Function(int) onDefault;

  @override
  Widget build(BuildContext context) {
    return _FormCard(
      title: 'Variations',
      children: [
        for (var i = 0; i < variations.length; i++) ...[
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  key: ValueKey('var-$i-${variations[i].id ?? 'new'}'),
                  initialValue: variations[i].name,
                  onChanged: (v) =>
                      onUpdate(i, variations[i].copyWith(name: v)),
                  decoration: InputDecoration(
                    labelText: variations[i].isDefault
                        ? 'Default variation'
                        : 'Variation ${i + 1}',
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Set default',
                onPressed: () => onDefault(i),
                icon: AppIcon(
                  AppIcons.check,
                  size: 18,
                  color: variations[i].isDefault
                      ? AppDesignColors.primary
                      : AppDesignColors.textTertiary,
                ),
              ),
              if (variations.length > 1)
                IconButton(
                  tooltip: 'Remove variation',
                  onPressed: () => onRemove(i),
                  icon: const AppIcon(
                    AppIcons.trash,
                    size: 18,
                    color: AppDesignColors.udhaar,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppDesignSpacing.xs),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: onAdd,
            icon: const AppIcon(AppIcons.plus, size: 16),
            label: const Text('Add variation'),
          ),
        ),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppDesignSpacing.md),
      decoration: BoxDecoration(
        color: AppDesignColors.udhaarTint,
        borderRadius: BorderRadius.circular(AppDesignRadii.input),
        border: Border.all(
          color: AppDesignColors.udhaar.withValues(alpha: 0.3),
        ),
      ),
      child: Text(
        message,
        style: AppDesignTypography.bodySm.copyWith(
          color: AppDesignColors.udhaar,
        ),
      ),
    );
  }
}
