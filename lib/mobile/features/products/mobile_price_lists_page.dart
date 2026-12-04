import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/core/utils/decimal_utils.dart';
import 'package:frantend/features/products/data/models/price_list_detail_models.dart';
import 'package:frantend/features/products/presentation/cubit/price_lists_cubit.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// M5-S2 Price Lists view & edit screen backed by shared [PriceListsCubit].
class MobilePriceListsPage extends StatefulWidget {
  const MobilePriceListsPage({
    super.key,
    required this.access,
    this.cubit,
  });

  final UserAccess access;
  final PriceListsCubit? cubit;

  static Future<void> open(
    BuildContext context, {
    required UserAccess access,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => MobilePriceListsPage(access: access),
      ),
    );
  }

  @override
  State<MobilePriceListsPage> createState() => _MobilePriceListsPageState();
}

class _MobilePriceListsPageState extends State<MobilePriceListsPage> {
  late final PriceListsCubit _cubit = widget.cubit ?? sl<PriceListsCubit>();
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.cubit == null) {
      unawaited(_cubit.loadPriceLists());
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    if (widget.cubit == null) {
      unawaited(_cubit.close());
    }
    super.dispose();
  }

  Future<void> _editItem(PriceListItemDetailModel item) async {
    if (!widget.access.can(Perm.productsManagePrices)) return;
    final result = await showAppBottomSheet<({String price, String minQty})>(
      context: context,
      builder: (_) => _PriceItemSheet(item: item),
    );
    if (result != null && mounted) {
      await _cubit.savePriceItem(
        productId: item.productId,
        variationId: item.variationId,
        price: result.price,
        minQty: result.minQty,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final canManage = widget.access.can(Perm.productsManagePrices);
    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      appBar: AppBar(
        backgroundColor: AppDesignColors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const AppIcon(AppIcons.back, size: 22),
        ),
        title: const Text('Price lists'),
      ),
      body: BlocConsumer<PriceListsCubit, PriceListsState>(
        bloc: _cubit,
        listenWhen: (a, b) =>
            a.errorMessage != b.errorMessage ||
            a.successMessage != b.successMessage,
        listener: (context, state) {
          final msg = state.errorMessage ?? state.successMessage;
          if (msg != null) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(msg)));
            _cubit.clearMessages();
          }
        },
        builder: (context, state) {
          if (state.isLoadingLists && state.priceLists.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.listsError != null && state.priceLists.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
              child: AppErrorState(
                message: state.listsError!,
                onRetry: _cubit.loadPriceLists,
              ),
            );
          }

          return Column(
            children: [
              AppHorizontalFade(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(
                    AppDesignSpacing.screenHorizontal,
                    AppDesignSpacing.sm,
                    AppDesignSpacing.screenHorizontal,
                    AppDesignSpacing.xs,
                  ),
                  child: Row(
                    children: [
                      for (var i = 0; i < state.priceLists.length; i++) ...[
                        if (i > 0) const SizedBox(width: AppDesignSpacing.xs),
                        _ListChip(
                          label: state.priceLists[i].name,
                          selected:
                              state.priceLists[i].id == state.selectedListId,
                          onTap: () =>
                              _cubit.selectList(state.priceLists[i].id),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppDesignSpacing.screenHorizontal,
                  AppDesignSpacing.xs,
                  AppDesignSpacing.screenHorizontal,
                  AppDesignSpacing.sm,
                ),
                child: AppSearchField(
                  controller: _searchCtrl,
                  hint: 'Search product price',
                  onChanged: (q) => _cubit.loadItems(search: q),
                ),
              ),
              Expanded(
                child: state.isLoadingItems
                    ? const Center(child: CircularProgressIndicator())
                    : state.items.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(
                          AppDesignSpacing.screenHorizontal,
                        ),
                        child: AppEmptyState(
                          illustration: AppIllustrations.emptyCatalog,
                          message: 'No prices found in this list.',
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(
                          AppDesignSpacing.screenHorizontal,
                          0,
                          AppDesignSpacing.screenHorizontal,
                          AppDesignSpacing.lg,
                        ),
                        itemCount: state.items.length,
                        itemBuilder: (context, index) {
                          final item = state.items[index];
                          final price =
                              Decimal.tryParse(item.unitPrice) ?? Decimal.zero;
                          return Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppDesignSpacing.sm,
                            ),
                            child: Material(
                              color: AppDesignColors.surfaceCard,
                              borderRadius: BorderRadius.circular(
                                AppDesignRadii.card,
                              ),
                              child: InkWell(
                                onTap: canManage ? () => _editItem(item) : null,
                                borderRadius: BorderRadius.circular(
                                  AppDesignRadii.card,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.all(
                                    AppDesignSpacing.md12,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(
                                      AppDesignRadii.card,
                                    ),
                                    border: Border.all(
                                      color: AppDesignColors.borderSubtle,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.productName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppDesignTypography.titleMd,
                                            ),
                                            Text(
                                              'Min qty: ${DecimalUtils.plainQty(item.minQty)}'
                                              '${item.variationName != null ? ' · ${item.variationName}' : ''}',
                                              style: AppDesignTypography.bodySm,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: AppDesignSpacing.sm),
                                      Text(
                                        formatPKR(price, hideZeroDecimals: true),
                                        style: AppDesignTypography.currencyRow
                                            .copyWith(
                                              color: AppDesignColors.primary,
                                            ),
                                      ),
                                      if (canManage) ...[
                                        const SizedBox(
                                          width: AppDesignSpacing.xs,
                                        ),
                                        const AppIcon(
                                          AppIcons.edit,
                                          size: 16,
                                          color: AppDesignColors.textSecondary,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ListChip extends StatelessWidget {
  const _ListChip({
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

/// Edits one price of a list. Scrolls when the keyboard leaves little room,
/// so the fields and "Save price" stay reachable; the sheet never grows
/// past the status bar (see [showAppBottomSheet]).
class _PriceItemSheet extends StatefulWidget {
  const _PriceItemSheet({required this.item});

  final PriceListItemDetailModel item;

  @override
  State<_PriceItemSheet> createState() => _PriceItemSheetState();
}

class _PriceItemSheetState extends State<_PriceItemSheet> {
  // Owned by the sheet: they live exactly as long as its fields.
  late final _price = TextEditingController(text: widget.item.unitPrice);
  late final _minQty = TextEditingController(
    text: DecimalUtils.plainQty(widget.item.minQty),
  );
  String? _priceError;
  String? _minQtyError;

  @override
  void dispose() {
    _price.dispose();
    _minQty.dispose();
    super.dispose();
  }

  void _save() {
    final price = _price.text.trim();
    final minQty = _minQty.text.trim().isEmpty ? '1' : _minQty.text.trim();
    final priceValue = Decimal.tryParse(price);
    final qtyValue = Decimal.tryParse(minQty);
    setState(() {
      _priceError = priceValue == null || priceValue < Decimal.zero
          ? 'Enter a price, e.g. 120'
          : null;
      _minQtyError = qtyValue == null || qtyValue <= Decimal.zero
          ? 'Enter a quantity above 0'
          : null;
    });
    if (_priceError != null || _minQtyError != null) return;
    Navigator.of(context).pop((price: price, minQty: minQty));
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return SingleChildScrollView(
      key: const Key('price-item-sheet'),
      padding: const EdgeInsets.fromLTRB(
        AppDesignSpacing.md,
        AppDesignSpacing.sm,
        AppDesignSpacing.md,
        AppDesignSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(item.productName, style: AppDesignTypography.headlineSm),
          if (item.variationName != null) ...[
            const SizedBox(height: 2),
            Text(item.variationName!, style: AppDesignTypography.bodySm),
          ],
          const SizedBox(height: AppDesignSpacing.md),
          TextField(
            key: const Key('price-item-price'),
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: 'Unit price (Rs.)',
              errorText: _priceError,
            ),
          ),
          const SizedBox(height: AppDesignSpacing.sm),
          TextField(
            key: const Key('price-item-min-qty'),
            controller: _minQty,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            decoration: InputDecoration(
              labelText: 'Minimum qty',
              errorText: _minQtyError,
            ),
          ),
          const SizedBox(height: AppDesignSpacing.md),
          AppButton(
            key: const Key('price-item-save'),
            label: 'Save price',
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
