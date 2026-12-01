import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/app_error_mapper.dart';
import 'package:frantend/core/platform/haptics_service.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/khata/domain/khata_text.dart';
import 'package:frantend/features/khata/domain/payment_source.dart';
import 'package:frantend/features/khata/presentation/cubit/supplier_payment_cubit.dart';
import 'package:frantend/features/khata/presentation/cubit/supplier_payment_state.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// M2-S3 Pay supplier bottom sheet backed by the shared [SupplierPaymentCubit].
class MobilePaySupplierSheet extends StatefulWidget {
  const MobilePaySupplierSheet({
    super.key,
    required this.supplierId,
    required this.supplierName,
    this.supplierPhone,
    this.cubit,
  });

  final String supplierId;
  final String supplierName;
  final String? supplierPhone;
  final SupplierPaymentCubit? cubit;

  static Future<bool> show(
    BuildContext context, {
    required String supplierId,
    required String supplierName,
    String? supplierPhone,
    SupplierPaymentCubit? cubit,
  }) async {
    final result = await showAppBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MobilePaySupplierSheet(
        supplierId: supplierId,
        supplierName: supplierName,
        supplierPhone: supplierPhone,
        cubit: cubit,
      ),
    );
    return result ?? false;
  }

  @override
  State<MobilePaySupplierSheet> createState() => _MobilePaySupplierSheetState();
}

class _MobilePaySupplierSheetState extends State<MobilePaySupplierSheet> {
  late final SupplierPaymentCubit _cubit;
  late final bool _ownsCubit;
  final _amountCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? sl<SupplierPaymentCubit>();
    if (_cubit.state.supplierId.isEmpty) {
      _cubit.init(
        supplierId: widget.supplierId,
        supplierName: widget.supplierName,
        supplierPhone: widget.supplierPhone,
      );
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

  void _syncAmountField(String value) {
    if (_amountCtrl.text != value) {
      _amountCtrl.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    }
  }

  Future<void> _submit() async {
    final ok = await _cubit.submit();
    if (!mounted) return;
    if (ok) {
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

    return BlocConsumer<SupplierPaymentCubit, SupplierPaymentState>(
      bloc: _cubit,
      listener: (_, state) {
        if (state.amountText != _amountCtrl.text) {
          _syncAmountField(state.amountText);
        }
      },
      builder: (context, state) {
        final owed = state.owed;
        final hasOwed = owed > Decimal.zero;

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
                              'Pay supplier',
                              style: AppDesignTypography.headlineSm,
                            ),
                            Text(
                              state.supplierName.isNotEmpty
                                  ? state.supplierName
                                  : widget.supplierName,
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
                Flexible(
                  child: state.loading
                      ? const Padding(
                          padding: EdgeInsets.all(AppDesignSpacing.md),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppSkeletonBox(width: double.infinity, height: 64),
                              SizedBox(height: AppDesignSpacing.sm),
                              AppSkeletonBox(width: double.infinity, height: 48),
                            ],
                          ),
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.all(AppDesignSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              AppCard(
                                padding: const EdgeInsets.all(
                                  AppDesignSpacing.md12,
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Balance owed',
                                      style: AppDesignTypography.labelMd,
                                    ),
                                    Text(
                                      state.balanceKnown
                                          ? (hasOwed
                                                ? formatPKR(
                                                    owed,
                                                    hideZeroDecimals: false,
                                                  )
                                                : 'Settled')
                                          : '—',
                                      style: AppDesignTypography.headlineSm
                                          .copyWith(
                                            color: hasOwed
                                                ? AppDesignColors.udhaar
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
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                onChanged: _cubit.setAmount,
                              ),
                              if (hasOwed) ...[
                                const SizedBox(height: AppDesignSpacing.sm),
                                Row(
                                  children: [
                                    AppQuickChip(
                                      label: 'Full',
                                      onTap: _cubit.payFull,
                                    ),
                                    const SizedBox(width: AppDesignSpacing.xs),
                                    AppQuickChip(
                                      label: 'Half',
                                      onTap: _cubit.payHalf,
                                    ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: AppDesignSpacing.md),
                              Text(
                                'Payment source',
                                style: AppDesignTypography.labelMd,
                              ),
                              const SizedBox(height: AppDesignSpacing.xs),
                              Wrap(
                                spacing: AppDesignSpacing.xs,
                                runSpacing: AppDesignSpacing.xs,
                                children: [
                                  for (final src
                                      in PaymentSource.supplierSources)
                                    AppCategoryChip(
                                      label: src.label,
                                      selected: state.source == src,
                                      onTap: () => _cubit.setSource(src),
                                    ),
                                ],
                              ),
                              if (state.source.touchesDrawer &&
                                  state.shiftId == null &&
                                  !state.checkingShift) ...[
                                const SizedBox(height: AppDesignSpacing.md),
                                AppCard(
                                  backgroundColor: AppDesignColors.warningTint,
                                  borderColor: AppDesignColors.warning,
                                  padding: const EdgeInsets.all(
                                    AppDesignSpacing.md12,
                                  ),
                                  child: Row(
                                    children: [
                                      const AppIcon(
                                        AppIcons.warning,
                                        size: 18,
                                        color: AppDesignColors.warning,
                                      ),
                                      const SizedBox(
                                        width: AppDesignSpacing.sm,
                                      ),
                                      Expanded(
                                        child: Text(
                                          'Open a shift to pay from cash drawer.',
                                          style: AppDesignTypography.labelMd,
                                        ),
                                      ),
                                      AppButton(
                                        label: 'Open shift',
                                        height: 40,
                                        loading: state.openingShift,
                                        onPressed: state.openingShift
                                            ? null
                                            : _cubit.openShift,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              if (state.balanceKnown &&
                                  state.amount != null &&
                                  state.amount! > owed) ...[
                                const SizedBox(height: AppDesignSpacing.md),
                                AppCard(
                                  backgroundColor: AppDesignColors.infoTint,
                                  borderColor: AppDesignColors.info,
                                  padding: const EdgeInsets.all(
                                    AppDesignSpacing.md12,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        KhataText.advanceTitle,
                                        style: AppDesignTypography.labelMd,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        KhataText.advanceBody(
                                          formatPKR(
                                            state.amount! - owed,
                                            hideZeroDecimals: false,
                                          ),
                                        ),
                                        style: AppDesignTypography.bodySm,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              if (state.source.needsReference) ...[
                                const SizedBox(height: AppDesignSpacing.md),
                                AppTextField(
                                  label: 'Reference / slip no. (optional)',
                                  hint: 'e.g. TXN-1234',
                                  controller: _refCtrl,
                                  onChanged: _cubit.setReference,
                                ),
                              ],
                              const SizedBox(height: AppDesignSpacing.md),
                              AppTextField(
                                label: 'Note (optional)',
                                hint: 'Add a note',
                                controller: _noteCtrl,
                                onChanged: _cubit.setNote,
                              ),
                              if (state.offline) ...[
                                const SizedBox(height: AppDesignSpacing.md),
                                AppCard(
                                  backgroundColor: AppDesignColors.warningTint,
                                  borderColor: AppDesignColors.warning,
                                  padding: const EdgeInsets.all(
                                    AppDesignSpacing.md12,
                                  ),
                                  child: Text(
                                    'Offline · Saved on this phone, will sync.',
                                    style: AppDesignTypography.bodySm,
                                  ),
                                ),
                              ],
                              if (state.error != null) ...[
                                const SizedBox(height: AppDesignSpacing.md),
                                AppCard(
                                  backgroundColor: AppDesignColors.udhaarTint,
                                  borderColor: AppDesignColors.udhaar,
                                  padding: const EdgeInsets.all(
                                    AppDesignSpacing.md12,
                                  ),
                                  child: Text(
                                    AppErrorMapper.map(state.error!).message,
                                    style: AppDesignTypography.bodySm.copyWith(
                                      color: AppDesignColors.udhaar,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                ),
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
                    label: 'Pay supplier',
                    loading: state.submitting,
                    onPressed: state.canSubmit && !state.submitting
                        ? _submit
                        : null,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
