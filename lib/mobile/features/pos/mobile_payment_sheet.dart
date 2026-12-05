import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/api_error_parser.dart';
import 'package:frantend/core/error/app_error_mapper.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/session/access_cubit.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/core/utils/decimal_utils.dart';
import 'package:frantend/features/pos/data/models/customer_model.dart';
import 'package:frantend/features/pos/data/models/payment_line_model.dart';
import 'package:frantend/features/pos/domain/errors/pos_errors.dart';
import 'package:frantend/features/pos/domain/usecases/pos_local_usecases.dart'
    show ShiftPolicy;
import 'package:frantend/features/pos/domain/utils/payment_allocator.dart';
import 'package:frantend/features/pos/domain/utils/payment_planner.dart';
import 'package:frantend/features/pos/presentation/cubit/pos_cubit.dart';
import 'package:frantend/features/pos/presentation/cubit/pos_state.dart';
import 'package:frantend/features/sales/data/models/sale_response_model.dart';
import 'package:frantend/mobile/features/pos/mobile_receipt_preview_sheet.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:frantend/shared/widgets/permission_gate.dart';

class _MethodSpec {
  const _MethodSpec({
    required this.id,
    required this.method,
    required this.label,
    required this.icon,
    this.walletLabel,
  });

  final String id;
  final String method;
  final String label;
  final AppIcons icon;
  final String? walletLabel;
}

const _paymentMethods = [
  _MethodSpec(
    id: 'cash',
    method: PaymentMethods.cash,
    label: 'Cash',
    icon: AppIcons.payCash,
  ),
  _MethodSpec(
    id: 'card',
    method: PaymentMethods.card,
    label: 'Card',
    icon: AppIcons.payCard,
  ),
  _MethodSpec(
    id: 'easypaisa',
    method: PaymentMethods.wallet,
    label: 'Easypaisa',
    icon: AppIcons.payMobile,
    walletLabel: 'Easypaisa',
  ),
  _MethodSpec(
    id: 'jazzcash',
    method: PaymentMethods.wallet,
    label: 'JazzCash',
    icon: AppIcons.payMobile,
    walletLabel: 'JazzCash',
  ),
  _MethodSpec(
    id: 'bank',
    method: PaymentMethods.bankTransfer,
    label: 'Bank',
    icon: AppIcons.payBank,
  ),
  _MethodSpec(
    id: 'credit',
    method: PaymentMethods.credit,
    label: 'Udhaar',
    icon: AppIcons.navKhata,
  ),
];

class _ActivePayLine {
  _ActivePayLine({
    required this.spec,
    required String initialAmount,
  }) : controller = TextEditingController(text: initialAmount);

  final _MethodSpec spec;
  final TextEditingController controller;

  PaymentInput toInput() => PaymentInput(
        method: spec.method,
        entered: Decimal.tryParse(controller.text.trim()) ?? Decimal.zero,
        walletLabel: spec.walletLabel,
      );

  void dispose() => controller.dispose();
}

/// M2-S2 Payment bottom sheet implementing split payments, quick cash chips,
/// live change calculation, Udhaar credit-limit breakdown with owner override,
/// and offline sale submission through [PosCubit.submitSale].
class MobilePaymentSheet extends StatefulWidget {
  const MobilePaymentSheet({
    super.key,
    required this.posCubit,
    this.userAccess,
  });

  final PosCubit posCubit;
  final UserAccess? userAccess;

  static Future<SaleResponseModel?> show(
    BuildContext context, {
    required PosCubit posCubit,
    UserAccess? userAccess,
  }) {
    return showAppBottomSheet<SaleResponseModel>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MobilePaymentSheet(
        posCubit: posCubit,
        userAccess: userAccess,
      ),
    );
  }

  @override
  State<MobilePaymentSheet> createState() => _MobilePaymentSheetState();
}

class _MobilePaymentSheetState extends State<MobilePaymentSheet> {
  final List<_ActivePayLine> _lines = [];
  bool _initialized = false;
  String? _error;
  ({String message, CreditNumbers? numbers})? _serverCreditBlock;

  @override
  void initState() {
    super.initState();
    widget.posCubit.refreshSelectedCustomer();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final due = widget.posCubit.state.displayGrandTotal;
      _lines.add(
        _ActivePayLine(
          spec: _paymentMethods.first,
          initialAmount: due > Decimal.zero ? DecimalUtils.format(due) : '',
        ),
      );
    }
  }

  @override
  void dispose() {
    for (final line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  bool _can(BuildContext context, String permKey) {
    final override = widget.userAccess;
    if (override != null) return override.can(permKey);
    if (sl.isRegistered<AccessCubit>()) {
      return sl<AccessCubit>().state.can(permKey);
    }
    return hasPermission(context, permKey);
  }

  PaymentAllocation _allocation(PosState state, bool canSeeBalance) {
    return PaymentPlanner.allocate(
      total: state.displayGrandTotal,
      inputs: _lines.map((l) => l.toInput()),
      customer: state.selectedCustomer,
      canSeeBalance: canSeeBalance,
    );
  }

  void _toggleMethod(
    _MethodSpec spec,
    PosState state,
    bool canSeeBalance,
  ) {
    final existingIdx = _lines.indexWhere((l) => l.spec.id == spec.id);
    if (existingIdx != -1) {
      setState(() {
        _serverCreditBlock = null;
        _error = null;
        final removed = _lines.removeAt(existingIdx);
        removed.dispose();
      });
      return;
    }

    if (!PaymentPlanner.canAddMethod(
      method: spec.method,
      hasCustomer: state.selectedCustomer != null,
      existingMethods: _lines.map((l) => l.spec.method),
    )) {
      setState(() {
        _error = state.selectedCustomer == null
            ? 'Select a customer in Cart before selling on Udhaar.'
            : 'Udhaar is already added.';
      });
      return;
    }

    HapticFeedback.selectionClick();
    final alloc = _allocation(state, canSeeBalance);
    final prefill = PaymentPlanner.prefill(alloc);
    setState(() {
      _serverCreditBlock = null;
      _error = null;
      _lines.add(
        _ActivePayLine(
          spec: spec,
          initialAmount: spec.method == PaymentMethods.credit
              ? ''
              : (prefill > Decimal.zero ? DecimalUtils.format(prefill) : ''),
        ),
      );
    });
  }

  List<Decimal> _quickChipsFor(Decimal due) {
    final base = due.ceil().toBigInt().toInt();
    if (base <= 0) return const [];
    final candidates = <int>{
      base,
      ((base + 49) ~/ 50) * 50,
      ((base + 99) ~/ 100) * 100,
      if (base < 500) 500 else if (base < 1000) 1000 else 5000,
    }.toList()
      ..sort();
    return candidates.take(4).map(Decimal.fromInt).toList();
  }

  Future<void> _submit(
    PosState state,
    bool canSeeBalance, {
    bool creditOverride = false,
  }) async {
    final alloc = _allocation(state, canSeeBalance);
    if (!alloc.canComplete && !(creditOverride && alloc.canOverride)) {
      return;
    }

    setState(() {
      _error = null;
      _serverCreditBlock = null;
    });

    try {
      SaleResponseModel sale;
      try {
        sale = await widget.posCubit.submitSale(
          alloc.lines,
          creditOverride: creditOverride,
        );
      } on ExpiredStockWarningException catch (warning) {
        if (!mounted) return;
        final sell = await showAppConfirmDialog(
          context: context,
          title: 'Expired stock in this bill',
          message: warning.message,
          confirmLabel: 'Sell anyway',
        );
        if (sell != true) return;
        sale = await widget.posCubit.submitSale(
          alloc.lines,
          confirmExpired: true,
          creditOverride: creditOverride,
        );
      }
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      Navigator.of(context).pop(sale);
    } on CreditLimitExceededException catch (e) {
      if (!mounted) return;
      final credit = PaymentPlanner.creditContext(
        state.selectedCustomer,
        canSeeBalance: canSeeBalance,
      );
      setState(() {
        _serverCreditBlock = (
          message: e.message,
          numbers: e.numbers ??
              (canSeeBalance ? credit.numbersAfter(alloc.creditAmount) : null),
        );
      });
    } on ShiftRequiredException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = AppErrorMapper.map(e).message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canSeeBalance = _can(context, Perm.customersBalanceView);
    final canCreditOverride = _can(context, Perm.customersCreditOverride);
    final canOpenShift = _can(context, Perm.shiftsOpen);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.90;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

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
            final alloc = _allocation(state, canSeeBalance);
            final hasShift = state.activeShift != null;
            final ready =
                hasShift && state.canProceedToPayment && !state.isSubmittingSale;
            final canComplete = ready && alloc.canComplete;
            final hasCashLine =
                _lines.any((l) => l.spec.method == PaymentMethods.cash);
            final hasCreditLine =
                _lines.any((l) => l.spec.method == PaymentMethods.credit);

            final creditCtx = PaymentPlanner.creditContext(
              state.selectedCustomer,
              canSeeBalance: canSeeBalance,
            );
            final creditNumbers = _serverCreditBlock?.numbers ??
                (alloc.overLimit
                    ? creditCtx.numbersAfter(alloc.creditAmount)
                    : null);
            final showCreditBlock =
                _serverCreditBlock != null || alloc.overLimit;

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppDesignSpacing.md,
                    AppDesignSpacing.md12,
                    AppDesignSpacing.md,
                    AppDesignSpacing.xs,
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
                              l10n?.paymentTitle ?? 'Payment',
                              style: AppDesignTypography.headlineMd,
                            ),
                          ),
                          AppIconCircleButton(
                            icon: AppIcons.close,
                            semanticLabel: 'Close payment',
                            backgroundColor: AppDesignColors.surfaceWell,
                            borderColor: null,
                            onPressed: state.isSubmittingSale
                                ? null
                                : () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      AppDesignSpacing.md,
                      0,
                      AppDesignSpacing.md,
                      AppDesignSpacing.md + bottomInset,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n?.amountDueLabel ?? 'Amount due',
                          textAlign: TextAlign.center,
                          style: AppDesignTypography.labelSm,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          formatPKR(
                            state.displayGrandTotal,
                            hideZeroDecimals: true,
                          ),
                          textAlign: TextAlign.center,
                          style: AppDesignTypography.currencyHero.tnum,
                        ),
                        const SizedBox(height: AppDesignSpacing.md12),
                        if (!hasShift) ...[
                          _OpenShiftInlineCard(
                            isOpening: state.isOpeningShift,
                            canOpen: canOpenShift,
                            error: state.openShiftError,
                            onOpen: () =>
                                widget.posCubit.openShift(Decimal.zero, null),
                          ),
                          const SizedBox(height: AppDesignSpacing.md12),
                        ],
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            crossAxisSpacing: 8,
                            mainAxisSpacing: 8,
                            mainAxisExtent: 68,
                          ),
                          itemCount: _paymentMethods.length,
                          itemBuilder: (context, i) {
                            final spec = _paymentMethods[i];
                            final selected =
                                _lines.any((l) => l.spec.id == spec.id);
                            final disabled = spec.method == PaymentMethods.credit &&
                                state.selectedCustomer == null;
                            return _MethodTile(
                              spec: spec,
                              selected: selected,
                              disabled: disabled,
                              onTap: () =>
                                  _toggleMethod(spec, state, canSeeBalance),
                            );
                          },
                        ),
                        if (hasCreditLine &&
                            state.selectedCustomer != null &&
                            canSeeBalance) ...[
                          const SizedBox(height: AppDesignSpacing.md12),
                          _CustomerCreditSummaryBar(
                            customer: state.selectedCustomer!,
                            credit: creditCtx,
                          ),
                        ],
                        if (_lines.any(
                              (l) => l.spec.method != PaymentMethods.credit,
                            )) ...[
                          const SizedBox(height: AppDesignSpacing.md12),
                          _SplitPaymentCard(
                            lines: _lines,
                            due: state.displayGrandTotal,
                            showQuickCash: hasCashLine,
                            quickChips: _quickChipsFor(
                              PaymentPlanner.dueExcluding(
                                total: state.displayGrandTotal,
                                others: _lines
                                    .where((l) => l.spec.method != PaymentMethods.cash)
                                    .map((l) => l.toInput()),
                              ),
                            ),
                            onChanged: () => setState(() {}),
                            onRemove: (line) {
                              setState(() {
                                _lines.remove(line);
                                line.dispose();
                              });
                            },
                            onQuickCash: (amount) {
                              final cash = _lines.firstWhere(
                                (l) => l.spec.method == PaymentMethods.cash,
                              );
                              cash.controller.text = DecimalUtils.format(amount);
                              setState(() {});
                            },
                          ),
                        ],
                        if (alloc.remaining > Decimal.zero) ...[
                          const SizedBox(height: AppDesignSpacing.sm),
                          AppCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppDesignSpacing.md12,
                              vertical: AppDesignSpacing.sm,
                            ),
                            backgroundColor: AppDesignColors.warningTint,
                            borderColor: AppDesignColors.warning,
                            child: Row(
                              children: [
                                Text(
                                  'Remaining',
                                  style: AppDesignTypography.labelMd,
                                ),
                                const Spacer(),
                                Text(
                                  formatPKR(
                                    alloc.remaining,
                                    hideZeroDecimals: true,
                                  ),
                                  style: AppDesignTypography.labelLg.tnum,
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (alloc.hasChange) ...[
                          const SizedBox(height: AppDesignSpacing.md12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppDesignSpacing.md,
                              vertical: AppDesignSpacing.md12,
                            ),
                            decoration: BoxDecoration(
                              color: AppDesignColors.primaryTint,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                Text(
                                  l10n?.changeToGiveLabel ?? 'Change to give',
                                  style: AppDesignTypography.labelLg.copyWith(
                                    color: AppDesignColors.primary,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  formatPKR(
                                    alloc.change,
                                    hideZeroDecimals: true,
                                  ),
                                  style: AppDesignTypography.headlineMd
                                      .copyWith(color: AppDesignColors.primary)
                                      .tnum,
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (showCreditBlock) ...[
                          const SizedBox(height: AppDesignSpacing.md12),
                          _CreditLimitWarningCard(
                            customerName:
                                state.selectedCustomer?.name ?? 'Customer',
                            message: _serverCreditBlock?.message ??
                                alloc.error ??
                                'Credit limit reached',
                            numbers: creditNumbers,
                            saleAmount: alloc.creditAmount,
                            canOverride: canCreditOverride,
                            overrideLabel: l10n?.allowAnywayOwnerAction ??
                                'Allow anyway (owner)',
                            onAllowAnyway: ready
                                ? () => _submit(
                                      state,
                                      canSeeBalance,
                                      creditOverride: true,
                                    )
                                : null,
                          ),
                        ] else if (alloc.error != null) ...[
                          const SizedBox(height: AppDesignSpacing.sm),
                          Text(
                            alloc.error!,
                            style: AppDesignTypography.bodySm.copyWith(
                              color: AppDesignColors.udhaar,
                            ),
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: AppDesignSpacing.sm),
                          Text(
                            _error!,
                            style: AppDesignTypography.bodySm.copyWith(
                              color: AppDesignColors.udhaar,
                            ),
                          ),
                        ],
                      ],
                    ),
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
                    child: AppButton(
                      label: l10n?.completeSaleAction ?? 'Complete sale',
                      loading: state.isSubmittingSale,
                      onPressed: canComplete
                          ? () => _submit(state, canSeeBalance)
                          : null,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MethodTile extends StatelessWidget {
  const _MethodTile({
    required this.spec,
    required this.selected,
    required this.disabled,
    required this.onTap,
  });

  final _MethodSpec spec;
  final bool selected;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = disabled
        ? AppDesignColors.textTertiary
        : (selected ? AppDesignColors.primary : AppDesignColors.textPrimary);

    return AppCard(
      onTap: onTap,
      backgroundColor:
          selected ? AppDesignColors.primaryTint : AppDesignColors.surfaceCard,
      borderColor:
          selected ? AppDesignColors.primary : AppDesignColors.borderSubtle,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppIcon(
            selected ? AppIcons.check : spec.icon,
            size: 18,
            color: fg,
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              spec.label,
              maxLines: 1,
              style: AppDesignTypography.labelSm.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

class _SplitPaymentCard extends StatelessWidget {
  const _SplitPaymentCard({
    required this.lines,
    required this.due,
    required this.showQuickCash,
    required this.quickChips,
    required this.onChanged,
    required this.onRemove,
    required this.onQuickCash,
  });

  final List<_ActivePayLine> lines;
  final Decimal due;
  final bool showQuickCash;
  final List<Decimal> quickChips;
  final VoidCallback onChanged;
  final ValueChanged<_ActivePayLine> onRemove;
  final ValueChanged<Decimal> onQuickCash;

  @override
  Widget build(BuildContext context) {
    final editableLines =
        lines.where((l) => l.spec.method != PaymentMethods.credit).toList();
    return AppCard(
      padding: const EdgeInsets.all(AppDesignSpacing.md12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppLocalizations.of(context)?.splitPaymentLabel ?? 'Split payment',
            style: AppDesignTypography.labelSm,
          ),
          const SizedBox(height: AppDesignSpacing.sm),
          for (var i = 0; i < editableLines.length; i++) ...[
            if (i > 0) const SizedBox(height: AppDesignSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: Text(
                    editableLines[i].spec.label,
                    style: AppDesignTypography.labelLg,
                  ),
                ),
                SizedBox(
                  width: 132,
                  child: TextField(
                    controller: editableLines[i].controller,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textAlign: TextAlign.right,
                    style: AppDesignTypography.labelLg.tnum,
                    decoration: InputDecoration(
                      prefixText: 'Rs. ',
                      isDense: true,
                      filled: true,
                      fillColor: AppDesignColors.canvas,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: AppDesignColors.borderSubtle,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: AppDesignColors.borderSubtle,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: AppDesignColors.primary,
                          width: 1.5,
                        ),
                      ),
                    ),
                    onChanged: (_) => onChanged(),
                  ),
                ),
                const SizedBox(width: 6),
                AppIconCircleButton(
                  icon: AppIcons.close,
                  semanticLabel: 'Remove ${editableLines[i].spec.label}',
                  visualSize: 36,
                  backgroundColor: Colors.transparent,
                  borderColor: null,
                  iconColor: AppDesignColors.textSecondary,
                  onPressed: () => onRemove(editableLines[i]),
                ),
              ],
            ),
          ],
          if (showQuickCash && quickChips.isNotEmpty) ...[
            const SizedBox(height: AppDesignSpacing.md12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 0; i < quickChips.length; i++)
                  AppQuickChip(
                    label: i == 0
                        ? 'Exact'
                        : formatPKR(quickChips[i], hideZeroDecimals: true),
                    onTap: () => onQuickCash(quickChips[i]),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _CustomerCreditSummaryBar extends StatelessWidget {
  const _CustomerCreditSummaryBar({
    required this.customer,
    required this.credit,
  });

  final CustomerModel customer;
  final CreditContext credit;

  @override
  Widget build(BuildContext context) {
    final avail = credit.available;
    return AppCard(
      padding: const EdgeInsets.all(AppDesignSpacing.md12),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: _StatCol(
              label: '${customer.name} owes',
              value: formatPKR(credit.alreadyOwed, hideZeroDecimals: true),
              valueColor: credit.alreadyOwed > Decimal.zero
                  ? AppDesignColors.udhaar
                  : AppDesignColors.textPrimary,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: _StatCol(
              label: 'Limit',
              value: credit.creditLimit == null || credit.creditLimit! <= Decimal.zero
                  ? 'No limit'
                  : formatPKR(credit.creditLimit!, hideZeroDecimals: true),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: _StatCol(
              label: 'Available',
              value: avail == null
                  ? 'Unlimited'
                  : formatPKR(avail, hideZeroDecimals: true),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCol extends StatelessWidget {
  const _StatCol({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppDesignTypography.labelSm,
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppDesignTypography.labelLg
              .copyWith(color: valueColor ?? AppDesignColors.textPrimary)
              .tnum,
        ),
      ],
    );
  }
}

class _CreditLimitWarningCard extends StatelessWidget {
  const _CreditLimitWarningCard({
    required this.customerName,
    required this.message,
    required this.numbers,
    required this.saleAmount,
    required this.canOverride,
    required this.overrideLabel,
    required this.onAllowAnyway,
  });

  final String customerName;
  final String message;
  final CreditNumbers? numbers;
  final Decimal saleAmount;
  final bool canOverride;
  final String overrideLabel;
  final VoidCallback? onAllowAnyway;

  @override
  Widget build(BuildContext context) {
    final owesNow = numbers == null
        ? null
        : (numbers!.balance < Decimal.zero ? -numbers!.balance : Decimal.zero);
    final newOwe = numbers == null
        ? null
        : (numbers!.wouldBe < Decimal.zero ? -numbers!.wouldBe : Decimal.zero);
    final overBy = numbers != null && newOwe != null
        ? (newOwe - numbers!.limit > Decimal.zero
            ? newOwe - numbers!.limit
            : Decimal.zero)
        : null;

    return AppCard(
      borderColor: AppDesignColors.warning,
      padding: const EdgeInsets.all(AppDesignSpacing.md12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppDesignColors.warningTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Center(
                  child: AppIcon(
                    AppIcons.warning,
                    size: 20,
                    color: AppDesignColors.warning,
                  ),
                ),
              ),
              const SizedBox(width: AppDesignSpacing.md12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLocalizations.of(context)?.creditLimitReachedTitle ??
                          'Credit limit reached',
                      style: AppDesignTypography.labelLg.copyWith(
                        color: AppDesignColors.warning,
                      ),
                    ),
                    Text(
                      numbers != null
                          ? 'This udhaar is above $customerName\'s limit'
                          : message,
                      style: AppDesignTypography.bodySm,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (owesNow != null && newOwe != null && overBy != null) ...[
            const SizedBox(height: AppDesignSpacing.md12),
            _LedgerRow(
              label: 'Owes now',
              value: formatPKR(owesNow, hideZeroDecimals: true),
            ),
            const SizedBox(height: 4),
            _LedgerRow(
              label: 'This sale',
              value: formatPKR(saleAmount, hideZeroDecimals: true),
            ),
            const SizedBox(height: 4),
            _LedgerRow(
              label: 'New balance',
              value: formatPKR(newOwe, hideZeroDecimals: true),
              bold: true,
            ),
            const SizedBox(height: 4),
            _LedgerRow(
              label: 'Over limit by',
              value: formatPKR(overBy, hideZeroDecimals: true),
              bold: true,
              valueColor: AppDesignColors.udhaar,
            ),
          ],
          const SizedBox(height: AppDesignSpacing.md12),
          if (canOverride)
            AppButton(
              key: const ValueKey('mobile-credit-allow-anyway'),
              label: overrideLabel,
              leadingIcon: AppIcons.lock,
              variant: AppButtonVariant.secondary,
              onPressed: onAllowAnyway,
            )
          else
            Text(
              'Ask the business owner to approve an over-limit udhaar sale, or collect payment now.',
              key: const ValueKey('mobile-credit-no-override'),
              style: AppDesignTypography.bodySm,
            ),
        ],
      ),
    );
  }
}

class _LedgerRow extends StatelessWidget {
  const _LedgerRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final style = bold ? AppDesignTypography.labelLg : AppDesignTypography.bodyMd;
    return Row(
      children: [
        Text(
          label,
          style: bold
              ? AppDesignTypography.labelLg
              : AppDesignTypography.bodyMd.copyWith(
                  color: AppDesignColors.textSecondary,
                ),
        ),
        const Spacer(),
        Text(
          value,
          style: style
              .copyWith(color: valueColor ?? AppDesignColors.textPrimary)
              .tnum,
        ),
      ],
    );
  }
}

/// "Open shift first" with its button. Why a shift could not be opened (the
/// device's or the server's reason, or a missing permission) is shown under
/// it: opening never fails silently.
class _OpenShiftInlineCard extends StatelessWidget {
  const _OpenShiftInlineCard({
    required this.isOpening,
    required this.canOpen,
    required this.onOpen,
    this.error,
  });

  final bool isOpening;
  final bool canOpen;
  final VoidCallback onOpen;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final reason = error ?? (canOpen ? null : ShiftPolicy.noPermission);
    return AppCard(
      backgroundColor: AppDesignColors.warningTint,
      borderColor: AppDesignColors.warning,
      padding: const EdgeInsets.all(AppDesignSpacing.md12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const AppIcon(
                AppIcons.warning,
                size: 18,
                color: AppDesignColors.warning,
              ),
              const SizedBox(width: AppDesignSpacing.sm),
              Expanded(
                child: Text(
                  ShiftRequiredException.needsShift,
                  style: AppDesignTypography.labelMd,
                ),
              ),
              AppButton(
                label: 'Open shift',
                height: 40,
                loading: isOpening,
                onPressed: canOpen && !isOpening ? onOpen : null,
              ),
            ],
          ),
          if (reason != null) ...[
            const SizedBox(height: AppDesignSpacing.sm),
            Text(
              reason,
              key: const ValueKey('open-shift-error'),
              style: AppDesignTypography.bodySm
                  .copyWith(color: AppDesignColors.udhaar),
            ),
          ],
        ],
      ),
    );
  }
}

/// Compact M2-S2 completion sheet confirming the recorded offline/online sale,
/// displaying change due and an amber `"Not synced yet"` badge until synced.
class MobileSaleCompleteSheet extends StatelessWidget {
  const MobileSaleCompleteSheet({
    super.key,
    required this.sale,
    this.onViewSalesHistory,
  });

  final SaleResponseModel sale;
  final VoidCallback? onViewSalesHistory;

  static Future<void> show(
    BuildContext context, {
    required SaleResponseModel sale,
    VoidCallback? onViewSalesHistory,
  }) {
    return showAppBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MobileSaleCompleteSheet(
        sale: sale,
        onViewSalesHistory: onViewSalesHistory,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final total = Decimal.tryParse(sale.totalAmount) ?? Decimal.zero;
    var change = Decimal.zero;
    for (final p in sale.payments) {
      final t = Decimal.tryParse(p.tenderedAmount ?? '');
      final a = Decimal.tryParse(p.amount);
      if (t != null && a != null && t > a) {
        change += t - a;
      } else {
        final cg = Decimal.tryParse(p.changeGiven ?? '');
        if (cg != null && cg > Decimal.zero) change += cg;
      }
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDesignSpacing.md,
        AppDesignSpacing.md12,
        AppDesignSpacing.md,
        AppDesignSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: AppDesignColors.primary,
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: AppIcon(AppIcons.check, size: 28, color: Colors.white),
              ),
            ),
          ),
          const SizedBox(height: AppDesignSpacing.sm),
          Text(
            'Sale complete',
            textAlign: TextAlign.center,
            style: AppDesignTypography.headlineMd,
          ),
          const SizedBox(height: 4),
          Text(
            formatPKR(total, hideZeroDecimals: true),
            textAlign: TextAlign.center,
            style: AppDesignTypography.currencyHero
                .copyWith(color: AppDesignColors.primary)
                .tnum,
          ),
          if (change > Decimal.zero) ...[
            const SizedBox(height: 4),
            Text(
              'Give change: ${formatPKR(change, hideZeroDecimals: true)}',
              textAlign: TextAlign.center,
              style: AppDesignTypography.labelLg.tnum,
            ),
          ],
          if (sale.offline) ...[
            const SizedBox(height: AppDesignSpacing.sm),
            Center(
              child: AppStatusPill(
                label: l10n?.notSyncedYetLabel ?? 'Not synced yet',
                tone: AppStatusTone.warning,
              ),
            ),
          ],
          const SizedBox(height: AppDesignSpacing.md12),
          AppCard(
            padding: const EdgeInsets.all(AppDesignSpacing.md12),
            child: Column(
              children: [
                _LedgerRow(
                  label: 'Receipt',
                  value: sale.saleNumber ?? sale.clientReceiptNo ?? 'Local',
                ),
                const SizedBox(height: 4),
                _LedgerRow(
                  label: 'Items',
                  value: '${sale.lines.length}',
                ),
                if (sale.customer != null) ...[
                  const SizedBox(height: 4),
                  _LedgerRow(
                    label: 'Customer',
                    value: sale.customer!.name,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppDesignSpacing.md),
          AppButton(
            label: 'Receipt & Share',
            leadingIcon: AppIcons.share,
            variant: AppButtonVariant.secondary,
            onPressed: () => MobileReceiptPreviewSheet.show(
              context,
              sale: sale,
            ),
          ),
          const SizedBox(height: AppDesignSpacing.sm),
          if (onViewSalesHistory != null) ...[
            AppButton(
              label: 'View in Sales',
              variant: AppButtonVariant.secondary,
              onPressed: () {
                Navigator.of(context).pop();
                onViewSalesHistory!();
              },
            ),
            const SizedBox(height: AppDesignSpacing.sm),
          ],
          AppButton(
            label: '+ New sale',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}
