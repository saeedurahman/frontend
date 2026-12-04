import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/sync/sync_status.dart';
import 'package:frantend/features/subscription/presentation/cubit/subscription_cubit.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Top-of-shell status strips for demo mode, offline connectivity, and
/// subscription alerts.
class MobileShellBanners extends StatelessWidget {
  const MobileShellBanners({
    super.key,
    required this.syncStatus,
    this.subscriptionState = const SubscriptionState(),
    this.isDemo = false,
    this.exitingDemo = false,
    this.onExitDemo,
    this.onOpenSyncCenter,
    this.onRenewTap,
  });

  final SyncStatus syncStatus;
  final SubscriptionState subscriptionState;
  final bool isDemo;
  final bool exitingDemo;
  final VoidCallback? onExitDemo;
  final VoidCallback? onOpenSyncCenter;
  final VoidCallback? onRenewTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final showOffline = !syncStatus.isOnline;
    final subKind = _resolveSubscriptionBanner(subscriptionState, l10n);

    if (!isDemo && !showOffline && subKind == null) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDesignSpacing.screenHorizontal,
        AppDesignSpacing.xs,
        AppDesignSpacing.screenHorizontal,
        AppDesignSpacing.xs,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isDemo)
            _DemoStrip(
              key: const Key('mobile-demo-banner'),
              exiting: exitingDemo,
              onExitDemo: onExitDemo,
            ),
          if (isDemo && (showOffline || subKind != null))
            const SizedBox(height: AppDesignSpacing.sm),
          if (showOffline)
            AppOfflineBanner(
              key: const Key('mobile-offline-banner'),
              actionLabel: onOpenSyncCenter != null
                  ? (l10n?.reviewAction ?? 'Review')
                  : null,
              onAction: onOpenSyncCenter,
            ),
          if (showOffline && subKind != null)
            const SizedBox(height: AppDesignSpacing.sm),
          if (subKind != null)
            _SubscriptionStrip(
              key: Key(
                subKind.isDanger
                    ? 'mobile-banner-read-only'
                    : 'mobile-banner-expiry',
              ),
              message: subKind.message,
              isDanger: subKind.isDanger,
              actionLabel: l10n?.renewAction ?? 'Renew',
              onAction: onRenewTap,
            ),
        ],
      ),
    );
  }

  _SubBannerModel? _resolveSubscriptionBanner(
    SubscriptionState state,
    AppLocalizations? l10n,
  ) {
    if (state.isBlocked) return null;
    if (state.isGraceReadOnly) {
      return _SubBannerModel(
        message:
            l10n?.subscriptionReadOnlyBanner ?? 'Read-only mode · Grace period',
        isDanger: true,
      );
    }
    if (state.showExpiryBanner) {
      final days = state.daysLeft!;
      final when = switch (days) {
        0 => 'today',
        1 => 'in 1 day',
        _ => 'in $days days',
      };
      return _SubBannerModel(
        message:
            l10n?.subscriptionEndsBanner(when) ?? 'Subscription ends $when',
        isDanger: false,
      );
    }
    return null;
  }
}

class _DemoStrip extends StatelessWidget {
  const _DemoStrip({
    super.key,
    required this.exiting,
    this.onExitDemo,
  });

  final bool exiting;
  final VoidCallback? onExitDemo;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppDesignColors.infoTint,
        borderRadius: AppDesignRadii.inputRadius,
        border: Border.all(
          color: AppDesignColors.info.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        children: [
          const AppIcon(
            AppIcons.demoStore,
            size: 16,
            color: AppDesignColors.info,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Demo mode, data resets daily',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppDesignTypography.labelMd.copyWith(
                color: AppDesignColors.info,
              ),
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: exiting ? null : onExitDemo,
            borderRadius: AppDesignRadii.pillRadius,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: exiting
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppDesignColors.info,
                      ),
                    )
                  : Text(
                      'Exit demo',
                      style: AppDesignTypography.labelMd.copyWith(
                        color: AppDesignColors.info,
                        decoration: TextDecoration.underline,
                        decorationColor: AppDesignColors.info,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SubBannerModel {
  const _SubBannerModel({required this.message, required this.isDanger});
  final String message;
  final bool isDanger;
}

class _SubscriptionStrip extends StatelessWidget {
  const _SubscriptionStrip({
    super.key,
    required this.message,
    required this.isDanger,
    required this.actionLabel,
    this.onAction,
  });

  final String message;
  final bool isDanger;
  final String actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final bg = isDanger
        ? AppDesignColors.udhaarTint
        : AppDesignColors.warningTint;
    final fg = isDanger
        ? AppDesignColors.udhaar
        : AppDesignColors.warningText;
    final border = isDanger
        ? AppDesignColors.udhaar.withValues(alpha: 0.28)
        : AppDesignColors.warningBorder;
    final iconColor = isDanger
        ? AppDesignColors.udhaar
        : AppDesignColors.warning;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppDesignRadii.inputRadius,
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          AppIcon(
            isDanger ? AppIcons.lock : AppIcons.warning,
            size: 18,
            color: iconColor,
          ),
          const SizedBox(width: AppDesignSpacing.sm),
          Expanded(
            child: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppDesignTypography.labelSm.copyWith(color: fg).tnum,
            ),
          ),
          if (onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: isDanger
                    ? AppDesignColors.udhaar
                    : AppDesignColors.primary,
                minimumSize: const Size(48, 40),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: Text(
                actionLabel,
                style: AppDesignTypography.labelSm.copyWith(
                  color: isDanger
                      ? AppDesignColors.udhaar
                      : AppDesignColors.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
