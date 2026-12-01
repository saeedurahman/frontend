import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/customers/data/models/customer_model.dart';
import 'package:frantend/features/pos/presentation/cubit/customer_picker_cubit.dart';
import 'package:frantend/features/pos/presentation/cubit/customer_picker_state.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Result returned from [MobileCustomerPickerSheet]. Distinguishes cancelling
/// (`null` from `pop()`) from explicitly choosing Walk-in or a customer.
sealed class MobileCustomerSelection {
  const MobileCustomerSelection();
}

class MobileWalkInSelected extends MobileCustomerSelection {
  const MobileWalkInSelected();
}

class MobileCustomerSelected extends MobileCustomerSelection {
  const MobileCustomerSelected(this.customer, {this.unsynced = false});
  final CustomerModel customer;
  final bool unsynced;
}

/// Mobile customer selector bottom sheet backed by [CustomerPickerCubit].
/// Shows offline/pending `"Not synced yet"` pills on newly created local rows.
class MobileCustomerPickerSheet extends StatefulWidget {
  const MobileCustomerPickerSheet({
    super.key,
    this.cubit,
    this.selectedCustomerId,
    this.canSeeBalances = true,
  });

  final CustomerPickerCubit? cubit;
  final String? selectedCustomerId;
  final bool canSeeBalances;

  static Future<MobileCustomerSelection?> show(
    BuildContext context, {
    CustomerPickerCubit? cubit,
    String? selectedCustomerId,
    bool canSeeBalances = true,
  }) {
    return showAppBottomSheet<MobileCustomerSelection>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MobileCustomerPickerSheet(
        cubit: cubit,
        selectedCustomerId: selectedCustomerId,
        canSeeBalances: canSeeBalances,
      ),
    );
  }

  @override
  State<MobileCustomerPickerSheet> createState() =>
      _MobileCustomerPickerSheetState();
}

class _MobileCustomerPickerSheetState extends State<MobileCustomerPickerSheet> {
  late final CustomerPickerCubit? _cubit;
  late final bool _ownsCubit;

  final _searchCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _limitCtrl = TextEditingController(text: '0');

  @override
  void initState() {
    super.initState();
    if (widget.cubit != null) {
      _cubit = widget.cubit;
      _ownsCubit = false;
    } else if (sl.isRegistered<CustomerPickerCubit>()) {
      _cubit = sl<CustomerPickerCubit>();
      _ownsCubit = true;
    } else {
      _cubit = null;
      _ownsCubit = false;
    }
    _cubit?.loadInitial();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _limitCtrl.dispose();
    if (_ownsCubit) {
      _cubit?.close();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.82;
    final cubit = _cubit;

    return SizedBox(
      height: maxHeight,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppDesignSpacing.md,
          AppDesignSpacing.md12,
          AppDesignSpacing.md,
          AppDesignSpacing.md + bottomInset,
        ),
        child: Column(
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
                    'Select customer',
                    style: AppDesignTypography.headlineMd,
                  ),
                ),
                AppIconCircleButton(
                  icon: AppIcons.close,
                  semanticLabel: 'Close customer picker',
                  backgroundColor: AppDesignColors.surfaceWell,
                  borderColor: null,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.md12),
            if (cubit == null)
              const Expanded(
                child: AppEmptyState(
                  illustration: AppIllustrations.emptyLedger,
                  message: 'Customer directory is not ready yet.',
                ),
              )
            else
              Expanded(
                child: BlocBuilder<CustomerPickerCubit, CustomerPickerState>(
                  bloc: cubit,
                  builder: (context, state) {
                    if (state.showCreateForm) {
                      return _CreateCustomerForm(
                        nameCtrl: _nameCtrl,
                        phoneCtrl: _phoneCtrl,
                        limitCtrl: _limitCtrl,
                        isSaving: state.isCreating,
                        error: state.error,
                        onCancel: () => cubit.search(_searchCtrl.text),
                        onSave: () async {
                          final created = await cubit.createCustomer(
                            name: _nameCtrl.text,
                            phone: _phoneCtrl.text,
                            creditLimit: _limitCtrl.text.trim().isEmpty
                                ? '0'
                                : _limitCtrl.text.trim(),
                          );
                          if (created != null && context.mounted) {
                            Navigator.of(context).pop(
                              MobileCustomerSelected(created, unsynced: true),
                            );
                          }
                        },
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: AppSearchField(
                                controller: _searchCtrl,
                                hint: 'Search customers',
                                onChanged: cubit.search,
                              ),
                            ),
                            const SizedBox(width: AppDesignSpacing.sm),
                            AppIconCircleButton(
                              icon: AppIcons.plus,
                              semanticLabel: 'New customer',
                              backgroundColor: AppDesignColors.primaryTint,
                              borderColor: AppDesignColors.primary,
                              iconColor: AppDesignColors.primary,
                              onPressed: cubit.showCreateForm,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppDesignSpacing.md12),
                        _WalkInTile(
                          selected: widget.selectedCustomerId == null,
                          onTap: () => Navigator.of(context)
                              .pop(const MobileWalkInSelected()),
                        ),
                        const SizedBox(height: AppDesignSpacing.sm),
                        if (state.isSearching)
                          const LinearProgressIndicator(minHeight: 2),
                        if (state.error != null) ...[
                          const SizedBox(height: AppDesignSpacing.sm),
                          Text(
                            state.error!,
                            style: AppDesignTypography.bodySm.copyWith(
                              color: AppDesignColors.udhaar,
                            ),
                          ),
                        ],
                        Expanded(
                          child: state.results.isEmpty && !state.isSearching
                              ? AppEmptyState(
                                  illustration: AppIllustrations.emptyLedger,
                                  message: 'No matching customers',
                                  actionLabel: 'Add new customer',
                                  onAction: cubit.showCreateForm,
                                )
                              : ListView.separated(
                                  itemCount: state.results.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: AppDesignSpacing.sm),
                                  itemBuilder: (context, index) {
                                    final customer = state.results[index];
                                    final unsynced = state.unsyncedIds
                                        .contains(customer.id);
                                    return _CustomerPickerRow(
                                      customer: customer,
                                      selected:
                                          customer.id == widget.selectedCustomerId,
                                      unsynced: unsynced,
                                      notSyncedLabel:
                                          l10n?.notSyncedYetLabel ??
                                          'Not synced yet',
                                      canSeeBalances: widget.canSeeBalances,
                                      onTap: () => Navigator.of(context).pop(
                                        MobileCustomerSelected(
                                          customer,
                                          unsynced: unsynced,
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
              ),
          ],
        ),
      ),
    );
  }
}

class _WalkInTile extends StatelessWidget {
  const _WalkInTile({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      borderColor:
          selected ? AppDesignColors.primary : AppDesignColors.borderSubtle,
      backgroundColor:
          selected ? AppDesignColors.primaryTint : AppDesignColors.surfaceCard,
      padding: const EdgeInsets.symmetric(
        horizontal: AppDesignSpacing.md12,
        vertical: AppDesignSpacing.sm,
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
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
                Text(
                  AppLocalizations.of(context)?.walkInCustomerCash ??
                      'Walk-in customer (cash)',
                  style: AppDesignTypography.labelLg,
                ),
                Text(
                  'Cash or digital payment only',
                  style: AppDesignTypography.bodySm,
                ),
              ],
            ),
          ),
          if (selected)
            const AppIcon(
              AppIcons.check,
              size: 18,
              color: AppDesignColors.primary,
            ),
        ],
      ),
    );
  }
}

class _CustomerPickerRow extends StatelessWidget {
  const _CustomerPickerRow({
    required this.customer,
    required this.selected,
    required this.unsynced,
    required this.notSyncedLabel,
    required this.canSeeBalances,
    required this.onTap,
  });

  final CustomerModel customer;
  final bool selected;
  final bool unsynced;
  final String notSyncedLabel;
  final bool canSeeBalances;
  final VoidCallback onTap;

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
    final bal = Decimal.tryParse(customer.balance ?? '');
    String subtitle = customer.phone?.trim().isNotEmpty == true
        ? customer.phone!.trim()
        : 'Saved customer';
    if (canSeeBalances && bal != null && bal < Decimal.zero) {
      subtitle = '$subtitle · Owes ${formatPKR(-bal, hideZeroDecimals: true)}';
    } else if (canSeeBalances && bal != null && bal > Decimal.zero) {
      subtitle = '$subtitle · Advance ${formatPKR(bal, hideZeroDecimals: true)}';
    }

    return AppCard(
      onTap: onTap,
      borderColor:
          selected ? AppDesignColors.primary : AppDesignColors.borderSubtle,
      backgroundColor:
          selected ? AppDesignColors.primaryTint : AppDesignColors.surfaceCard,
      padding: const EdgeInsets.symmetric(
        horizontal: AppDesignSpacing.md12,
        vertical: AppDesignSpacing.sm,
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: AppDesignColors.infoTint,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                _initialsOf(customer.name),
                style: AppDesignTypography.labelMd.copyWith(
                  color: AppDesignColors.info,
                ),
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
                        customer.name,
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
          if (selected)
            const AppIcon(
              AppIcons.check,
              size: 18,
              color: AppDesignColors.primary,
            ),
        ],
      ),
    );
  }
}

class _CreateCustomerForm extends StatelessWidget {
  const _CreateCustomerForm({
    required this.nameCtrl,
    required this.phoneCtrl,
    required this.limitCtrl,
    required this.isSaving,
    required this.error,
    required this.onCancel,
    required this.onSave,
  });

  final TextEditingController nameCtrl;
  final TextEditingController phoneCtrl;
  final TextEditingController limitCtrl;
  final bool isSaving;
  final String? error;
  final VoidCallback onCancel;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Quick add customer', style: AppDesignTypography.titleMd),
          const SizedBox(height: 4),
          Text(
            'Saved offline right away and synced automatically.',
            style: AppDesignTypography.bodySm,
          ),
          const SizedBox(height: AppDesignSpacing.md12),
          AppTextField(
            label: 'Customer name',
            hint: 'e.g. Zahid Khan',
            controller: nameCtrl,
          ),
          const SizedBox(height: AppDesignSpacing.sm),
          AppTextField(
            label: 'Phone (optional)',
            hint: '0300 1234567',
            controller: phoneCtrl,
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: AppDesignSpacing.sm),
          AppTextField(
            label: 'Credit limit (Rs.)',
            hint: '0 = no limit',
            controller: limitCtrl,
            keyboardType: TextInputType.number,
          ),
          if (error != null) ...[
            const SizedBox(height: AppDesignSpacing.sm),
            Text(
              error!,
              style: AppDesignTypography.bodySm.copyWith(
                color: AppDesignColors.udhaar,
              ),
            ),
          ],
          const SizedBox(height: AppDesignSpacing.md),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Back',
                  variant: AppButtonVariant.secondary,
                  onPressed: isSaving ? null : onCancel,
                ),
              ),
              const SizedBox(width: AppDesignSpacing.sm),
              Expanded(
                child: AppButton(
                  label: 'Save customer',
                  loading: isSaving,
                  onPressed: isSaving ? null : onSave,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
