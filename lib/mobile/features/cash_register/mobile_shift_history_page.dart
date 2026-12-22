import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/features/cash_register/data/models/register_shift_model.dart';
import 'package:frantend/features/cash_register/domain/shift_report.dart';
import 'package:frantend/features/cash_register/domain/shift_text.dart';
import 'package:frantend/features/cash_register/presentation/cubit/shift_history_cubit.dart';
import 'package:frantend/features/cash_register/presentation/cubit/shift_history_state.dart';
import 'package:frantend/mobile/features/cash_register/mobile_shift_widgets.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Closed shifts of the branch (`shifts.view`).
class MobileShiftHistoryPage extends StatelessWidget {
  const MobileShiftHistoryPage({
    super.key,
    required this.cubit,
    required this.onOpenShift,
  });

  final ShiftHistoryCubit cubit;
  final ValueChanged<RegisterShiftModel> onOpenShift;

  static const _presets = {
    ShiftDatePreset.today: 'Today',
    ShiftDatePreset.last7Days: '7 days',
    ShiftDatePreset.last30Days: '30 days',
    ShiftDatePreset.all: 'All',
  };

  @override
  Widget build(BuildContext context) {
    return ShiftScaffold(
      title: ShiftText.history,
      body: BlocBuilder<ShiftHistoryCubit, ShiftHistoryState>(
        bloc: cubit,
        builder: (context, state) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDesignSpacing.screenHorizontal,
                ),
                child: Row(
                  children: [
                    for (final preset in _presets.entries) ...[
                      AppCategoryChip(
                        label: preset.value,
                        selected: state.datePreset == preset.key,
                        onTap: () => cubit.setDatePreset(preset.key),
                      ),
                      const SizedBox(width: AppDesignSpacing.sm),
                    ],
                  ],
                ),
              ),
              Expanded(child: _list(state)),
            ],
          );
        },
      ),
    );
  }

  Widget _list(ShiftHistoryState state) {
    const padding = EdgeInsets.all(AppDesignSpacing.screenHorizontal);
    if (state.accessDenied) {
      return const Padding(
        padding: padding,
        child: AppEmptyState(
          illustration: AppIllustrations.noAccess,
          message: ShiftText.noAccess,
        ),
      );
    }
    if (state.error != null) {
      return Padding(
        padding: padding,
        child: AppErrorState(
          message: state.error!,
          retryLabel: 'Retry',
          onRetry: cubit.load,
        ),
      );
    }
    if (state.isLoading && state.shifts.isEmpty) {
      return const Padding(
        padding: padding,
        child: Column(
          children: [
            AppSkeletonBox(width: double.infinity, height: 88),
            SizedBox(height: AppDesignSpacing.sm),
            AppSkeletonBox(width: double.infinity, height: 88),
          ],
        ),
      );
    }
    if (state.shifts.isEmpty) {
      return const SingleChildScrollView(
        padding: padding,
        child: AppEmptyState(
          illustration: AppIllustrations.emptyLedger,
          message: ShiftText.noHistory,
        ),
      );
    }
    return RefreshIndicator(
      color: AppDesignColors.primary,
      onRefresh: cubit.load,
      child: ListView.builder(
        padding: padding,
        itemCount: state.shifts.length + (state.hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == state.shifts.length) {
            return AppButton(
              label: 'Load more',
              variant: AppButtonVariant.secondary,
              loading: state.isLoadingMore,
              expand: true,
              onPressed: cubit.loadMore,
            );
          }
          final shift = state.shifts[index];
          return ShiftListTile(
            shift: shift,
            registerName:
                cubit.registerName(shift.cashRegisterId) ?? shift.register?.name,
            onTap: () => onOpenShift(shift),
          );
        },
      ),
    );
  }
}

/// One shift in a list: when, which counter, who, and how it balanced.
class ShiftListTile extends StatelessWidget {
  const ShiftListTile({
    super.key,
    required this.shift,
    required this.onTap,
    this.registerName,
  });

  final RegisterShiftModel shift;
  final String? registerName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final open = shift.status == 'open';
    final difference =
        open ? null : Decimal.tryParse(shift.cashDifference ?? '');
    final who = [
      ?registerName,
      ?shift.openedByName,
      if (shift.closedByName != null &&
          shift.closedByName != shift.openedByName)
        'closed by ${shift.closedByName}',
    ].join(' · ');
    final secondary = AppDesignTypography.bodySm.copyWith(
      color: AppDesignColors.textSecondary,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppDesignSpacing.sm),
      child: Material(
        color: AppDesignColors.surfaceCard,
        borderRadius: AppDesignRadii.cardRadius,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppDesignRadii.cardRadius,
          child: Container(
            padding: const EdgeInsets.all(AppDesignSpacing.md),
            decoration: BoxDecoration(
              borderRadius: AppDesignRadii.cardRadius,
              border: AppDesignElevation.cardBorder,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ShiftReport.when(shift.openedAt),
                        style: AppDesignTypography.labelLg,
                      ),
                      if (who.isNotEmpty) Text(who, style: secondary),
                      const SizedBox(height: AppDesignSpacing.xs),
                      Text(
                        open
                            ? 'Open now'
                            : difference == null
                                ? 'Closed'
                                : ShiftReport.differenceText(difference),
                        style: AppDesignTypography.labelMd.tnum.copyWith(
                          color: difference == null
                              ? AppDesignColors.textSecondary
                              : ShiftDifferenceBadge.colorsFor(difference).$1,
                        ),
                      ),
                    ],
                  ),
                ),
                const AppIcon(
                  AppIcons.chevronRight,
                  size: 18,
                  color: AppDesignColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
