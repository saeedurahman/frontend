import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/app_error_mapper.dart';
import 'package:frantend/core/platform/haptics_service.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/core/utils/decimal_utils.dart';
import 'package:frantend/features/pos/data/models/payment_line_model.dart';
import 'package:frantend/features/returns/data/models/sale_return_response_model.dart';
import 'package:frantend/features/returns/presentation/cubit/process_return_cubit.dart';
import 'package:frantend/features/returns/presentation/cubit/process_return_state.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// M2-S3 Returns entry bottom sheet backed by the shared [ProcessReturnCubit].
class MobileReturnSheet extends StatefulWidget {
  const MobileReturnSheet({
    super.key,
    required this.saleId,
    this.saleNumber,
    this.cubit,
  });

  final String saleId;
  final String? saleNumber;
  final ProcessReturnCubit? cubit;

  static Future<SaleReturnResponseModel?> show(
    BuildContext context, {
    required String saleId,
    String? saleNumber,
    ProcessReturnCubit? cubit,
  }) {
    return showAppBottomSheet<SaleReturnResponseModel>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MobileReturnSheet(
        saleId: saleId,
        saleNumber: saleNumber,
        cubit: cubit,
      ),
    );
  }

  @override
  State<MobileReturnSheet> createState() => _MobileReturnSheetState();
}

class _MobileReturnSheetState extends State<MobileReturnSheet> {
  static const _reasons = [
    'Defective',
    'Wrong item',
    'Changed mind',
    'Expired',
    'Other',
  ];

  static const _refundMethods = [
    (method: PaymentMethods.cash, label: 'Cash'),
    (method: PaymentMethods.card, label: 'Card'),
    (method: PaymentMethods.bankTransfer, label: 'Bank'),
    (method: PaymentMethods.credit, label: 'Khata'),
  ];

  late final ProcessReturnCubit _cubit;
  late final bool _ownsCubit;

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? sl<ProcessReturnCubit>();
    if (_cubit.state.originalSale == null && !_cubit.state.isLoading) {
      _cubit.load(widget.saleId);
    }
  }

  @override
  void dispose() {
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  void _selectRefundMethod(
    ProcessReturnState state,
    String method,
    String label,
  ) {
    // Keep a single primary refund line synced to the total return amount.
    for (var i = state.refundLines.length - 1; i >= 0; i--) {
      _cubit.removeRefundLine(i);
    }
    _cubit.addRefundLine(method: method, label: label);
  }

  Future<void> _submit() async {
    final result = await _cubit.submitReturn();
    if (!mounted) return;
    if (result != null) {
      if (sl.isRegistered<HapticsService>()) {
        await sl<HapticsService>().light();
      }
      if (!mounted) return;
      Navigator.of(context).pop(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.sizeOf(context).height * 0.88;
    return BlocBuilder<ProcessReturnCubit, ProcessReturnState>(
      bloc: _cubit,
      builder: (context, state) {
        final saleNo =
            state.originalSale?.saleNumber ??
            state.originalSale?.clientReceiptNo ??
            widget.saleNumber ??
            widget.saleId;

        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxH),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppDesignSpacing.md,
                  AppDesignSpacing.sm,
                  AppDesignSpacing.sm,
                  AppDesignSpacing.sm,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Process return',
                            style: AppDesignTypography.headlineSm,
                          ),
                          Text(
                            saleNo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppDesignTypography.bodySm.tnum,
                          ),
                        ],
                      ),
                    ),
                    AppIconCircleButton(
                      icon: AppIcons.close,
                      semanticLabel: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppDesignColors.borderSubtle),
              Flexible(child: _buildBody(context, state)),
              if (!state.isLoading &&
                  !state.accessDenied &&
                  state.error == null &&
                  state.originalSale != null) ...[
                const Divider(height: 1, color: AppDesignColors.borderSubtle),
                _buildFooter(context, state),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, ProcessReturnState state) {
    if (state.isLoading) {
      return const Padding(
        padding: EdgeInsets.all(AppDesignSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppSkeletonBox(width: double.infinity, height: 76),
            SizedBox(height: AppDesignSpacing.sm),
            AppSkeletonBox(width: double.infinity, height: 76),
          ],
        ),
      );
    }

    if (state.accessDenied) {
      return const Padding(
        padding: EdgeInsets.all(AppDesignSpacing.md),
        child: AppEmptyState(
          illustration: AppIllustrations.noAccess,
          message: 'You do not have permission to process returns.',
        ),
      );
    }

    if (state.error != null) {
      return Padding(
        padding: const EdgeInsets.all(AppDesignSpacing.md),
        child: AppErrorState(
          message: AppErrorMapper.map(state.error!).message,
          onRetry: () => _cubit.load(widget.saleId),
        ),
      );
    }

    if (state.returnLines.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(AppDesignSpacing.md),
        child: AppEmptyState(
          illustration: AppIllustrations.emptyCatalog,
          message: 'No returnable items on this sale.',
        ),
      );
    }

    final selectedMethod = state.refundLines.isNotEmpty
        ? state.refundLines.first.paymentMethod
        : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppDesignSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < state.returnLines.length; i++) ...[
            _ReturnLineCard(
              line: state.returnLines[i],
              onChanged: (qty) => _cubit.updateReturnQty(i, qty),
              onAll: () => _cubit.returnAll(i),
            ),
            const SizedBox(height: AppDesignSpacing.sm),
          ],
          const SizedBox(height: AppDesignSpacing.xs),
          Text('Reason', style: AppDesignTypography.labelMd),
          const SizedBox(height: AppDesignSpacing.xs),
          Wrap(
            spacing: AppDesignSpacing.xs,
            runSpacing: AppDesignSpacing.xs,
            children: [
              for (final reason in _reasons)
                AppCategoryChip(
                  label: reason,
                  selected: state.reason == reason,
                  onTap: () => _cubit.setReason(
                    state.reason == reason ? null : reason,
                  ),
                ),
            ],
          ),
          if (state.totalReturnAmount > Decimal.zero) ...[
            const SizedBox(height: AppDesignSpacing.md),
            Text('Refund method', style: AppDesignTypography.labelMd),
            const SizedBox(height: AppDesignSpacing.xs),
            Wrap(
              spacing: AppDesignSpacing.xs,
              runSpacing: AppDesignSpacing.xs,
              children: [
                for (final m in _refundMethods)
                  AppCategoryChip(
                    label: m.label,
                    selected: selectedMethod == m.method,
                    onTap: () => _selectRefundMethod(state, m.method, m.label),
                  ),
              ],
            ),
          ],
          if (state.hasCashRefund && state.shiftMissing) ...[
            const SizedBox(height: AppDesignSpacing.md),
            AppCard(
              backgroundColor: AppDesignColors.warningTint,
              borderColor: AppDesignColors.warning,
              padding: const EdgeInsets.all(AppDesignSpacing.md12),
              child: Row(
                children: [
                  const AppIcon(
                    AppIcons.warning,
                    size: 18,
                    color: AppDesignColors.warning,
                  ),
                  const SizedBox(width: AppDesignSpacing.sm),
                  Expanded(
                    child: Text(
                      'Open a cash register shift to refund cash.',
                      style: AppDesignTypography.labelMd,
                    ),
                  ),
                  AppButton(
                    label: 'Open shift',
                    height: 40,
                    loading: state.isOpeningShift,
                    onPressed: state.isOpeningShift ? null : _cubit.openShift,
                  ),
                ],
              ),
            ),
          ],
          if (state.submitError != null) ...[
            const SizedBox(height: AppDesignSpacing.md),
            AppCard(
              backgroundColor: AppDesignColors.udhaarTint,
              borderColor: AppDesignColors.udhaar,
              padding: const EdgeInsets.all(AppDesignSpacing.md12),
              child: Text(
                AppErrorMapper.map(state.submitError!).message,
                style: AppDesignTypography.bodySm.copyWith(
                  color: AppDesignColors.udhaar,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFooter(BuildContext context, ProcessReturnState state) {
    final canConfirm = state.canSubmit && !state.isSubmitting;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppDesignSpacing.md,
        AppDesignSpacing.md12,
        AppDesignSpacing.md,
        AppDesignSpacing.md + MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Total refund', style: AppDesignTypography.labelLg),
              Text(
                formatPKR(state.totalReturnAmount, hideZeroDecimals: false),
                style: AppDesignTypography.headlineSm
                    .copyWith(color: AppDesignColors.udhaar)
                    .tnum,
              ),
            ],
          ),
          const SizedBox(height: AppDesignSpacing.sm),
          AppButton(
            label: 'Confirm return',
            loading: state.isSubmitting,
            onPressed: canConfirm ? _submit : null,
          ),
        ],
      ),
    );
  }
}

class _ReturnLineCard extends StatelessWidget {
  const _ReturnLineCard({
    required this.line,
    required this.onChanged,
    required this.onAll,
  });

  final ReturnLineFormItem line;
  final ValueChanged<Decimal> onChanged;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    final maxQty = line.maxReturnableQty;
    final current = line.returnQtyDecimal;
    final disabled = maxQty <= Decimal.zero;

    return AppCard(
      padding: const EdgeInsets.all(AppDesignSpacing.md12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.variationName != null &&
                              line.variationName!.isNotEmpty
                          ? '${line.productName} (${line.variationName})'
                          : line.productName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppDesignTypography.labelMd,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Max ${DecimalUtils.format(maxQty)} · ${formatPKR(line.unitPriceDecimal, hideZeroDecimals: true)}',
                      style: AppDesignTypography.bodySm.tnum,
                    ),
                  ],
                ),
              ),
              if (!disabled)
                AppQuickChip(
                  label: 'All',
                  selected: current == maxQty && maxQty > Decimal.zero,
                  onTap: onAll,
                ),
            ],
          ),
          const SizedBox(height: AppDesignSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              AppQuantityStepper(
                quantityText: DecimalUtils.format(current),
                onDecrement: disabled || current <= Decimal.zero
                    ? null
                    : () => onChanged(
                          (current - Decimal.one) < Decimal.zero
                              ? Decimal.zero
                              : current - Decimal.one,
                        ),
                onIncrement: disabled || current >= maxQty
                    ? null
                    : () => onChanged(
                          (current + Decimal.one) > maxQty
                              ? maxQty
                              : current + Decimal.one,
                        ),
              ),
              Text(
                formatPKR(line.lineRefundAmount, hideZeroDecimals: false),
                style: AppDesignTypography.labelLg
                    .copyWith(
                      color: current > Decimal.zero
                          ? AppDesignColors.udhaar
                          : AppDesignColors.textSecondary,
                    )
                    .tnum,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
