import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/sync/sync_status.dart';
import 'package:frantend/mobile/shell/mobile_access_map.dart';
import 'package:frantend/mobile/shell/mobile_coming_soon.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Permission-gated More screen matching `more_menu_390x844.png`.
/// Actions filter strictly via `MobileAccessMap.visibleMoreActionsFor(access)`.
class MobileMorePage extends StatelessWidget {
  const MobileMorePage({
    super.key,
    required this.userName,
    required this.roleLabel,
    required this.access,
    required this.syncStatus,
    required this.onActionTap,
    required this.onLockScreen,
    required this.onSignOut,
    this.isSigningOut = false,
    this.signOutError,
    this.subscriptionSummary = 'Standard · Active',
    this.branchSummary = 'Main counter',
    this.onOpenDebugGallery,
  });

  final String userName;
  final String roleLabel;
  final UserAccess access;
  final SyncStatus syncStatus;
  final ValueChanged<MobileMoreAction> onActionTap;
  final VoidCallback onLockScreen;
  final VoidCallback onSignOut;
  final bool isSigningOut;
  final String? signOutError;
  final String subscriptionSummary;
  final String branchSummary;
  final VoidCallback? onOpenDebugGallery;

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first
          .substring(0, parts.first.length.clamp(0, 2))
          .toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final actions = MobileAccessMap.visibleMoreActionsFor(access);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppDesignSpacing.screenHorizontal,
        AppDesignSpacing.xs,
        AppDesignSpacing.screenHorizontal,
        AppDesignSpacing.lg,
      ),
      children: [
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(
                  color: AppDesignColors.primaryTint,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    _initials(userName),
                    style: AppDesignTypography.labelLg.copyWith(
                      color: AppDesignColors.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      userName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppDesignTypography.titleMd,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      roleLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppDesignTypography.bodySm,
                    ),
                  ],
                ),
              ),
              const AppStatusPill(
                label: 'Active',
                tone: AppStatusTone.positive,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppDesignSpacing.md12),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < actions.length; i++) ...[
                if (i > 0)
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: AppDesignColors.borderSubtle,
                  ),
                _MoreMenuItemTile(
                  action: actions[i],
                  l10n: l10n,
                  syncStatus: syncStatus,
                  subscriptionSummary: subscriptionSummary,
                  branchSummary: branchSummary,
                  onTap: () => onActionTap(actions[i]),
                ),
              ],
            ],
          ),
        ),
        if (!kReleaseMode && onOpenDebugGallery != null) ...[
          const SizedBox(height: AppDesignSpacing.md12),
          AppButton(
            label: 'Developer: Open M0 Gallery',
            variant: AppButtonVariant.secondary,
            expand: true,
            onPressed: onOpenDebugGallery,
          ),
        ],
        if (signOutError != null) ...[
          const SizedBox(height: AppDesignSpacing.md12),
          Container(
            padding: const EdgeInsets.all(AppDesignSpacing.md12),
            decoration: BoxDecoration(
              color: AppDesignColors.udhaarTint,
              borderRadius: AppDesignRadii.inputRadius,
              border: Border.all(
                color: AppDesignColors.udhaar.withValues(alpha: 0.25),
              ),
            ),
            child: Text(
              signOutError!,
              style: AppDesignTypography.bodySm.copyWith(
                color: AppDesignColors.udhaar,
              ),
            ),
          ),
        ],
        const SizedBox(height: AppDesignSpacing.md12),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: l10n?.moreLockScreen ?? 'Lock screen',
                leadingIcon: AppIcons.lock,
                variant: AppButtonVariant.secondary,
                onPressed: onLockScreen,
              ),
            ),
            const SizedBox(width: AppDesignSpacing.sm),
            Expanded(
              child: _TintedSignOutButton(
                label: l10n?.moreSignOut ?? 'Sign out',
                loading: isSigningOut,
                onTap: onSignOut,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MoreMenuItemTile extends StatelessWidget {
  const _MoreMenuItemTile({
    required this.action,
    required this.l10n,
    required this.syncStatus,
    required this.subscriptionSummary,
    required this.branchSummary,
    required this.onTap,
  });

  final MobileMoreAction action;
  final AppLocalizations? l10n;
  final SyncStatus syncStatus;
  final String subscriptionSummary;
  final String branchSummary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (_, title, subtitle, liveBadge, liveTone) = switch (action) {
      MobileMoreAction.products => (
        AppIcons.allProducts,
        'Products & Catalog',
        'Prices, barcodes & stock rules',
        null,
        AppStatusTone.info,
      ),
      MobileMoreAction.inventory => (
        AppIcons.catBox,
        'Inventory & Stock',
        'Stock levels, low stock & expiry',
        null,
        AppStatusTone.info,
      ),
      MobileMoreAction.purchases => (
        AppIcons.posPurchase,
        'Purchase Orders',
        'Order stock & receive goods',
        null,
        AppStatusTone.info,
      ),
      MobileMoreAction.suppliers => (
        AppIcons.posCustomers,
        'Suppliers',
        'Directory, balances & details',
        null,
        AppStatusTone.info,
      ),
      MobileMoreAction.cashRegister => (
        AppIcons.cashDrawer,
        l10n?.moreCashRegister ?? 'Cash Register & Shifts',
        branchSummary,
        null,
        AppStatusTone.info,
      ),
      MobileMoreAction.expenses => (
        AppIcons.khataPay,
        l10n?.moreExpenses ?? 'Expenses',
        'Daily shop spending',
        null,
        AppStatusTone.info,
      ),
      MobileMoreAction.reports => (
        AppIcons.navDashboard,
        l10n?.moreReportsExports ?? 'Reports & Exports',
        'Daily totals, profit & export',
        null,
        AppStatusTone.info,
      ),
      MobileMoreAction.staff => (
        AppIcons.posCustomers,
        l10n?.moreStaffRoles ?? 'Staff & Roles',
        'Cashiers, managers & access',
        null,
        AppStatusTone.info,
      ),
      MobileMoreAction.subscription => (
        AppIcons.crown,
        l10n?.moreSubscriptionPlan ?? 'Subscription & Plan',
        subscriptionSummary,
        null,
        AppStatusTone.positive,
      ),
      MobileMoreAction.syncCenter => (
        AppIcons.sync,
        l10n?.moreSyncCenter ?? 'Sync Center',
        syncStatus.kind == SyncStatusKind.online ? 'All caught up' : null,
        syncStatus.failed > 0
            ? '${syncStatus.failed} issue'
            : (syncStatus.pending > 0 ? '${syncStatus.pending} waiting' : null),
        syncStatus.failed > 0 ? AppStatusTone.danger : AppStatusTone.warning,
      ),
      MobileMoreAction.printerSettings => (
        AppIcons.printer,
        l10n?.morePrinterSettings ?? 'Printer & Settings',
        'Thermal & tax rules',
        null,
        AppStatusTone.info,
      ),
      MobileMoreAction.helpSupport => (
        AppIcons.help,
        l10n?.moreHelpSupport ?? 'Help & Support',
        'Offline help & contact',
        null,
        AppStatusTone.info,
      ),
    };
    // Not on this phone yet: the row says so before it is opened.
    final icon = MobileMoreActionVisuals.iconOf(action);
    final soon = MobileComingSoon.gates(action);
    final badge = soon ? 'Soon' : liveBadge;
    final tone = soon ? AppStatusTone.neutral : liveTone;

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: AppDesignSpacing.minTouchTarget,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              AppIcon(icon, size: 20, color: AppDesignColors.textPrimary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppDesignTypography.labelMd,
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppDesignTypography.bodySm,
                      ),
                    ],
                  ],
                ),
              ),
              if (badge != null) ...[
                const SizedBox(width: 8),
                AppStatusPill(
                  key: soon ? Key('more-soon-${action.name}') : null,
                  label: badge,
                  tone: tone,
                ),
              ],
              const SizedBox(width: 6),
              const AppIcon(
                AppIcons.chevronRight,
                size: 16,
                color: AppDesignColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TintedSignOutButton extends StatelessWidget {
  const _TintedSignOutButton({
    required this.label,
    required this.loading,
    required this.onTap,
  });

  final String label;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppDesignColors.udhaarTint,
      borderRadius: AppDesignRadii.buttonRadius,
      child: InkWell(
        onTap: loading
            ? null
            : () {
                HapticFeedback.lightImpact();
                onTap();
              },
        borderRadius: AppDesignRadii.buttonRadius,
        child: Container(
          height: AppDesignSpacing.minTouchTarget,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (loading)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppDesignColors.udhaar,
                  ),
                )
              else
                const AppIcon(
                  AppIcons.logout,
                  size: 18,
                  color: AppDesignColors.udhaar,
                ),
              const SizedBox(width: 6),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: AppDesignTypography.labelLg.copyWith(
                      color: AppDesignColors.udhaar,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The icon each More section uses (the row and its Coming soon screen).
abstract final class MobileMoreActionVisuals {
  static AppIcons iconOf(MobileMoreAction action) => switch (action) {
    MobileMoreAction.products => AppIcons.allProducts,
    MobileMoreAction.inventory => AppIcons.catBox,
    MobileMoreAction.purchases => AppIcons.posPurchase,
    MobileMoreAction.suppliers => AppIcons.posCustomers,
    MobileMoreAction.cashRegister => AppIcons.cashDrawer,
    MobileMoreAction.expenses => AppIcons.khataPay,
    MobileMoreAction.reports => AppIcons.navDashboard,
    MobileMoreAction.staff => AppIcons.posCustomers,
    MobileMoreAction.subscription => AppIcons.crown,
    MobileMoreAction.syncCenter => AppIcons.sync,
    MobileMoreAction.printerSettings => AppIcons.printer,
    MobileMoreAction.helpSupport => AppIcons.help,
  };
}
