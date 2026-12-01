import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/features/pos/presentation/cubit/pos_cubit.dart';
import 'package:frantend/features/pos/presentation/models/add_to_cart_outcome.dart';
import 'package:frantend/features/pos/presentation/models/add_to_cart_result.dart';
import 'package:frantend/features/products/data/models/product_list_item_model.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Shared M2 add-to-cart orchestration used by both the Home catalog and
/// Camera Barcode Scanner so variation, manual price, and expiry prompts share
/// one code path without business logic inside widgets.
abstract final class MobilePosAddHelper {
  static Future<bool> add(
    BuildContext context,
    PosCubit posCubit,
    ProductListItemModel product, {
    required Decimal qty,
    String? variationId,
    Decimal? manualUnitPrice,
    bool confirmExpired = false,
    bool showAddedSnackBar = false,
  }) async {
    final outcome = await posCubit.addToCart(
      product,
      qty: qty,
      variationId: variationId,
      manualUnitPrice: manualUnitPrice,
      confirmExpired: confirmExpired,
    );
    if (!context.mounted) return false;
    return handleOutcome(
      context,
      posCubit,
      product,
      outcome,
      qty: qty,
      variationId: variationId,
      manualUnitPrice: manualUnitPrice,
      showAddedSnackBar: showAddedSnackBar,
    );
  }

  static Future<bool> handleOutcome(
    BuildContext context,
    PosCubit posCubit,
    ProductListItemModel product,
    AddToCartOutcome outcome, {
    required Decimal qty,
    String? variationId,
    Decimal? manualUnitPrice,
    bool showAddedSnackBar = false,
  }) async {
    switch (outcome.result) {
      case AddToCartResult.added:
        HapticFeedback.selectionClick();
        if (outcome.message != null && outcome.message!.isNotEmpty) {
          showNotice(context, outcome.message!);
        } else if (showAddedSnackBar) {
          showNotice(context, 'Added ${product.name}');
        }
        return true;
      case AddToCartResult.insufficientStock:
        showNotice(context, outcome.message ?? 'Not enough stock available.');
        return false;
      case AddToCartResult.expiredBlocked:
        showNotice(
          context,
          outcome.message ?? 'This batch is expired and cannot be sold.',
        );
        return false;
      case AddToCartResult.needsExpiryConfirm:
        final proceed = await _confirmExpiredSale(
          context,
          product.name,
          outcome.message,
        );
        if (proceed && context.mounted) {
          return add(
            context,
            posCubit,
            product,
            qty: qty,
            variationId: variationId,
            manualUnitPrice: manualUnitPrice,
            confirmExpired: true,
            showAddedSnackBar: showAddedSnackBar,
          );
        }
        return false;
      case AddToCartResult.syncFailed:
        showNotice(context, outcome.message ?? 'Could not add item right now.');
        return false;
      case AddToCartResult.needsPrice:
        return _promptManualPrice(
          context,
          posCubit,
          product,
          variationId: outcome.pendingPrice?.variationId,
          qty: qty,
          showAddedSnackBar: showAddedSnackBar,
        );
      case AddToCartResult.needsVariation:
        return _pickVariation(
          context,
          posCubit,
          product,
          qty: qty,
          showAddedSnackBar: showAddedSnackBar,
        );
    }
  }

  static Future<bool> _pickVariation(
    BuildContext context,
    PosCubit posCubit,
    ProductListItemModel product, {
    required Decimal qty,
    required bool showAddedSnackBar,
  }) async {
    final details = await posCubit.getProductDetails(product.id);
    if (!context.mounted || details == null || details.variations.isEmpty) {
      return false;
    }
    final chosen = await showAppBottomSheet<String>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(AppDesignSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(product.name, style: AppDesignTypography.headlineSm),
            const SizedBox(height: AppDesignSpacing.sm),
            for (final v in details.variations) ...[
              AppCard(
                onTap: () => Navigator.of(ctx).pop(v.id),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDesignSpacing.md12,
                  vertical: AppDesignSpacing.md12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(v.name, style: AppDesignTypography.labelMd),
                    ),
                    const AppIcon(
                      AppIcons.chevronRight,
                      size: 16,
                      color: AppDesignColors.textSecondary,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppDesignSpacing.sm),
            ],
          ],
        ),
      ),
    );
    if (chosen != null && context.mounted) {
      return add(
        context,
        posCubit,
        product,
        qty: qty,
        variationId: chosen,
        showAddedSnackBar: showAddedSnackBar,
      );
    }
    return false;
  }

  static Future<bool> _promptManualPrice(
    BuildContext context,
    PosCubit posCubit,
    ProductListItemModel product, {
    String? variationId,
    required Decimal qty,
    required bool showAddedSnackBar,
  }) async {
    final ctrl = TextEditingController();
    final entered = await showDialog<Decimal>(
      context: context,
      barrierColor: AppDesignColors.scrim,
      builder: (ctx) => AlertDialog(
        title: Text(product.name, style: AppDesignTypography.headlineSm),
        content: AppTextField(
          label: 'Selling price',
          hint: 'Enter price in Rs.',
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          AppButton(
            label: 'Add',
            onPressed: () {
              final parsed = Decimal.tryParse(ctrl.text.trim());
              if (parsed != null && parsed > Decimal.zero) {
                Navigator.of(ctx).pop(parsed);
              }
            },
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (entered != null && context.mounted) {
      return add(
        context,
        posCubit,
        product,
        qty: qty,
        variationId: variationId,
        manualUnitPrice: entered,
        showAddedSnackBar: showAddedSnackBar,
      );
    }
    return false;
  }

  static Future<bool> _confirmExpiredSale(
    BuildContext context,
    String productName,
    String? message,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: AppDesignColors.scrim,
      builder: (ctx) => AlertDialog(
        title: Text(productName, style: AppDesignTypography.headlineSm),
        content: Text(
          message ?? 'This batch is near or past expiry. Sell anyway?',
          style: AppDesignTypography.bodyMd,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          AppButton(
            label: 'Add anyway',
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  static void showNotice(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(milliseconds: 1800),
        ),
      );
  }
}
