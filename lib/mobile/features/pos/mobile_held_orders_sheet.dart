import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/pos/data/models/held_order_model.dart';
import 'package:frantend/features/pos/presentation/cubit/pos_cubit.dart';
import 'package:frantend/features/pos/presentation/cubit/pos_state.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Prompts for an optional label and saves the current cart as a held bill
/// via [PosCubit.holdCurrentSale].
Future<bool> showMobileHoldPromptSheet(
  BuildContext context, {
  required PosCubit posCubit,
}) async {
  final defaultLabel = 'Bill #${posCubit.state.heldOrders.length + 1}';
  final submittedLabel = await showAppBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _HoldPromptSheetBody(defaultLabel: defaultLabel),
  );
  if (submittedLabel == null) return false;
  return posCubit.holdCurrentSale(
    customLabel: submittedLabel.isEmpty ? null : submittedLabel,
  );
}

class _HoldPromptSheetBody extends StatefulWidget {
  const _HoldPromptSheetBody({required this.defaultLabel});

  final String defaultLabel;

  @override
  State<_HoldPromptSheetBody> createState() => _HoldPromptSheetBodyState();
}

class _HoldPromptSheetBodyState extends State<_HoldPromptSheetBody> {
  final _labelCtrl = TextEditingController();

  @override
  void dispose() {
    _labelCtrl.dispose();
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
            AppLocalizations.of(context)?.holdBillAction ?? 'Hold bill',
            style: AppDesignTypography.headlineMd,
          ),
          const SizedBox(height: 4),
          Text(
            'Park these items and start another bill right away.',
            style: AppDesignTypography.bodySm,
          ),
          const SizedBox(height: AppDesignSpacing.md12),
          AppTextField(
            label: 'Bill label (optional)',
            hint: '${widget.defaultLabel} (auto)',
            controller: _labelCtrl,
          ),
          const SizedBox(height: AppDesignSpacing.md),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Cancel',
                  variant: AppButtonVariant.secondary,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              const SizedBox(width: AppDesignSpacing.sm),
              Expanded(
                child: AppButton(
                  label:
                      AppLocalizations.of(context)?.holdBillAction ?? 'Hold bill',
                  leadingIcon: AppIcons.holdPause,
                  onPressed: () =>
                      Navigator.of(context).pop(_labelCtrl.text.trim()),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet listing held bills so cashiers can resume or discard them.
class MobileHeldOrdersSheet extends StatefulWidget {
  const MobileHeldOrdersSheet({super.key, required this.posCubit});

  final PosCubit posCubit;

  static Future<void> show(
    BuildContext context, {
    required PosCubit posCubit,
  }) {
    return showAppBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MobileHeldOrdersSheet(posCubit: posCubit),
    );
  }

  @override
  State<MobileHeldOrdersSheet> createState() => _MobileHeldOrdersSheetState();
}

class _MobileHeldOrdersSheetState extends State<MobileHeldOrdersSheet> {
  @override
  void initState() {
    super.initState();
    widget.posCubit.loadHeldOrders();
  }

  Future<void> _resume(HeldOrderModel order) async {
    var force = false;
    if (widget.posCubit.state.cartItems.isNotEmpty) {
      final replace = await showAppConfirmDialog(
        context: context,
        title: 'Replace current cart?',
        message:
            'Resuming "${order.label}" replaces the items currently in your cart.',
        confirmLabel: 'Replace & resume',
      );
      if (replace != true || !mounted) return;
      force = true;
    }
    final res = await widget.posCubit.resumeHeldOrder(
      order.id,
      forceOverwrite: force,
    );
    if (!mounted) return;
    if (res.resumed) {
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      final note = res.changes.isNotEmpty
          ? 'Resumed "${order.label}" · ${res.changes.join(', ')}'
          : 'Resumed "${order.label}"';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(note),
            duration: const Duration(milliseconds: 2200),
          ),
        );
    }
  }

  Future<void> _discard(HeldOrderModel order) async {
    final confirm = await showAppConfirmDialog(
      context: context,
      title: 'Discard held bill?',
      message: 'Remove "${order.label}" (${order.itemCount} items)?',
      confirmLabel: 'Discard',
      destructive: true,
    );
    if (confirm == true) {
      await widget.posCubit.discardHeldOrder(order.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.72;

    return SizedBox(
      height: maxHeight,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppDesignSpacing.md,
          AppDesignSpacing.md12,
          AppDesignSpacing.md,
          AppDesignSpacing.md,
        ),
        child: BlocBuilder<PosCubit, PosState>(
          bloc: widget.posCubit,
          builder: (context, state) {
            final orders = state.heldOrders;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppDesignColors.borderSubtle,
                      borderRadius: AppDesignRadii.pillRadius,
                    ),
                  ),
                ),
                const SizedBox(height: AppDesignSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${l10n?.heldBillsTitle ?? 'Held bills'} (${orders.length})',
                        style: AppDesignTypography.headlineMd,
                      ),
                    ),
                    AppIconCircleButton(
                      icon: AppIcons.close,
                      semanticLabel: 'Close held bills',
                      backgroundColor: AppDesignColors.surfaceWell,
                      borderColor: null,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: AppDesignSpacing.md12),
                Expanded(
                  child: orders.isEmpty
                      ? const AppEmptyState(
                          illustration: AppIllustrations.emptyCatalog,
                          message: 'No held bills right now.',
                        )
                      : ListView.separated(
                          itemCount: orders.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: AppDesignSpacing.sm),
                          itemBuilder: (context, index) {
                            final o = orders[index];
                            return AppCard(
                              padding: const EdgeInsets.all(
                                AppDesignSpacing.md12,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          o.label,
                                          style: AppDesignTypography.labelLg,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${o.itemCount} ${o.itemCount == 1 ? 'item' : 'items'} · ${formatPKR(o.totalAmount, hideZeroDecimals: true)}',
                                          style: AppDesignTypography.bodySm.tnum,
                                        ),
                                        if (o.customerName != null) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            o.customerName!,
                                            style: AppDesignTypography.labelSm,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  AppIconCircleButton(
                                    icon: AppIcons.trash,
                                    semanticLabel: 'Discard ${o.label}',
                                    backgroundColor: AppDesignColors.udhaarTint,
                                    borderColor: null,
                                    iconColor: AppDesignColors.udhaar,
                                    onPressed: () => _discard(o),
                                  ),
                                  const SizedBox(width: AppDesignSpacing.xs),
                                  AppButton(
                                    label: 'Resume',
                                    height: 40,
                                    onPressed: () => _resume(o),
                                  ),
                                ],
                              ),
                            );
                          },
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
