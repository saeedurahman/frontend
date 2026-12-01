import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/session/access_cubit.dart';
import 'package:frantend/core/tax/tax_settings.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/pos/data/models/cart_item_model.dart';
import 'package:frantend/features/pos/data/models/customer_model.dart';
import 'package:frantend/features/pos/presentation/cubit/customer_picker_cubit.dart';
import 'package:frantend/features/pos/presentation/cubit/pos_cubit.dart';
import 'package:frantend/features/pos/presentation/cubit/pos_state.dart';
import 'package:frantend/features/sales/data/models/sale_response_model.dart';
import 'package:frantend/mobile/features/pos/mobile_customer_picker_sheet.dart';
import 'package:frantend/mobile/features/pos/mobile_held_orders_sheet.dart';
import 'package:frantend/mobile/features/pos/mobile_payment_sheet.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:frantend/shared/widgets/permission_gate.dart';

/// M2-S2 mobile Cart bottom sheet matching the approved Cart layout:
/// header w/ item count, held bills trigger, & Clear; customer selector card
/// with unsynced badge; swipe-to-remove items + +/- steppers; live summary
/// (Subtotal, Discount, tax groups, Rounding, Total); Hold + Pay CTA.
class MobileCartSheet extends StatefulWidget {
  const MobileCartSheet({
    super.key,
    required this.posCubit,
    this.userAccess,
    this.customerPickerCubit,
    this.onSaleCompleted,
  });

  final PosCubit posCubit;
  final UserAccess? userAccess;
  final CustomerPickerCubit? customerPickerCubit;
  final ValueChanged<SaleResponseModel>? onSaleCompleted;

  static Future<void> show(
    BuildContext context, {
    required PosCubit posCubit,
    UserAccess? userAccess,
    CustomerPickerCubit? customerPickerCubit,
    ValueChanged<SaleResponseModel>? onSaleCompleted,
  }) {
    return showAppBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MobileCartSheet(
        posCubit: posCubit,
        userAccess: userAccess,
        customerPickerCubit: customerPickerCubit,
        onSaleCompleted: onSaleCompleted,
      ),
    );
  }

  @override
  State<MobileCartSheet> createState() => _MobileCartSheetState();
}

class _MobileCartSheetState extends State<MobileCartSheet> {
  bool _selectedCustomerUnsynced = false;

  @override
  void initState() {
    super.initState();
    widget.posCubit.loadHeldOrders();
  }

  bool _can(BuildContext context, String permKey) {
    final override = widget.userAccess;
    if (override != null) return override.can(permKey);
    if (sl.isRegistered<AccessCubit>()) {
      return sl<AccessCubit>().state.can(permKey);
    }
    return hasPermission(context, permKey);
  }

  Future<void> _pickCustomer(
    BuildContext context,
    CustomerModel? current,
  ) async {
    final selection = await MobileCustomerPickerSheet.show(
      context,
      cubit: widget.customerPickerCubit,
      selectedCustomerId: current?.id,
      canSeeBalances: _can(context, Perm.customersBalanceView),
    );
    if (!mounted || selection == null) return;
    switch (selection) {
      case MobileWalkInSelected():
        setState(() => _selectedCustomerUnsynced = false);
        await widget.posCubit.selectCustomer(null);
      case MobileCustomerSelected(:final customer, :final unsynced):
        setState(() => _selectedCustomerUnsynced = unsynced);
        await widget.posCubit.selectCustomer(customer);
    }
  }

  Future<void> _openDiscountSheet(BuildContext context, PosState state) async {
    final applied = await showAppBottomSheet<(String, Decimal)?>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _DiscountSheetBody(
        initialMode: state.cartDiscountType ?? 'percentage',
        initialValue: state.cartDiscountDecimal > Decimal.zero
            ? state.cartDiscountDecimal.toString()
            : '',
        hasExistingDiscount: state.cartDiscountDecimal > Decimal.zero,
        onRemove: () => widget.posCubit.removeCartDiscount(),
      ),
    );
    if (applied != null) {
      widget.posCubit.applyCartDiscount(applied.$1, applied.$2);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;
    final canDiscount = _can(context, Perm.salesApplyDiscount);
    final canSeeBalances = _can(context, Perm.customersBalanceView);

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Container(
        decoration: BoxDecoration(
          color: AppDesignColors.canvas,
          borderRadius: AppDesignRadii.sheetTopRadius,
        ),
        child: BlocBuilder<PosCubit, PosState>(
          bloc: widget.posCubit,
          builder: (context, state) {
            final count = state.cartItems.length;
            final countLabel = count == 1 ? '1 item' : '$count items';

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppDesignSpacing.md,
                    AppDesignSpacing.md12,
                    AppDesignSpacing.md,
                    AppDesignSpacing.sm,
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppDesignColors.borderSubtle,
                          borderRadius: AppDesignRadii.pillRadius,
                        ),
                      ),
                      const SizedBox(height: AppDesignSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Cart · $countLabel',
                              style: AppDesignTypography.headlineMd.tnum,
                            ),
                          ),
                          if (state.heldOrders.isNotEmpty) ...[
                            TextButton(
                              onPressed: () => MobileHeldOrdersSheet.show(
                                context,
                                posCubit: widget.posCubit,
                              ),
                              child: Text(
                                'Held (${state.heldOrders.length})',
                                style: AppDesignTypography.labelMd.copyWith(
                                  color: AppDesignColors.primary,
                                ),
                              ),
                            ),
                          ],
                          if (count > 0)
                            TextButton(
                              onPressed: () {
                                widget.posCubit.clearCart();
                                setState(() => _selectedCustomerUnsynced = false);
                              },
                              child: Text(
                                l10n?.clearCartAction ?? 'Clear',
                                style: AppDesignTypography.labelMd.copyWith(
                                  color: AppDesignColors.primary,
                                ),
                              ),
                            ),
                          AppIconCircleButton(
                            icon: AppIcons.close,
                            semanticLabel: 'Close cart',
                            backgroundColor: AppDesignColors.surfaceWell,
                            borderColor: null,
                            onPressed: () {
                              if (Navigator.of(context).canPop()) {
                                Navigator.of(context).pop();
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (count == 0)
                  Padding(
                    padding: const EdgeInsets.all(AppDesignSpacing.xl),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppEmptyState(
                          illustration: AppIllustrations.emptyCatalog,
                          message: 'Your cart is empty.',
                          actionLabel: state.heldOrders.isNotEmpty
                              ? 'Resume held bill (${state.heldOrders.length})'
                              : null,
                          onAction: state.heldOrders.isNotEmpty
                              ? () => MobileHeldOrdersSheet.show(
                                    context,
                                    posCubit: widget.posCubit,
                                  )
                              : null,
                        ),
                      ],
                    ),
                  )
                else ...[
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(
                        AppDesignSpacing.md,
                        0,
                        AppDesignSpacing.md,
                        AppDesignSpacing.sm,
                      ),
                      children: [
                        _CustomerCard(
                          customer: state.selectedCustomer,
                          unsynced: _selectedCustomerUnsynced,
                          canSeeBalances: canSeeBalances,
                          notSyncedLabel:
                              l10n?.notSyncedYetLabel ?? 'Not synced yet',
                          changeLabel: l10n?.changeAction ?? 'Change',
                          onChange: () =>
                              _pickCustomer(context, state.selectedCustomer),
                        ),
                        const SizedBox(height: AppDesignSpacing.sm),
                        for (var i = 0; i < state.cartItems.length; i++) ...[
                          _SwipeableCartItemCard(
                            item: state.cartItems[i],
                            index: i,
                            removeLabel: l10n?.removeAction ?? 'Remove',
                            onDecrement: () {
                              HapticFeedback.selectionClick();
                              widget.posCubit.decrementQty(i);
                            },
                            onIncrement: () {
                              HapticFeedback.selectionClick();
                              widget.posCubit.incrementQty(i);
                            },
                            onRemove: () {
                              HapticFeedback.selectionClick();
                              widget.posCubit.removeFromCart(i);
                            },
                          ),
                          const SizedBox(height: AppDesignSpacing.sm),
                        ],
                        _CartSummaryCard(
                          state: state,
                          canDiscount: canDiscount,
                          addDiscountLabel:
                              l10n?.addDiscountAction ?? 'Add discount',
                          onAddDiscount: () => _openDiscountSheet(context, state),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(
                      AppDesignSpacing.md,
                      AppDesignSpacing.sm,
                      AppDesignSpacing.md,
                      AppDesignSpacing.md,
                    ),
                    decoration: const BoxDecoration(
                      color: AppDesignColors.surfaceCard,
                      border: Border(
                        top: BorderSide(color: AppDesignColors.borderSubtle),
                      ),
                    ),
                    child: SafeArea(
                      top: false,
                      child: Row(
                        children: [
                          AppButton(
                            label: l10n?.holdBillAction ?? 'Hold',
                            leadingIcon: AppIcons.holdPause,
                            variant: AppButtonVariant.secondary,
                            loading: state.isHoldingSale,
                            onPressed: state.isHoldingSale
                                ? null
                                : () async {
                                    final held = await showMobileHoldPromptSheet(
                                      context,
                                      posCubit: widget.posCubit,
                                    );
                                    if (held &&
                                        context.mounted &&
                                        Navigator.of(context).canPop()) {
                                      Navigator.of(context).pop();
                                    }
                                  },
                          ),
                          const SizedBox(width: AppDesignSpacing.sm),
                          Expanded(
                            child: AppButton(
                              label:
                                  'Pay ${formatPKR(state.displayGrandTotal, hideZeroDecimals: true)}',
                              onPressed: state.canProceedToPayment
                                  ? () async {
                                      final sale = await MobilePaymentSheet.show(
                                        context,
                                        posCubit: widget.posCubit,
                                        userAccess: widget.userAccess,
                                      );
                                      if (sale != null && context.mounted) {
                                        if (Navigator.of(context).canPop()) {
                                          Navigator.of(context).pop();
                                        }
                                        widget.onSaleCompleted?.call(sale);
                                      }
                                    }
                                  : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({
    required this.customer,
    required this.unsynced,
    required this.canSeeBalances,
    required this.notSyncedLabel,
    required this.changeLabel,
    required this.onChange,
  });

  final CustomerModel? customer;
  final bool unsynced;
  final bool canSeeBalances;
  final String notSyncedLabel;
  final String changeLabel;
  final VoidCallback onChange;

  static String _initialsOf(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return parts.isEmpty || parts.first.isEmpty
        ? '?'
        : parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = customer;
    final bal = c == null ? null : Decimal.tryParse(c.balance ?? '');
    String subtitle = 'Tap Change to link for Udhaar';
    if (c != null) {
      if (canSeeBalances && bal != null && bal < Decimal.zero) {
        subtitle = 'Owes ${formatPKR(-bal, hideZeroDecimals: true)}';
      } else if (canSeeBalances && bal != null && bal > Decimal.zero) {
        subtitle = 'Advance ${formatPKR(bal, hideZeroDecimals: true)}';
      } else {
        subtitle = c.phone?.trim().isNotEmpty == true
            ? c.phone!.trim()
            : 'Linked to this sale';
      }
    }

    return AppCard(
      onTap: onChange,
      padding: const EdgeInsets.symmetric(
        horizontal: AppDesignSpacing.md12,
        vertical: AppDesignSpacing.md12,
      ),
      child: Row(
        children: [
          c != null
              ? Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: AppDesignColors.infoTint,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      _initialsOf(c.name),
                      style: AppDesignTypography.labelMd.copyWith(
                        color: AppDesignColors.info,
                      ),
                    ),
                  ),
                )
              : Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: AppDesignColors.surfaceWell,
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: AppIcon(
                      AppIcons.user,
                      size: 18,
                      color: AppDesignColors.textSecondary,
                    ),
                  ),
                ),
          const SizedBox(width: AppDesignSpacing.md12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        c?.name ?? 'Walk-in customer (cash)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppDesignTypography.labelLg,
                      ),
                    ),
                    if (unsynced) ...[
                      const SizedBox(width: 6),
                      AppStatusPill(
                        label: notSyncedLabel,
                        tone: AppStatusTone.warning,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppDesignTypography.bodySm.tnum,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppDesignSpacing.xs),
          Text(
            changeLabel,
            style: AppDesignTypography.labelMd.copyWith(
              color: AppDesignColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SwipeableCartItemCard extends StatelessWidget {
  const _SwipeableCartItemCard({
    required this.item,
    required this.index,
    required this.removeLabel,
    required this.onDecrement,
    required this.onIncrement,
    required this.onRemove,
  });

  final CartItemModel item;
  final int index;
  final String removeLabel;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final unitText = '${formatPKR(item.unitPrice, hideZeroDecimals: true)} each';
    return ClipRRect(
      borderRadius: AppDesignRadii.cardRadius,
      child: Dismissible(
        key: ValueKey('cart-line-${item.productId}-${item.variationId ?? ''}-$index'),
        direction: DismissDirection.endToStart,
        onDismissed: (_) => onRemove(),
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.symmetric(horizontal: AppDesignSpacing.md),
          color: AppDesignColors.udhaar,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const AppIcon(
                AppIcons.close,
                size: 18,
                color: Colors.white,
              ),
              const SizedBox(height: 4),
              Text(
                removeLabel,
                style: AppDesignTypography.labelSm.copyWith(
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
        child: AppCard(
          padding: const EdgeInsets.all(AppDesignSpacing.md12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.productName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppDesignTypography.labelLg,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.variationName == null
                              ? unitText
                              : '${item.variationName} · $unitText',
                          style: AppDesignTypography.bodySm.tnum,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppDesignSpacing.sm),
                  Text(
                    formatPKR(item.lineTotal, hideZeroDecimals: true),
                    style: AppDesignTypography.titleMd.tnum,
                  ),
                ],
              ),
              const SizedBox(height: AppDesignSpacing.md12),
              Row(
                children: [
                  Container(
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppDesignColors.surfaceCard,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppDesignColors.borderSubtle),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _StepperButton(
                          icon: AppIcons.minus,
                          semanticLabel: 'Decrease ${item.productName}',
                          onTap: onDecrement,
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: 36),
                          child: Center(
                            child: Text(
                              item.qty.toString(),
                              style: AppDesignTypography.labelLg.tnum,
                            ),
                          ),
                        ),
                        _StepperButton(
                          icon: AppIcons.plus,
                          semanticLabel: 'Increase ${item.productName}',
                          onTap: onIncrement,
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: onRemove,
                    child: Text(
                      removeLabel,
                      style: AppDesignTypography.labelMd.copyWith(
                        color: AppDesignColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
  });

  final AppIcons icon;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 40,
          height: 40,
          child: Center(
            child: AppIcon(
              icon,
              size: 16,
              color: AppDesignColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _CartSummaryCard extends StatelessWidget {
  const _CartSummaryCard({
    required this.state,
    required this.canDiscount,
    required this.addDiscountLabel,
    required this.onAddDiscount,
  });

  final PosState state;
  final bool canDiscount;
  final String addDiscountLabel;
  final VoidCallback onAddDiscount;

  @override
  Widget build(BuildContext context) {
    final hasDiscount = state.displayTotalDiscount > Decimal.zero;
    return AppCard(
      padding: const EdgeInsets.all(AppDesignSpacing.md12),
      child: Column(
        children: [
          _SummaryLine(
            label: 'Subtotal',
            value: formatPKR(state.displaySubtotal, hideZeroDecimals: true),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text('Discount', style: AppDesignTypography.bodyMd),
              const Spacer(),
              if (hasDiscount) ...[
                Text(
                  '-${formatPKR(state.displayTotalDiscount, hideZeroDecimals: true)}',
                  style: AppDesignTypography.labelMd
                      .copyWith(color: AppDesignColors.warning)
                      .tnum,
                ),
                if (canDiscount) const SizedBox(width: 8),
              ],
              if (canDiscount)
                GestureDetector(
                  onTap: onAddDiscount,
                  child: Text(
                    hasDiscount ? 'Edit' : addDiscountLabel,
                    style: AppDesignTypography.labelMd.copyWith(
                      color: AppDesignColors.primary,
                    ),
                  ),
                )
              else if (!hasDiscount)
                Text('Rs. 0', style: AppDesignTypography.bodyMd.tnum),
            ],
          ),
          for (final g in state.displayTaxGroups) ...[
            const SizedBox(height: 6),
            _SummaryLine(
              label: g.title(TaxSettingsHolder.current.label),
              value: formatPKR(g.tax, hideZeroDecimals: true),
            ),
          ],
          const SizedBox(height: 6),
          _SummaryLine(
            label: 'Rounding',
            value: formatPKR(state.displayRounding, hideZeroDecimals: true),
          ),
          const SizedBox(height: AppDesignSpacing.sm),
          const Divider(),
          const SizedBox(height: AppDesignSpacing.sm),
          Row(
            children: [
              Text('Total', style: AppDesignTypography.titleMd),
              const Spacer(),
              Text(
                formatPKR(state.displayGrandTotal, hideZeroDecimals: true),
                style: AppDesignTypography.titleMd.tnum,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(label, style: AppDesignTypography.bodyMd),
        const Spacer(),
        Text(value, style: AppDesignTypography.bodyMd.tnum),
      ],
    );
  }
}

class _DiscountSheetBody extends StatefulWidget {
  const _DiscountSheetBody({
    required this.initialMode,
    required this.initialValue,
    required this.hasExistingDiscount,
    required this.onRemove,
  });

  final String initialMode;
  final String initialValue;
  final bool hasExistingDiscount;
  final VoidCallback onRemove;

  @override
  State<_DiscountSheetBody> createState() => _DiscountSheetBodyState();
}

class _DiscountSheetBodyState extends State<_DiscountSheetBody> {
  late String _mode = widget.initialMode;
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.initialValue);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppDesignSpacing.md,
        AppDesignSpacing.md12,
        AppDesignSpacing.md,
        AppDesignSpacing.md + inset,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppLocalizations.of(context)?.addDiscountAction ?? 'Add discount',
            style: AppDesignTypography.headlineMd,
          ),
          const SizedBox(height: AppDesignSpacing.sm),
          AppSegmentedTabs<String>(
            selected: _mode,
            onChanged: (next) => setState(() => _mode = next),
            items: const [
              AppSegmentedTabItem(
                value: 'percentage',
                label: 'Percent (%)',
                icon: AppIcons.posSale,
              ),
              AppSegmentedTabItem(
                value: 'fixed',
                label: 'Amount (Rs.)',
                icon: AppIcons.payCash,
              ),
            ],
          ),
          const SizedBox(height: AppDesignSpacing.md12),
          AppTextField(
            label: _mode == 'percentage' ? 'Discount %' : 'Discount amount',
            hint: _mode == 'percentage' ? 'e.g. 10' : 'e.g. 50',
            controller: _ctrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          const SizedBox(height: AppDesignSpacing.md),
          Row(
            children: [
              if (widget.hasExistingDiscount) ...[
                Expanded(
                  child: AppButton(
                    label: 'Remove',
                    variant: AppButtonVariant.destructive,
                    onPressed: () {
                      widget.onRemove();
                      Navigator.of(context).pop();
                    },
                  ),
                ),
                const SizedBox(width: AppDesignSpacing.sm),
              ],
              Expanded(
                child: AppButton(
                  label: 'Apply',
                  onPressed: () {
                    final v = Decimal.tryParse(_ctrl.text.trim());
                    if (v == null || v <= Decimal.zero) return;
                    if (_mode == 'percentage' && v > Decimal.fromInt(100)) {
                      return;
                    }
                    Navigator.of(context).pop((_mode, v));
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
