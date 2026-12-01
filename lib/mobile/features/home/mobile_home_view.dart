import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/storage/preferences_storage.dart';
import 'package:frantend/features/customers/presentation/cubit/customers_list_cubit.dart';
import 'package:frantend/features/customers/presentation/cubit/customers_list_state.dart';
import 'package:frantend/features/pos/presentation/cubit/customer_picker_cubit.dart';
import 'package:frantend/features/pos/presentation/cubit/pos_cubit.dart';
import 'package:frantend/features/pos/presentation/cubit/pos_state.dart';
import 'package:frantend/features/suppliers/presentation/cubit/suppliers_list_cubit.dart';
import 'package:frantend/features/suppliers/presentation/cubit/suppliers_list_state.dart';
import 'package:frantend/mobile/features/home/mobile_home_parties_body.dart';
import 'package:frantend/mobile/features/home/mobile_home_sale_body.dart';
import 'package:frantend/mobile/gallery/home_view_mode.dart';
import 'package:frantend/mobile/shell/mobile_access_map.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Real production Home workspace used by [MobileShellPage] and debug previews.
/// Owns zero hardcoded sample items: reads live catalog, stock, pricing, tax,
/// shifts, suppliers, and customers through shared cubits.
class MobileHomeContent extends StatefulWidget {
  const MobileHomeContent({
    super.key,
    required this.permittedModes,
    this.posCubit,
    this.customersCubit,
    this.suppliersCubit,
    this.initialGrid,
    this.columns = 2,
    this.preferences,
    this.counterName = 'Main counter',
    this.branchId,
    this.autoInitCubits = true,
    this.onReviewCart,
    this.onChangeCustomer,
    this.onBarcodeTap,
    this.userAccess,
    this.customerPickerCubit,
    this.onViewSalesHistory,
  });

  final List<MobileHomeMode> permittedModes;
  final PosCubit? posCubit;
  final CustomersListCubit? customersCubit;
  final SuppliersListCubit? suppliersCubit;
  final bool? initialGrid;
  final int columns;
  final PreferencesStorage? preferences;
  final String counterName;
  final String? branchId;
  final bool autoInitCubits;
  final VoidCallback? onReviewCart;
  final VoidCallback? onChangeCustomer;
  final VoidCallback? onBarcodeTap;
  final UserAccess? userAccess;
  final CustomerPickerCubit? customerPickerCubit;
  final VoidCallback? onViewSalesHistory;

  @override
  State<MobileHomeContent> createState() => _MobileHomeContentState();
}

class _MobileHomeContentState extends State<MobileHomeContent> {
  late MobileHomeMode _mode = widget.permittedModes.isNotEmpty
      ? widget.permittedModes.first
      : MobileHomeMode.sale;

  PosCubit? _posCubit;
  bool _ownsPosCubit = false;
  CustomersListCubit? _customersCubit;
  bool _ownsCustomersCubit = false;
  SuppliersListCubit? _suppliersCubit;
  bool _ownsSuppliersCubit = false;

  bool? _manualGridOverride;
  bool _resolvedDefaultFromCatalog = false;
  late bool _isGrid;

  final _saleSearchController = TextEditingController();
  final _suppliersSearchController = TextEditingController();
  final _customersSearchController = TextEditingController();

  PreferencesStorage? get _prefs {
    if (widget.preferences != null) return widget.preferences;
    return sl.isRegistered<PreferencesStorage>()
        ? sl<PreferencesStorage>()
        : null;
  }

  @override
  void initState() {
    super.initState();
    _initCubits();
    _initViewMode();
  }

  void _initCubits() {
    if (widget.posCubit != null) {
      _posCubit = widget.posCubit;
    } else if (sl.isRegistered<PosCubit>()) {
      _posCubit = sl<PosCubit>();
      _ownsPosCubit = true;
    }

    if (widget.customersCubit != null) {
      _customersCubit = widget.customersCubit;
    } else if (sl.isRegistered<CustomersListCubit>()) {
      _customersCubit = sl<CustomersListCubit>();
      _ownsCustomersCubit = true;
    }

    if (widget.suppliersCubit != null) {
      _suppliersCubit = widget.suppliersCubit;
    } else if (sl.isRegistered<SuppliersListCubit>()) {
      _suppliersCubit = sl<SuppliersListCubit>();
      _ownsSuppliersCubit = true;
    }

    if (widget.autoInitCubits && _posCubit != null) {
      final s = _posCubit!.state;
      if (s.products.isEmpty && s.isLoadingProducts) {
        unawaited(_posCubit!.init());
      }
    }
  }

  void _initViewMode() {
    if (widget.initialGrid != null) {
      _isGrid = widget.initialGrid!;
      return;
    }
    final saved = _prefs?.getMobileHomeViewMode();
    if (saved != null) {
      _isGrid = saved == HomeProductViewMode.grid.storageValue;
      _resolvedDefaultFromCatalog = true;
      return;
    }
    final products = _posCubit?.state.products ?? const [];
    final withImages = products
        .where((p) => AppProductThumbnail.resolveImageUrl(p.imageUrl) != null)
        .length;
    final resolved = resolveDefaultHomeViewMode(
      totalProducts: products.length,
      productsWithImages: withImages,
      savedMode: saved,
    );
    _isGrid = resolved == HomeProductViewMode.grid;
    if (products.isNotEmpty) {
      _resolvedDefaultFromCatalog = true;
    }
  }

  @override
  void didUpdateWidget(covariant MobileHomeContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.permittedModes.contains(_mode) &&
        widget.permittedModes.isNotEmpty) {
      _mode = widget.permittedModes.first;
    }
    if (widget.branchId != null &&
        widget.branchId != oldWidget.branchId) {
      if (_posCubit != null && _posCubit!.state.branchId != widget.branchId) {
        unawaited(_posCubit!.switchBranch(widget.branchId!));
      }
      if (_suppliersCubit != null) {
        unawaited(_suppliersCubit!.onBranchChanged(widget.branchId));
      }
    }
  }

  @override
  void dispose() {
    _saleSearchController.dispose();
    _suppliersSearchController.dispose();
    _customersSearchController.dispose();
    if (_ownsPosCubit) {
      unawaited(_posCubit?.close() ?? Future<void>.value());
    }
    if (_ownsCustomersCubit) {
      unawaited(_customersCubit?.close() ?? Future<void>.value());
    }
    if (_ownsSuppliersCubit) {
      unawaited(_suppliersCubit?.close() ?? Future<void>.value());
    }
    super.dispose();
  }

  void _toggleViewMode() {
    final next = !_isGrid;
    setState(() {
      _isGrid = next;
      _manualGridOverride = next;
    });
    final mode = next ? HomeProductViewMode.grid : HomeProductViewMode.list;
    unawaited(_prefs?.setMobileHomeViewMode(mode.storageValue));
  }

  void _onModeChanged(MobileHomeMode next) {
    ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
    setState(() => _mode = next);
    if (next == MobileHomeMode.purchase &&
        _suppliersCubit != null &&
        _suppliersCubit!.state is SuppliersListInitial) {
      unawaited(_suppliersCubit!.load());
    } else if (next == MobileHomeMode.customers &&
        _customersCubit != null &&
        _customersCubit!.state is CustomersListInitial) {
      unawaited(_customersCubit!.load());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final modes = widget.permittedModes;

    final headerTop = modes.length > 1
        ? Padding(
            padding: const EdgeInsets.only(bottom: AppDesignSpacing.sm),
            child: AppSegmentedTabs<MobileHomeMode>(
              selected: _mode,
              onChanged: _onModeChanged,
              items: [
                for (final m in modes)
                  switch (m) {
                    MobileHomeMode.sale => AppSegmentedTabItem(
                      value: MobileHomeMode.sale,
                      label: l10n?.tabSale ?? 'Sale',
                      icon: AppIcons.posSale,
                    ),
                    MobileHomeMode.purchase => AppSegmentedTabItem(
                      value: MobileHomeMode.purchase,
                      label: l10n?.tabPurchase ?? 'Purchase',
                      icon: AppIcons.posPurchase,
                    ),
                    MobileHomeMode.customers => AppSegmentedTabItem(
                      value: MobileHomeMode.customers,
                      label: l10n?.tabCustomers ?? 'Customers',
                      icon: AppIcons.posCustomers,
                    ),
                  },
              ],
            ),
          )
        : const SizedBox.shrink();

    if (_mode == MobileHomeMode.purchase && _suppliersCubit != null) {
      return MobileHomePartiesBody.suppliers(
        cubit: _suppliersCubit!,
        headerTop: headerTop,
        searchController: _suppliersSearchController,
      );
    }

    if (_mode == MobileHomeMode.customers && _customersCubit != null) {
      return MobileHomePartiesBody.customers(
        cubit: _customersCubit!,
        headerTop: headerTop,
        searchController: _customersSearchController,
      );
    }

    final posCubit = _posCubit;
    if (posCubit == null) {
      return CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  headerTop,
                  const AppEmptyState(
                    illustration: AppIllustrations.emptyCatalog,
                    message: 'POS session not initialized yet.',
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return BlocListener<PosCubit, PosState>(
      bloc: posCubit,
      listenWhen: (prev, next) =>
          !_resolvedDefaultFromCatalog &&
          prev.products.isEmpty &&
          next.products.isNotEmpty,
      listener: (context, state) {
        if (widget.initialGrid != null || _manualGridOverride != null) {
          _resolvedDefaultFromCatalog = true;
          return;
        }
        final saved = _prefs?.getMobileHomeViewMode();
        final withImages = state.products
            .where(
              (p) => AppProductThumbnail.resolveImageUrl(p.imageUrl) != null,
            )
            .length;
        final resolved = resolveDefaultHomeViewMode(
          totalProducts: state.products.length,
          productsWithImages: withImages,
          savedMode: saved,
        );
        setState(() {
          _isGrid = resolved == HomeProductViewMode.grid;
          _resolvedDefaultFromCatalog = true;
        });
      },
      child: MobileHomeSaleBody(
        posCubit: posCubit,
        headerTop: headerTop,
        searchController: _saleSearchController,
        isGrid: _isGrid,
        columns: widget.columns,
        counterName: widget.counterName,
        onToggleViewMode: _toggleViewMode,
        onBarcodeTap: widget.onBarcodeTap,
        onChangeCustomer: widget.onChangeCustomer,
        onReviewCart: widget.onReviewCart,
        userAccess: widget.userAccess,
        customerPickerCubit: widget.customerPickerCubit,
        onViewSalesHistory: widget.onViewSalesHistory,
      ),
    );
  }
}
