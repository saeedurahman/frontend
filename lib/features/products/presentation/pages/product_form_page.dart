import 'package:frantend/features/products/presentation/widgets/product_tax_card.dart';
import 'package:frantend/shared/widgets/picked_image.dart';
import 'package:frantend/core/utils/decimal_utils.dart';
import 'package:frantend/features/settings/data/models/tax_rate_model.dart';
import 'package:frantend/features/settings/domain/usecases/settings_usecases.dart';
import 'package:frantend/shared/widgets/sync/offline_aware.dart';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/constants/app_colors.dart';
import 'package:frantend/core/constants/app_dimensions.dart';
import 'package:frantend/core/constants/app_text_styles.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/features/products/data/models/brand_model.dart';
import 'package:frantend/features/products/data/models/category_model.dart';
import 'package:frantend/features/products/data/models/unit_model.dart';
import 'package:frantend/features/products/presentation/cubit/brands_cubit.dart';
import 'package:frantend/features/products/presentation/cubit/brands_state.dart';
import 'package:frantend/features/products/presentation/cubit/categories_cubit.dart';
import 'package:frantend/features/products/presentation/cubit/categories_state.dart';
import 'package:frantend/features/products/presentation/cubit/product_form_cubit.dart';
import 'package:frantend/features/products/presentation/cubit/product_form_state.dart';
import 'package:frantend/features/products/presentation/cubit/units_cubit.dart';
import 'package:frantend/features/products/presentation/cubit/units_state.dart';
import 'package:frantend/features/products/presentation/widgets/quick_add_brand_dialog.dart';
import 'package:frantend/features/products/presentation/widgets/quick_add_category_dialog.dart';
import 'package:frantend/features/products/presentation/widgets/quick_add_unit_dialog.dart';
import 'package:frantend/features/products/presentation/utils/category_utils.dart';
import 'package:frantend/features/products/presentation/utils/variation_utils.dart';
import 'package:frantend/shared/widgets/buttons/primary_button.dart';
import 'package:frantend/shared/widgets/buttons/secondary_button.dart';
import 'package:frantend/shared/widgets/inputs/synced_text_field.dart';
import 'package:frantend/utils/app_alerts.dart';
import 'package:go_router/go_router.dart';
import 'package:frantend/core/utils/currency_label.dart';

class ProductFormPage extends StatelessWidget {
  const ProductFormPage({super.key, this.productId, this.taxRatesLoader});

  final String? productId;

  /// Active tax rates for the Tax section (tests pass their own).
  final Future<List<TaxRateModel>> Function()? taxRatesLoader;

  bool get isEdit => productId != null;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) {
            final cubit = sl<ProductFormCubit>();
            if (productId != null) {
              cubit.loadForEdit(productId!);
            } else {
              cubit.initCreate();
            }
            return cubit;
          },
        ),
        BlocProvider(create: (_) => sl<CategoriesCubit>()..load()),
        BlocProvider(create: (_) => sl<BrandsCubit>()..load()),
        BlocProvider(create: (_) => sl<UnitsCubit>()..load()),
      ],
      child: _ProductFormView(isEdit: isEdit, taxRatesLoader: taxRatesLoader),
    );
  }
}

class _ProductFormView extends StatefulWidget {
  const _ProductFormView({required this.isEdit, this.taxRatesLoader});

  final bool isEdit;
  final Future<List<TaxRateModel>> Function()? taxRatesLoader;

  @override
  State<_ProductFormView> createState() => _ProductFormViewState();
}

class _ProductFormViewState extends State<_ProductFormView>
    with SingleTickerProviderStateMixin {
  TabController? _tabController;
  int _tabCount = 3;
  List<TaxRateModel> _taxRates = const [];

  @override
  void initState() {
    super.initState();
    _loadTaxRates();
  }

  Future<void> _loadTaxRates() async {
    try {
      final loader = widget.taxRatesLoader ??
          (sl.isRegistered<GetTaxRatesUseCase>()
              ? () async => (await sl<GetTaxRatesUseCase>()()).fold((_) => <TaxRateModel>[], (r) => r)
              : null);
      if (loader == null) return;
      final rates = await loader();
      if (mounted) {
        setState(() => _taxRates = rates.where((r) => r.isActive).toList());
      }
    } catch (_) {
      // Offline: the dropdown keeps "Use business default".
    }
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  int _tabCountFor(ProductFormState state) {
    if (!widget.isEdit || !state.canManagePrices) return 3;
    return 4;
  }

  void _syncTabController(int count) {
    if (_tabController != null && _tabCount == count) return;
    _tabController?.dispose();
    _tabCount = count;
    _tabController = TabController(length: count, vsync: this);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProductFormCubit, ProductFormState>(
      listenWhen: (p, c) =>
          c.errors.containsKey('_general') || c.priceSaveSuccess,
      listener: (context, state) {
        _syncTabController(_tabCountFor(state));

        final err = state.errors['_general'];
        if (err != null) AppAlerts.showErrorMessage(context, err);

        if (state.priceSaveSuccess) {
          AppAlerts.showSuccessMessage(context, 'Price saved successfully');
          context.read<ProductFormCubit>().clearPriceSaveSuccess();
        }
      },
      builder: (context, state) {
        if (state.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        _syncTabController(_tabCountFor(state));
        final tabController = _tabController!;
        final showPricing = widget.isEdit && state.canManagePrices;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.spacingMd,
              ),
              child: Text(
                widget.isEdit ? 'Edit Product' : 'Add New Product',
                style: AppTextStyles.headlineMedium,
              ),
            ),
            const SizedBox(height: AppDimensions.spacingSm),
            TabBar(
              controller: tabController,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textSecondary,
              indicatorColor: AppColors.primary,
              isScrollable: true,
              tabs: [
                const Tab(text: 'Details'),
                const Tab(text: 'Variations'),
                const Tab(text: 'Barcodes'),
                if (showPricing) const Tab(text: 'Pricing'),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: tabController,
                children: [
                  SingleChildScrollView(
                    padding: const EdgeInsets.all(AppDimensions.spacingMd),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 900),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _BasicInfoCard(state: state),
                            const SizedBox(height: AppDimensions.spacingMd),
                            _StockCard(
                              state: state,
                              isEdit: widget.isEdit,
                            ),
                            const SizedBox(height: AppDimensions.spacingMd),
                            ProductTaxCard(
                              state: state,
                              cubit: context.read<ProductFormCubit>(),
                              rates: _taxRates,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SingleChildScrollView(
                    padding: const EdgeInsets.all(AppDimensions.spacingMd),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 900),
                        child: _VariationsCard(state: state),
                      ),
                    ),
                  ),
                  SingleChildScrollView(
                    padding: const EdgeInsets.all(AppDimensions.spacingMd),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 900),
                        child: _BarcodesCard(state: state),
                      ),
                    ),
                  ),
                  if (showPricing)
                    SingleChildScrollView(
                      padding: const EdgeInsets.all(AppDimensions.spacingMd),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 900),
                          child: _PricingTab(state: state),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            _BottomBar(state: state, isEdit: widget.isEdit),
          ],
        );
      },
    );
  }
}

class _PricingTab extends StatefulWidget {
  const _PricingTab({required this.state});

  final ProductFormState state;

  @override
  State<_PricingTab> createState() => _PricingTabState();
}

class _PricingTabState extends State<_PricingTab> {
  late final TextEditingController _priceController;
  late final TextEditingController _minQtyController;
  String? _lastSyncedPrice;
  String? _lastSyncedMinQty;

  @override
  void initState() {
    super.initState();
    _priceController = TextEditingController(
      text: widget.state.retailUnitPrice ?? '',
    );
    _minQtyController = TextEditingController(
      text: widget.state.minQty ?? '',
    );
    _lastSyncedPrice = widget.state.retailUnitPrice;
    _lastSyncedMinQty = widget.state.minQty;
  }

  @override
  void didUpdateWidget(covariant _PricingTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    final price = widget.state.retailUnitPrice;
    final minQty = widget.state.minQty;
    if (price != _lastSyncedPrice) {
      _lastSyncedPrice = price;
      _setKeepingCursorAtEnd(_priceController, price ?? '');
    }
    if (minQty != _lastSyncedMinQty) {
      _lastSyncedMinQty = minQty;
      _setKeepingCursorAtEnd(_minQtyController, minQty ?? '');
    }
  }

  static void _setKeepingCursorAtEnd(TextEditingController c, String text) {
    if (c.text == text) return;
    c.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  @override
  void dispose() {
    _priceController.dispose();
    _minQtyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ProductFormCubit>();
    final state = widget.state;
    final hasPrice =
        state.retailUnitPrice != null && state.retailUnitPrice!.isNotEmpty;

    if (state.isLoadingPrice) {
      return const _FormCard(
        title: 'Retail Pricing',
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return _FormCard(
      title: 'Retail Pricing',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasPrice)
            Container(
              padding: const EdgeInsets.all(AppDimensions.spacingMd),
              decoration: BoxDecoration(
                color: AppColors.inputFill,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.sell_outlined, color: AppColors.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Current retail price',
                          style: AppTextStyles.bodySmall,
                        ),
                        Text(
                          '$currencyLabel ${state.retailUnitPrice}',
                          style: AppTextStyles.titleMedium.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (state.minQty != null && state.minQty!.isNotEmpty)
                          Text(
                            'Min qty: ${DecimalUtils.plainQty(state.minQty)}',
                            style: AppTextStyles.bodySmall,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(AppDimensions.spacingMd),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, color: AppColors.warning, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'No price configured — cashier will be prompted to '
                      'enter price manually in POS',
                      style: AppTextStyles.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppDimensions.spacingLg),
          if (state.priceError != null) ...[
            Text(
              state.priceError!,
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            key: const Key('product-price'),
            controller: _priceController,
            decoration: InputDecoration(
              labelText: 'Price *',
              prefixText: '$currencyLabel ',
              helperText: 'Retail price on the default price list',
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: const [NumberInputFormatter(decimals: 2)],
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('product-min-qty'),
            controller: _minQtyController,
            decoration: const InputDecoration(
              labelText: 'Min Qty (optional)',
              helperText: 'Minimum quantity for this price tier',
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: const [NumberInputFormatter()],
          ),
          const SizedBox(height: AppDimensions.spacingLg),
          Align(
            alignment: Alignment.centerRight,
            child: SizedBox(
              width: 160,
              child: PrimaryButton(
                label: 'Set Price',
                isLoading: state.isSavingPrice,
                onPressed: state.isSavingPrice
                    ? null
                    : () async {
                        await cubit.saveProductPrice(
                          unitPrice: _priceController.text,
                          minQty: _minQtyController.text,
                        );
                      },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FormCard extends StatelessWidget {
  const _FormCard({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppDimensions.spacingLg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      // The cards hold ListTiles/switches, which paint on the nearest Material:
      // without one here they sit behind the white DecoratedBox (a debug
      // assertion, and invisible ink).
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(title, style: AppTextStyles.titleMedium),
                const Spacer(),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: AppDimensions.spacingMd),
            child,
          ],
        ),
      ),
    );
  }
}

class _BasicInfoCard extends StatelessWidget {
  const _BasicInfoCard({required this.state});

  final ProductFormState state;

  static const _productTypes = {
    'standard': 'Standard',
    'variant': 'Variant',
    'composite': 'Composite',
    'manufactured': 'Manufactured',
    'service': 'Service',
  };

  static const _trackingTypes = {
    'none': 'None',
    'batch': 'Batch',
    'serial': 'Serial',
    'expiry': 'Expiry',
  };

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ProductFormCubit>();

    return _FormCard(
      title: 'Basic Information',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SyncedTextField(
            key: const Key('product-name'),
            value: state.name,
            decoration: InputDecoration(
              labelText: 'Product Name *',
              errorText: state.errors['name'],
            ),
            onChanged: cubit.updateName,
          ),
          const SizedBox(height: 12),
          SyncedTextField(
            key: const Key('product-sku'),
            value: state.sku ?? '',
            decoration: const InputDecoration(
              labelText: 'SKU',
              helperText: 'Leave empty to auto-generate later',
            ),
            onChanged: (v) => cubit.updateSku(v.isEmpty ? null : v),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _CategoryDropdown(state: state)),
              const SizedBox(width: 12),
              Expanded(child: _BrandDropdown(state: state)),
            ],
          ),
          const SizedBox(height: 12),
          _BaseUnitDropdown(state: state),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: state.productType,
                  decoration: const InputDecoration(labelText: 'Product Type *'),
                  items: _productTypes.entries
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) cubit.updateProductType(v);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: state.trackingType,
                  decoration:
                      const InputDecoration(labelText: 'Tracking Type *'),
                  items: _trackingTypes.entries
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) cubit.updateTrackingType(v);
                  },
                ),
              ),
            ],
          ),
          if (state.trackingType == 'expiry') ...[
            const SizedBox(height: 12),
            AppNumberField(
              key: const Key('product-shelf-life'),
              value: state.shelfLifeDays?.toString() ?? '',
              allowDecimal: false,
              decoration: const InputDecoration(
                labelText: 'Shelf Life (days)',
                helperText: 'Used to calculate expiry alerts',
              ),
              onChanged: (v) => cubit.updateShelfLifeDays(int.tryParse(v)),
            ),
          ],
          const SizedBox(height: 4),
          SwitchListTile(
            key: const Key('product-track-expiry'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Track expiry'),
            subtitle: const Text(
              'For medicines and food. When you receive stock you must enter the '
              'batch number and expiry date, and the till sells the oldest or '
              'soonest-expiring batch first.',
            ),
            value: state.trackExpiry,
            onChanged: cubit.updateTrackExpiry,
          ),
          const SizedBox(height: 12),
          SyncedTextField(
            key: const Key('product-description'),
            value: state.description ?? '',
            decoration: const InputDecoration(labelText: 'Description'),
            maxLines: 3,
            onChanged: (v) => cubit.updateDescription(v.isEmpty ? null : v),
          ),
          const SizedBox(height: 12),
          _ImageUpload(state: state),
        ],
      ),
    );
  }
}

class _CategoryDropdown extends StatelessWidget {
  const _CategoryDropdown({required this.state});

  final ProductFormState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ProductFormCubit>();

    return BlocBuilder<CategoriesCubit, CategoriesState>(
      builder: (context, catState) {
        final categories = switch (catState) {
          CategoriesLoaded(:final categories) => categories,
          _ => <CategoryModel>[],
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('Category', style: AppTextStyles.labelLarge),
                TextButton(
                  onPressed: () async {
                    final created = await QuickAddCategoryDialog.show(context);
                    if (created != null) {
                      cubit.updateCategoryId(created.id);
                    }
                  },
                  child: const Text('+ New'),
                ),
              ],
            ),
            DropdownButtonFormField<String?>(
              value: _resolveCategoryValue(categories, state.selectedCategoryId),
              decoration: const InputDecoration(hintText: 'Select category'),
              items: [
                const DropdownMenuItem(value: null, child: Text('None')),
                ...flattenCategories(categories).map(
                  (c) => DropdownMenuItem(value: c.id, child: Text(c.name)),
                ),
              ],
              onChanged: cubit.updateCategoryId,
            ),
          ],
        );
      },
    );
  }
}

class _BrandDropdown extends StatelessWidget {
  const _BrandDropdown({required this.state});

  final ProductFormState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ProductFormCubit>();

    return BlocBuilder<BrandsCubit, BrandsState>(
      builder: (context, brandState) {
        final brands = switch (brandState) {
          BrandsLoaded(:final brands) => brands,
          _ => <BrandModel>[],
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('Brand', style: AppTextStyles.labelLarge),
                TextButton(
                  onPressed: () async {
                    final created = await QuickAddBrandDialog.show(context);
                    if (created != null) {
                      cubit.updateBrandId(created.id);
                    }
                  },
                  child: const Text('+ New'),
                ),
              ],
            ),
            DropdownButtonFormField<String?>(
              value: _resolveBrandValue(brands, state.selectedBrandId),
              decoration: const InputDecoration(hintText: 'Select brand'),
              items: [
                const DropdownMenuItem(value: null, child: Text('None')),
                ...brands.map(
                  (b) => DropdownMenuItem(value: b.id, child: Text(b.name)),
                ),
              ],
              onChanged: cubit.updateBrandId,
            ),
          ],
        );
      },
    );
  }
}

class _BaseUnitDropdown extends StatelessWidget {
  const _BaseUnitDropdown({required this.state});

  final ProductFormState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ProductFormCubit>();

    return BlocBuilder<UnitsCubit, UnitsState>(
      builder: (context, unitState) {
        final units = switch (unitState) {
          UnitsLoaded(:final units) => units,
          _ => <UnitModel>[],
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('Base Unit *', style: AppTextStyles.labelLarge),
                TextButton(
                  onPressed: () async {
                    final created = await QuickAddUnitDialog.show(context);
                    if (created != null) {
                      cubit.updateBaseUnitId(created.id);
                    }
                  },
                  child: const Text('+ New Unit'),
                ),
              ],
            ),
            DropdownButtonFormField<String?>(
              value: _resolveUnitValue(units, state.selectedBaseUnitId),
              decoration: InputDecoration(
                hintText: 'Select base unit',
                errorText: state.errors['base_unit_id'],
              ),
              items: units
                  .map(
                    (u) => DropdownMenuItem(
                      value: u.id,
                      child: Text('${u.name} (${u.symbol})'),
                    ),
                  )
                  .toList(),
              onChanged: cubit.updateBaseUnitId,
            ),
          ],
        );
      },
    );
  }
}

class _ImageUpload extends StatelessWidget {
  const _ImageUpload({required this.state});

  final ProductFormState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ProductFormCubit>();
    final previewUrl = state.imageUrl;
    final localPath = state.localImagePath;
    final hasPreview = (previewUrl != null && previewUrl.startsWith('http')) ||
        localPath != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: state.isUploadingImage ? null : cubit.pickAndUploadImage,
          borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
          child: Container(
            height: 120,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
              border: Border.all(color: AppColors.border),
              color: AppColors.inputFill,
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (hasPreview)
                  ClipRRect(
                    borderRadius:
                        BorderRadius.circular(AppDimensions.radiusMd),
                    child: previewUrl != null && previewUrl.startsWith('http')
                        ? Image.network(previewUrl, fit: BoxFit.contain)
                        : PickedImage(localPath!, fit: BoxFit.contain),
                  )
                else
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.upload_file_rounded,
                          color: AppColors.primary, size: 32),
                      const SizedBox(height: 8),
                      Text(
                        'Click to upload product image',
                        style: AppTextStyles.bodyMedium
                            .copyWith(fontWeight: FontWeight.w600),
                      ),
                      const Text(
                        'PNG or JPG — uploaded to cloud storage',
                        style: AppTextStyles.bodySmall,
                      ),
                    ],
                  ),
                if (state.isUploadingImage)
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.black38,
                      borderRadius:
                          BorderRadius.circular(AppDimensions.radiusMd),
                    ),
                    child: const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (state.imageUploadError != null) ...[
          const SizedBox(height: 8),
          Text(
            state.imageUploadError!,
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: state.isUploadingImage ? null : cubit.pickAndUploadImage,
            child: const Text('Retry upload'),
          ),
        ],
      ],
    );
  }
}

class _StockCard extends StatelessWidget {
  const _StockCard({required this.state, required this.isEdit});

  final ProductFormState state;
  final bool isEdit;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ProductFormCubit>();

    return _FormCard(
      title: 'Stock & Availability',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 24,
            children: [
              _ToggleRow(
                label: 'Is Sellable',
                value: state.isSellable,
                onChanged: cubit.updateIsSellable,
              ),
              _ToggleRow(
                label: 'Is Purchasable',
                value: state.isPurchasable,
                onChanged: cubit.updateIsPurchasable,
              ),
              if (isEdit)
                _ToggleRow(
                  label: 'Is Active',
                  value: state.isActive,
                  onChanged: cubit.updateIsActive,
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: AppNumberField(
                  key: const Key('product-min-stock'),
                  value: state.minStockLevel ?? '',
                  decoration: const InputDecoration(
                    labelText: 'Min Stock Level',
                    helperText: 'Used for low stock alerts',
                  ),
                  onChanged: (v) =>
                      cubit.updateMinStockLevel(v.isEmpty ? null : v),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppNumberField(
                  key: const Key('product-max-stock'),
                  value: state.maxStockLevel ?? '',
                  decoration: const InputDecoration(
                    labelText: 'Max Stock Level',
                    helperText: 'Used for low stock alerts',
                  ),
                  onChanged: (v) =>
                      cubit.updateMaxStockLevel(v.isEmpty ? null : v),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Switch(
          value: value,
          activeThumbColor: AppColors.primary,
          onChanged: onChanged,
        ),
        Text(label, style: AppTextStyles.bodyMedium),
      ],
    );
  }
}

class _VariationsCard extends StatelessWidget {
  const _VariationsCard({required this.state});

  final ProductFormState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ProductFormCubit>();

    return _FormCard(
      title: 'Variations',
      trailing: TextButton.icon(
        onPressed: cubit.addVariationRow,
        icon: const Icon(Icons.add, size: 18),
        label: const Text('Add Variation'),
      ),
      child: Column(
        children: [
          if (state.variations.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'A default variation will be created automatically if you skip this',
                style: AppTextStyles.bodySmall,
              ),
            ),
          ...state.variations.asMap().entries.map((entry) {
            final i = entry.key;
            final v = entry.value;
            return _VariationRow(index: i, item: v, canRemove: state.variations.length > 1);
          }),
        ],
      ),
    );
  }
}

class _VariationRow extends StatelessWidget {
  const _VariationRow({
    required this.index,
    required this.item,
    required this.canRemove,
  });

  final int index;
  final VariationFormItem item;
  final bool canRemove;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ProductFormCubit>();
    final units = switch (context.watch<UnitsCubit>().state) {
      UnitsLoaded(:final units) => units,
      _ => <UnitModel>[],
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: SyncedTextField(
              key: Key('variation-name-$index'),
              value: item.name,
              decoration: const InputDecoration(labelText: 'Name'),
              onChanged: (v) =>
                  cubit.updateVariationRow(index, item.copyWith(name: v)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SyncedTextField(
              key: Key('variation-sku-$index'),
              value: item.sku ?? '',
              decoration: const InputDecoration(labelText: 'SKU'),
              onChanged: (v) => cubit.updateVariationRow(
                index,
                item.copyWith(sku: v.isEmpty ? null : v),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonFormField<String?>(
              initialValue: item.unitId,
              decoration: const InputDecoration(labelText: 'Unit'),
              items: units
                  .map(
                    (u) => DropdownMenuItem(
                      value: u.id,
                      child: Text(u.symbol),
                    ),
                  )
                  .toList(),
              onChanged: (v) =>
                  cubit.updateVariationRow(index, item.copyWith(unitId: v)),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 90,
            child: AppNumberField(
              key: Key('variation-weight-$index'),
              value: item.weightGrams ?? '',
              decoration: const InputDecoration(labelText: 'Weight (g)'),
              onChanged: (v) => cubit.updateVariationRow(
                index,
                item.copyWith(weightGrams: v.isEmpty ? null : v),
              ),
            ),
          ),
          Checkbox(
            value: item.isDefault,
            onChanged: (_) => cubit.setDefaultVariation(index),
          ),
          const Text('Default', style: AppTextStyles.bodySmall),
          IconButton(
            onPressed: canRemove ? () => cubit.removeVariationRow(index) : null,
            icon: const Icon(Icons.remove_circle_outline),
            color: AppColors.error,
          ),
        ],
      ),
    );
  }
}

class _BarcodesCard extends StatelessWidget {
  const _BarcodesCard({required this.state});

  final ProductFormState state;

  static const _barcodeTypes = ['EAN13', 'UPC', 'CODE128', 'QR', 'Custom'];

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ProductFormCubit>();

    return _FormCard(
      title: 'Barcodes',
      trailing: TextButton.icon(
        onPressed: cubit.addBarcodeRow,
        icon: const Icon(Icons.add, size: 18),
        label: const Text('Add Barcode'),
      ),
      child: Column(
        children: state.barcodes.asMap().entries.map((entry) {
          final i = entry.key;
          final b = entry.value;
          return _BarcodeRow(index: i, item: b, barcodeTypes: _barcodeTypes);
        }).toList(),
      ),
    );
  }
}

class _BarcodeRow extends StatelessWidget {
  const _BarcodeRow({
    required this.index,
    required this.item,
    required this.barcodeTypes,
  });

  final int index;
  final BarcodeFormItem item;
  final List<String> barcodeTypes;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ProductFormCubit>();
    final formState = context.watch<ProductFormCubit>().state;

    final namedVariations = formState.variations
        .asMap()
        .entries
        .where((e) => e.value.name.trim().isNotEmpty)
        .toList();

    final selectedVariationKey = resolveVariationDropdownValue(
      formState.variations,
      item.variationId,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: SyncedTextField(
              key: Key('barcode-value-$index'),
              value: item.barcode,
              decoration: InputDecoration(
                labelText: 'Barcode',
                errorText: formState.errors['barcode_$index'],
                suffixIcon: Tooltip(
                  message: 'Click here then scan with USB scanner',
                  child: IconButton(
                    icon: const Icon(Icons.qr_code_scanner),
                    onPressed: () {},
                  ),
                ),
              ),
              onChanged: (v) =>
                  cubit.updateBarcodeRow(index, item.copyWith(barcode: v)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonFormField<String>(
              value: item.barcodeType,
              decoration: const InputDecoration(labelText: 'Type'),
              items: barcodeTypes
                  .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                  .toList(),
              onChanged: (v) {
                if (v != null) {
                  cubit.updateBarcodeRow(index, item.copyWith(barcodeType: v));
                }
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonFormField<String?>(
              value: selectedVariationKey,
              decoration: const InputDecoration(labelText: 'Variation'),
              items: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('All variations'),
                ),
                ...namedVariations.map(
                  (e) => DropdownMenuItem(
                    value: variationDropdownValue(e.value, e.key),
                    child: Text(e.value.name),
                  ),
                ),
              ],
              onChanged: (v) =>
                  cubit.updateBarcodeRow(index, item.copyWith(variationId: v)),
            ),
          ),
          Checkbox(
            value: item.isPrimary,
            onChanged: (_) => cubit.setPrimaryBarcode(index),
          ),
          const Text('Primary', style: AppTextStyles.bodySmall),
          IconButton(
            onPressed: () => cubit.removeBarcodeRow(index),
            icon: const Icon(Icons.remove_circle_outline),
            color: AppColors.error,
          ),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.state, required this.isEdit});

  final ProductFormState state;
  final bool isEdit;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ProductFormCubit>();

    return OfflineAwareBuilder(
      builder: (context, offline) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (offline)
            const Padding(
              padding: EdgeInsets.all(AppDimensions.spacingMd),
              child: OnlineOnlyBanner(message: OfflineMessages.editingNotice),
            ),
          _barBody(context, cubit, offline),
        ],
      ),
    );
  }

  Widget _barBody(BuildContext context, ProductFormCubit cubit, bool offline) {
    return Container(
      padding: const EdgeInsets.all(AppDimensions.spacingMd),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          SizedBox(
            width: 140,
            child: SecondaryButton(
              label: 'Cancel',
              onPressed: state.isSubmitting ? null : () => context.pop(),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 180,
            child: PrimaryButton(
              label: isEdit ? 'Update Product' : 'Save Product',
              isLoading: state.isSubmitting,
              onPressed: state.isSubmitting || offline
                  ? null
                  : () async {
                      final id = await cubit.submit();
                      if (!context.mounted || id == null) return;
                      AppAlerts.showSuccessMessage(
                        context,
                        isEdit ? 'Product updated' : 'Product created',
                      );
                      context.pop(true);
                    },
            ),
          ),
        ],
      ),
    );
  }
}

String? _resolveCategoryValue(
  List<CategoryModel> categories,
  String? selectedId,
) {
  if (selectedId == null) return null;
  return flattenCategories(categories).any((c) => c.id == selectedId)
      ? selectedId
      : null;
}

String? _resolveBrandValue(List<BrandModel> brands, String? selectedId) {
  if (selectedId == null) return null;
  return brands.any((b) => b.id == selectedId) ? selectedId : null;
}

String? _resolveUnitValue(List<UnitModel> units, String? selectedId) {
  if (selectedId == null) return null;
  return units.any((u) => u.id == selectedId) ? selectedId : null;
}
