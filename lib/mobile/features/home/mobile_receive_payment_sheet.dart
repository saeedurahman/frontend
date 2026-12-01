import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/app_error_mapper.dart';
import 'package:frantend/core/platform/haptics_service.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/customers/presentation/cubit/customer_ledger_cubit.dart';
import 'package:frantend/features/customers/presentation/cubit/customer_ledger_state.dart';
import 'package:frantend/features/customers/presentation/utils/customer_balance_utils.dart';
import 'package:frantend/features/khata/domain/khata_text.dart';
import 'package:frantend/features/khata/domain/payment_source.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// M2-S3 Receive customer payment bottom sheet backed by [CustomerLedgerCubit].
class MobileReceivePaymentSheet extends StatefulWidget {
  const MobileReceivePaymentSheet({
    super.key,
    required this.customerId,
    required this.customerName,
    this.cubit,
  });

  final String customerId;
  final String customerName;
  final CustomerLedgerCubit? cubit;

  static Future<bool> show(
    BuildContext context, {
    required String customerId,
    required String customerName,
    CustomerLedgerCubit? cubit,
  }) async {
    final result = await showAppBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MobileReceivePaymentSheet(
        customerId: customerId,
        customerName: customerName,
        cubit: cubit,
      ),
    );
    return result ?? false;
  }

  @override
  State<MobileReceivePaymentSheet> createState() =>
      _MobileReceivePaymentSheetState();
}

class _MobileReceivePaymentSheetState extends State<MobileReceivePaymentSheet> {
  late final CustomerLedgerCubit _cubit;
  late final bool _ownsCubit;
  final _amountCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  PaymentSource _source = PaymentSource.drawer;

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? sl<CustomerLedgerCubit>();
    if (_cubit.state is CustomerLedgerInitial) {
      _cubit.load(widget.customerId).then((_) {
        if (mounted) _cubit.checkPaymentShift();
      });
    } else {
      _cubit.checkPaymentShift();
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _refCtrl.dispose();
    _noteCtrl.dispose();
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  Decimal get _amount =>
      Decimal.tryParse(_amountCtrl.text.trim()) ?? Decimal.zero;

  void _setAmountText(String value) {
    _amountCtrl.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
    setState(() {});
  }

  Future<void> _submit() async {
    if (_amount <= Decimal.zero) return;
    final res = await _cubit.recordPayment(
      amount: _amount,
      source: _source,
      referenceNo: _refCtrl.text.trim().isEmpty ? null : _refCtrl.text.trim(),
      notes: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
    );
    if (!mounted) return;
    if (res != null) {
      if (sl.isRegistered<HapticsService>()) {
        await sl<HapticsService>().light();
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxH = MediaQuery.sizeOf(context).height * 0.88;

    return BlocBuilder<CustomerLedgerCubit, CustomerLedgerState>(
      bloc: _cubit,
      builder: (context, state) {
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxH),
          child: Padding(
            padding: EdgeInsets.only(bottom: bottomInset),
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
                              'Receive payment',
                              style: AppDesignTypography.headlineSm,
                            ),
                            Text(
                              widget.customerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppDesignTypography.bodySm,
                            ),
                          ],
                        ),
                      ),
                      AppIconCircleButton(
                        icon: AppIcons.close,
                        semanticLabel: 'Close',
                        onPressed: () => Navigator.of(context).pop(false),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppDesignColors.borderSubtle),
                Flexible(child: _buildBody(context, state)),
                if (state is CustomerLedgerLoaded) ...[
                  const Divider(height: 1, color: AppDesignColors.borderSubtle),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      AppDesignSpacing.md,
                      AppDesignSpacing.md12,
                      AppDesignSpacing.md,
                      AppDesignSpacing.md +
                          MediaQuery.viewPaddingOf(context).bottom,
                    ),
                    child: AppButton(
                      label: 'Receive payment',
                      loading: state.isRecordingPayment,
                      onPressed:
                          _amount > Decimal.zero && !state.isRecordingPayment
                          ? _submit
                          : null,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, CustomerLedgerState state) {
    return switch (state) {
      CustomerLedgerInitial() || CustomerLedgerLoading() => const Padding(
        padding: EdgeInsets.all(AppDesignSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppSkeletonBox(width: double.infinity, height: 64),
            SizedBox(height: AppDesignSpacing.sm),
            AppSkeletonBox(width: double.infinity, height: 48),
          ],
        ),
      ),
      CustomerLedgerError(:final message) => Padding(
        padding: const EdgeInsets.all(AppDesignSpacing.md),
        child: AppErrorState(
          message: AppErrorMapper.map(message).message,
          onRetry: () => _cubit.load(widget.customerId),
        ),
      ),
      CustomerLedgerLoaded() => _buildForm(context, state),
    };
  }

  Widget _buildForm(BuildContext context, CustomerLedgerLoaded state) {
    final parsed = CustomerBalanceUtils.parseBalance(state.balance);
    final hasOwed = parsed < Decimal.zero;
    final owed = hasOwed ? parsed.abs() : Decimal.zero;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppDesignSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            padding: const EdgeInsets.all(AppDesignSpacing.md12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  hasOwed ? 'To receive' : 'Balance',
                  style: AppDesignTypography.labelMd,
                ),
                Text(
                  hasOwed
                      ? formatPKR(owed, hideZeroDecimals: false)
                      : parsed > Decimal.zero
                      ? 'Advance ${formatPKR(parsed, hideZeroDecimals: false)}'
                      : 'Settled',
                  style: AppDesignTypography.headlineSm
                      .copyWith(
                        color: hasOwed
                            ? AppDesignColors.jama
                            : AppDesignColors.textSecondary,
                      )
                      .tnum,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDesignSpacing.md),
          AppTextField(
            label: 'Amount (PKR)',
            hint: '0',
            controller: _amountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
          ),
          if (hasOwed) ...[
            const SizedBox(height: AppDesignSpacing.sm),
            Row(
              children: [
                AppQuickChip(
                  label: 'Full',
                  onTap: () => _setAmountText(owed.toStringAsFixed(2)),
                ),
                const SizedBox(width: AppDesignSpacing.xs),
                AppQuickChip(
                  label: 'Half',
                  onTap: () {
                    final half = (owed / Decimal.fromInt(2))
                        .toDecimal(scaleOnInfinitePrecision: 4)
                        .round(scale: 2);
                    _setAmountText(half.toStringAsFixed(2));
                  },
                ),
              ],
            ),
          ],
          const SizedBox(height: AppDesignSpacing.md),
          Text('Payment source', style: AppDesignTypography.labelMd),
          const SizedBox(height: AppDesignSpacing.xs),
          Wrap(
            spacing: AppDesignSpacing.xs,
            runSpacing: AppDesignSpacing.xs,
            children: [
              for (final src in PaymentSource.customerSources)
                AppCategoryChip(
                  label: src.label,
                  selected: _source == src,
                  onTap: () => setState(() => _source = src),
                ),
            ],
          ),
          if (_amount > owed && _amount > Decimal.zero) ...[
            const SizedBox(height: AppDesignSpacing.md),
            AppCard(
              backgroundColor: AppDesignColors.infoTint,
              borderColor: AppDesignColors.info,
              padding: const EdgeInsets.all(AppDesignSpacing.md12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    KhataText.advanceTitle,
                    style: AppDesignTypography.labelMd,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'The extra ${formatPKR(_amount - owed, hideZeroDecimals: false)} will be kept as advance credit for ${widget.customerName}.',
                    style: AppDesignTypography.bodySm,
                  ),
                ],
              ),
            ),
          ],
          if (_source.needsReference) ...[
            const SizedBox(height: AppDesignSpacing.md),
            AppTextField(
              label: 'Reference / slip no. (optional)',
              hint: 'e.g. TXN-1234',
              controller: _refCtrl,
            ),
          ],
          const SizedBox(height: AppDesignSpacing.md),
          AppTextField(
            label: 'Note (optional)',
            hint: 'Add a note',
            controller: _noteCtrl,
          ),
          if (state.paymentError != null) ...[
            const SizedBox(height: AppDesignSpacing.md),
            AppCard(
              backgroundColor: AppDesignColors.udhaarTint,
              borderColor: AppDesignColors.udhaar,
              padding: const EdgeInsets.all(AppDesignSpacing.md12),
              child: Text(
                AppErrorMapper.map(state.paymentError!).message,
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
}
