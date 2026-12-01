import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/sync/sync_status.dart';
import 'package:frantend/features/subscription/presentation/cubit/subscription_cubit.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Top-of-shell status strips for offline connectivity and subscription alerts.
class MobileShellBanners extends StatelessWidget {
  const MobileShellBanners({
    super.key,
    required this.syncStatus,
    this.subscriptionState = const SubscriptionState(),
    this.onOpenSyncCenter,
    this.onRenewTap,
  });

  final SyncStatus syncStatus;
  final SubscriptionState subscriptionState;
  final VoidCallback? onOpenSyncCenter;
  final VoidCallback? onRenewTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final showOffline = !syncStatus.isOnline;
    final subKind = _resolveSubscriptionBanner(subscriptionState, l10n);

    if (!showOffline && subKind == null) {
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
