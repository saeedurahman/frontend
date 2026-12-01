import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/features/branches/presentation/cubit/branch_selector_state.dart';
import 'package:frantend/features/settings/data/models/branch_model.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Opens the mobile branch switcher bottom sheet matching
/// `banners_branch_sheet_390x844.png`.
Future<void> showMobileBranchSelectorSheet({
  required BuildContext context,
  required BranchSelectorState branchState,
  required ValueChanged<String> onSelectBranch,
}) {
  return showAppBottomSheet<void>(
    context: context,
    builder: (ctx) => MobileBranchSelectorSheet(
      branchState: branchState,
      onSelectBranch: (branchId) {
        onSelectBranch(branchId);
        Navigator.of(ctx).pop();
      },
      onClose: () => Navigator.of(ctx).pop(),
    ),
  );
}

class MobileBranchSelectorSheet extends StatelessWidget {
  const MobileBranchSelectorSheet({
    super.key,
    required this.branchState,
    required this.onSelectBranch,
    this.onClose,
  });

  final BranchSelectorState branchState;
  final ValueChanged<String> onSelectBranch;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final branches = branchState.availableBranches;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDesignSpacing.screenHorizontal,
        AppDesignSpacing.sm,
        AppDesignSpacing.screenHorizontal,
        AppDesignSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: AppDesignColors.borderSubtle,
                borderRadius: AppDesignRadii.pillRadius,
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n?.switchBranchTitle ?? 'Switch branch',
                      style: AppDesignTypography.headlineSm,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n?.switchBranchSubtitle ??
                          'Data & register switch cleanly per branch',
                      style: AppDesignTypography.bodySm,
                    ),
                  ],
                ),
              ),
              AppIconCircleButton(
                icon: AppIcons.close,
                semanticLabel: 'Close',
                backgroundColor: AppDesignColors.surfaceWell,
                iconColor: AppDesignColors.textPrimary,
                borderColor: null,
                onPressed: onClose ?? () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: AppDesignSpacing.md12),
          if (branches.isEmpty)
            AppCard(
              child: _BranchRowTile(
                name: branchState.selectedBranchName,
                subtitle: 'Active branch',
                selected: true,
                enabled: false,
                onTap: () {},
              ),
            )
          else
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.5,
              ),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: branches.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, index) {
                  final branch = branches[index];
                  final selected = branch.id == branchState.selectedBranchId;
                  return _BranchOptionCard(
                    branch: branch,
                    selected: selected,
                    canSwitch: branchState.canSwitch && branch.isActive,
                    onTap: () => onSelectBranch(branch.id),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _BranchOptionCard extends StatelessWidget {
  const _BranchOptionCard({
    required this.branch,
    required this.selected,
    required this.canSwitch,
    required this.onTap,
  });

  final BranchModel branch;
  final bool selected;
  final bool canSwitch;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subtitleParts = <String>[
      if (branch.address != null && branch.address!.trim().isNotEmpty)
        branch.address!.trim(),
      if (branch.isDefault) 'Main branch',
      if (!branch.isActive) 'Inactive',
    ];
    final subtitle = subtitleParts.isEmpty
        ? (selected ? 'Current branch' : 'Tap to switch')
        : subtitleParts.join(' · ');

    return AppCard(
      onTap: canSwitch ? onTap : null,
      backgroundColor:
          selected ? AppDesignColors.primaryTint : AppDesignColors.surfaceCard,
      borderColor: selected ? AppDesignColors.primary : null,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: _BranchRowTile(
        name: branch.name,
        subtitle: subtitle,
        selected: selected,
        enabled: canSwitch || selected,
        onTap: onTap,
      ),
    );
  }
}

class _BranchRowTile extends StatelessWidget {
  const _BranchRowTile({
    required this.name,
    required this.subtitle,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String name;
  final String subtitle;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected
        ? AppDesignColors.primary
        : (enabled ? AppDesignColors.textPrimary : AppDesignColors.textSecondary);
    return Row(
      children: [
        AppIcon(
          AppIcons.branch,
          size: 20,
          color: selected ? AppDesignColors.primary : AppDesignColors.textSecondary,
          duotoneColor: AppDesignColors.surfaceCard,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppDesignTypography.labelMd.copyWith(color: fg),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppDesignTypography.bodySm,
              ),
            ],
          ),
        ),
        if (selected)
          const Padding(
            padding: EdgeInsetsDirectional.only(start: 8),
            child: AppIcon(
              AppIcons.check,
              size: 18,
              color: AppDesignColors.primary,
            ),
          ),
      ],
    );
  }
}
