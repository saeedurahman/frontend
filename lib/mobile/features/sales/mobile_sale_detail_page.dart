import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/core/utils/decimal_utils.dart';
import 'package:frantend/features/receipts/domain/receipt_model_builder.dart';
import 'package:frantend/features/sales/data/models/sale_response_model.dart';
import 'package:frantend/features/sales/presentation/cubit/sale_detail_cubit.dart';
import 'package:frantend/features/sales/presentation/cubit/sale_detail_state.dart';
import 'package:frantend/features/sales/presentation/utils/sale_calculations.dart';
import 'package:frantend/features/sales/presentation/utils/sale_line_display.dart';
import 'package:frantend/features/sales/presentation/widgets/sale_list_cells.dart';
import 'package:frantend/mobile/features/pos/mobile_receipt_preview_sheet.dart';
import 'package:frantend/mobile/features/sales/mobile_return_sheet.dart';
import 'package:frantend/mobile/features/sales/mobile_sale_status.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:intl/intl.dart';

/// M4-S2 Sale Detail page powered by shared [SaleDetailCubit].
class MobileSaleDetailPage extends StatefulWidget {
  const MobileSaleDetailPage({
    super.key,
    required this.saleId,
    this.cubit,
  });

  final String saleId;
  final SaleDetailCubit? cubit;

  static Future<bool?> open(
    BuildContext context, {
    required String saleId,
    SaleDetailCubit? cubit,
  }) {
    return Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MobileSaleDetailPage(saleId: saleId, cubit: cubit),
      ),
    );
  }

  @override
  State<MobileSaleDetailPage> createState() => _MobileSaleDetailPageState();
}

class _MobileSaleDetailPageState extends State<MobileSaleDetailPage> {
  late final SaleDetailCubit _cubit = widget.cubit ?? sl<SaleDetailCubit>();
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    if (widget.cubit == null || _cubit.state is SaleDetailInitial) {
      unawaited(_cubit.load(widget.saleId));
    }
  }

  @override
  void dispose() {
    if (widget.cubit == null) {
      unawaited(_cubit.close());
    }
    super.dispose();
  }

  Future<void> _confirmVoid(SaleDetailLoaded loaded) async {
    final confirmed = await showAppConfirmDialog(
      context: context,
      title: 'Void sale ${loaded.sale.saleNumber}?',
      message:
          'This reverses stock and ledger entries for this sale in the open shift.',
      confirmLabel: 'Void sale',
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    final ok = await _cubit.voidSale();
    if (!mounted) return;
    if (ok) {
      _changed = true;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Sale ${loaded.sale.saleNumber} voided')),
        );
    }
  }

  Future<void> _confirmCancel(SaleDetailLoaded loaded) async {
    final confirmed = await showAppConfirmDialog(
      context: context,
      title: 'Cancel sale ${loaded.sale.saleNumber}?',
      message: 'This cancels the held or draft sale.',
      confirmLabel: 'Cancel sale',
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    final ok = await _cubit.cancelSale();
    if (!mounted) return;
    if (ok) {
      _changed = true;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Sale ${loaded.sale.saleNumber} cancelled')),
        );
    }
  }

  Future<void> _openReturn(SaleDetailLoaded loaded) async {
    final returned = await MobileReturnSheet.show(
      context,
      saleId: loaded.sale.id,
      saleNumber: loaded.sale.saleNumber ?? loaded.sale.clientReceiptNo ?? 'Sale',
    );
    if (returned != null && mounted) {
      _changed = true;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Return ${returned.returnNumber} recorded')),
        );
      await _cubit.load(widget.saleId);
    }
  }

  @override
  Widget build(BuildContext context) {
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
          title: const Text('Sale detail'),
        ),
        body: BlocConsumer<SaleDetailCubit, SaleDetailState>(
          bloc: _cubit,
          listener: (context, state) {
            if (state is SaleDetailLoaded && state.voidError != null) {
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(content: Text(state.voidError!)));
              _cubit.clearVoidError();
            }
          },
          builder: (context, state) {
            return switch (state) {
              SaleDetailInitial() || SaleDetailLoading() => const _DetailSkeleton(),
              SaleDetailError(:final message) => Padding(
                padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
                child: AppErrorState(
                  message: message,
                  onRetry: () => _cubit.load(widget.saleId),
                ),
              ),
              SaleDetailLoaded() => _buildLoaded(context, state),
            };
          },
        ),
      ),
    );
  }

  Widget _buildLoaded(BuildContext context, SaleDetailLoaded state) {
    final sale = state.sale;
    final total = DecimalUtils.parse(sale.totalAmount);
    final paid = SaleCalculations.totalPaid(sale);
    final due = SaleCalculations.balanceDue(sale);
    final returnable =
        state.canCreateReturn && SaleStatus.canReturn(sale.saleStatus);
    // A sale held only as a pulled summary cannot be returned offline.
    final canReturn = returnable && !sale.fromSummary;
    final canCancel =
        state.canCancelSales && SaleStatus.canCancel(sale.saleStatus);
    final voidCandidate = SaleStatus.isVoidCandidate(sale);
    final shiftClosedNote =
        voidCandidate && state.registerShiftOpen == false;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
            children: [
              _HeaderCard(
                sale: sale,
                customerName:
                    state.customer?.name ?? sale.customer?.name ?? 'Walk-in customer',
                total: total,
                due: due,
              ),
              const SizedBox(height: AppDesignSpacing.sm),
              _ItemsCard(sale: sale),
              const SizedBox(height: AppDesignSpacing.sm),
              _PaymentsCard(payments: sale.payments),
              const SizedBox(height: AppDesignSpacing.sm),
              _TotalsCard(sale: sale, total: total, paid: paid, due: due),
              if (shiftClosedNote) ...[
                const SizedBox(height: AppDesignSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppDesignSpacing.md),
                  decoration: BoxDecoration(
                    color: AppDesignColors.warningTint,
                    borderRadius: BorderRadius.circular(AppDesignRadii.input),
                    border: Border.all(color: AppDesignColors.warningBorder),
                  ),
                  child: Row(
                    children: [
                      const AppIcon(
                        AppIcons.lock,
                        size: 16,
                        color: AppDesignColors.warning,
                      ),
                      const SizedBox(width: AppDesignSpacing.sm),
                      Expanded(
                        child: Text(
                          'Register shift is closed — voiding is disabled.',
                          style: AppDesignTypography.bodySm.copyWith(
                            color: AppDesignColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppDesignSpacing.lg),
            ],
          ),
        ),
        Container(
          padding: EdgeInsets.fromLTRB(
            AppDesignSpacing.screenHorizontal,
            AppDesignSpacing.sm,
            AppDesignSpacing.screenHorizontal,
            AppDesignSpacing.sm + MediaQuery.viewPaddingOf(context).bottom,
          ),
          decoration: const BoxDecoration(
            color: AppDesignColors.surfaceCard,
            border: Border(top: BorderSide(color: AppDesignColors.borderSubtle)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Receipt & Share',
                      leadingIcon: AppIcons.share,
                      onPressed: () => MobileReceiptPreviewSheet.show(
                        context,
                        sale: sale,
                      ),
                    ),
                  ),
                  if (canReturn) ...[
                    const SizedBox(width: AppDesignSpacing.sm),
                    Expanded(
                      child: AppButton(
                        label: 'Return',
                        leadingIcon: AppIcons.backspace,
                        variant: AppButtonVariant.secondary,
                        onPressed: () => _openReturn(state),
                      ),
                    ),
                  ],
                ],
              ),
              if (state.canVoid || canCancel) ...[
                const SizedBox(height: AppDesignSpacing.xs),
                Row(
                  children: [
                    if (state.canVoid)
                      Expanded(
                        child: AppButton(
                          label: state.isVoiding ? 'Voiding…' : 'Void sale',
                          leadingIcon: AppIcons.trash,
                          variant: AppButtonVariant.destructive,
                          onPressed: state.isVoiding
                              ? null
                              : () => _confirmVoid(state),
                        ),
                      ),
                    if (canCancel) ...[
                      if (state.canVoid) const SizedBox(width: AppDesignSpacing.sm),
                      Expanded(
                        child: AppButton(
                          label: state.isCancelling ? 'Cancelling…' : 'Cancel sale',
                          leadingIcon: AppIcons.close,
                          variant: AppButtonVariant.destructive,
                          onPressed: state.isCancelling
                              ? null
                              : () => _confirmCancel(state),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.sale,
    required this.customerName,
    required this.total,
    required this.due,
  });

  final SaleResponseModel sale;
  final String customerName;
  final Decimal total;
  final Decimal due;

  @override
  Widget build(BuildContext context) {
    final dt = sale.soldAt == null
        ? null
        : DateTime.tryParse(sale.soldAt!)?.toLocal();
    final dateText = dt == null
        ? (sale.soldAt ?? '')
        : DateFormat('d MMM yyyy, hh:mm a').format(dt);
    final (label, color, tint) = mobileSaleStatusChip(
      status: sale.saleStatus,
      due: due,
      saleType: sale.saleType,
    );
    final showDue = due > Decimal.zero &&
        !const {'voided', 'cancelled'}.contains(sale.saleStatus.toLowerCase());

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
          Row(
            children: [
              Expanded(
                // One line at any text size: a sale number must never break
                // in the middle (INV-20261205-000 / 2).
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    sale.saleNumber ?? sale.clientReceiptNo ?? 'Sale',
                    maxLines: 1,
                    style: AppDesignTypography.headlineSm.tnum,
                  ),
                ),
              ),
              const SizedBox(width: AppDesignSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDesignSpacing.sm,
                  vertical: AppDesignSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(AppDesignRadii.pill),
                ),
                child: Text(
                  label,
                  style: AppDesignTypography.labelSm.copyWith(color: color),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppDesignSpacing.xs),
          Text(
            formatPKR(total, hideZeroDecimals: true),
            style: AppDesignTypography.currencyHero.copyWith(
              color: AppDesignColors.primary,
            ),
          ),
          if (showDue)
            Text(
              'Due ${formatPKR(due, hideZeroDecimals: true)}',
              key: const Key('sale-detail-due'),
              style: AppDesignTypography.labelMd.tnum.copyWith(
                color: AppDesignColors.udhaar,
              ),
            ),
          const SizedBox(height: AppDesignSpacing.xs),
          Text(
            '$customerName · $dateText',
            style: AppDesignTypography.bodySm,
          ),
        ],
      ),
    );
  }
}

class _ItemsCard extends StatelessWidget {
  const _ItemsCard({required this.sale});

  final SaleResponseModel sale;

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
            'Items (${sale.lines.length})',
            style: AppDesignTypography.titleMd,
          ),
          const SizedBox(height: AppDesignSpacing.sm),
          for (var i = 0; i < sale.lines.length; i++) ...[
            if (i > 0) const Divider(height: AppDesignSpacing.md),
            _LineRow(line: sale.lines[i], taxInclusive: sale.taxInclusive),
          ],
        ],
      ),
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({required this.line, required this.taxInclusive});

  final SaleLineModel line;
  final bool taxInclusive;

  @override
  Widget build(BuildContext context) {
    final total = SaleCalculations.lineTotal(line, inclusive: taxInclusive);
    final unit = DecimalUtils.parse(line.unitPrice);
    final retQty = Decimal.tryParse(line.returnedQty) ?? Decimal.zero;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                (line.productName ?? '').trim().isEmpty
                    ? 'Item'
                    : SaleLineDisplay.label(line),
                style: AppDesignTypography.bodyMd,
              ),
              Text(
                '${ReceiptRules.formatQty(line.qty)} × '
                '${formatPKR(unit, hideZeroDecimals: true)}',
                style: AppDesignTypography.bodySm.tnum,
              ),
              if (retQty > Decimal.zero)
                Text(
                  'Returned: ${ReceiptRules.formatQty(line.returnedQty)}',
                  style: AppDesignTypography.labelSm.copyWith(
                    color: AppDesignColors.warning,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: AppDesignSpacing.sm),
        Text(
          formatPKR(total, hideZeroDecimals: true),
          style: AppDesignTypography.labelMd.tnum,
        ),
      ],
    );
  }
}

class _PaymentsCard extends StatelessWidget {
  const _PaymentsCard({required this.payments});

  final List<SalePaymentModel> payments;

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
          Text('Payments', style: AppDesignTypography.titleMd),
          const SizedBox(height: AppDesignSpacing.sm),
          if (payments.isEmpty)
            Text(
              'No payments recorded (Udhaar / credit).',
              style: AppDesignTypography.bodySm,
            )
          else
            for (var i = 0; i < payments.length; i++) ...[
              if (i > 0) const SizedBox(height: AppDesignSpacing.xs),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      SaleCalculations.isCreditPayment(payments[i])
                          ? 'Udhaar (on khata)'
                          : SalePaymentMethodLabels.labelFor(
                              payments[i].paymentMethod,
                            ),
                      style: AppDesignTypography.labelMd,
                    ),
                  ),
                  Text(
                    formatPKR(
                      DecimalUtils.parse(payments[i].amount),
                      hideZeroDecimals: true,
                    ),
                    style: AppDesignTypography.labelMd.tnum,
                  ),
                ],
              ),
            ],
        ],
      ),
    );
  }
}

class _TotalsCard extends StatelessWidget {
  const _TotalsCard({
    required this.sale,
    required this.total,
    required this.paid,
    required this.due,
  });

  final SaleResponseModel sale;
  final Decimal total;
  final Decimal paid;
  final Decimal due;

  @override
  Widget build(BuildContext context) {
    final subtotal = DecimalUtils.parse(sale.subtotal ?? '0');
    final discount = DecimalUtils.parse(sale.totalDiscount ?? '0');
    final tax = DecimalUtils.parse(sale.totalTax ?? '0');
    final credit = SaleCalculations.creditAmount(sale);
    return Container(
      padding: const EdgeInsets.all(AppDesignSpacing.md),
      decoration: BoxDecoration(
        color: AppDesignColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppDesignRadii.card),
        border: Border.all(color: AppDesignColors.borderSubtle),
      ),
      child: Column(
        children: [
          _TotalRow('Subtotal', subtotal),
          if (discount > Decimal.zero) _TotalRow('Discount', -discount),
          if (tax > Decimal.zero) _TotalRow('Tax', tax),
          const Divider(height: AppDesignSpacing.md),
          _TotalRow('Total', total, bold: true),
          _TotalRow('Paid', paid),
          if (credit > Decimal.zero) _TotalRow('Udhaar (on khata)', credit),
          if (due > Decimal.zero)
            _TotalRow(
              'Balance due',
              due,
              bold: true,
              color: AppDesignColors.udhaar,
            ),
        ],
      ),
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow(this.label, this.amount, {this.bold = false, this.color});

  final String label;
  final Decimal amount;
  final bool bold;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = bold ? AppDesignTypography.titleMd.tnum : AppDesignTypography.bodyMd.tnum;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(
            formatPKR(amount, hideZeroDecimals: true),
            style: style.copyWith(color: color),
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
          AppSkeletonBox(width: double.infinity, height: 112),
          SizedBox(height: AppDesignSpacing.sm),
          AppSkeletonBox(width: double.infinity, height: 180),
          SizedBox(height: AppDesignSpacing.sm),
          AppSkeletonBox(width: double.infinity, height: 110),
        ],
      ),
    );
  }
}
