import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/mobile/widgets/app_icon.dart';

enum AppStatusTone {
  positive,
  warning,
  danger,
  info,
  neutral,
}

/// Compact pill badge with minimum 12sp text and semantic colours.
class AppStatusPill extends StatelessWidget {
  const AppStatusPill({
    super.key,
    required this.label,
    this.tone = AppStatusTone.neutral,
    this.icon,
  });

  final String label;
  final AppStatusTone tone;
  final AppIcons? icon;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      AppStatusTone.positive => (
          AppDesignColors.jamaTint,
          AppDesignColors.jama,
        ),
      AppStatusTone.warning => (
          AppDesignColors.warningTint,
          AppDesignColors.warningText,
        ),
      AppStatusTone.danger => (
          AppDesignColors.udhaarTint,
          AppDesignColors.udhaar,
        ),
      AppStatusTone.info => (
          AppDesignColors.infoTint,
          AppDesignColors.info,
        ),
      AppStatusTone.neutral => (
          AppDesignColors.surfaceWell,
          AppDesignColors.textSecondary,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppDesignRadii.pillRadius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            AppIcon(icon!, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppDesignTypography.labelSm.copyWith(color: fg).tnum,
            ),
          ),
        ],
      ),
    );
  }
}

/// Filterable category chip with 48dp accessible touch height.
class AppCategoryChip extends StatelessWidget {
  const AppCategoryChip({
    super.key,
    required this.label,
    required this.selected,
    this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap?.call();
              },
        borderRadius: AppDesignRadii.pillRadius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppDesignSpacing.minTouchTarget,
          ),
          child: Center(
            widthFactor: 1.0,
            heightFactor: 1.0,
            child: AnimatedContainer(
              duration: AppDesignMotion.durationOf(
                context,
                AppDesignMotion.fast,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: selected
                    ? AppDesignColors.primaryTint
                    : AppDesignColors.surfaceCard,
                borderRadius: AppDesignRadii.pillRadius,
                border: Border.all(
                  color: selected
                      ? AppDesignColors.primary
                      : AppDesignColors.borderSubtle,
                ),
              ),
              child: Text(
                label,
                style: AppDesignTypography.labelSm.copyWith(
                  color: selected
                      ? AppDesignColors.primary
                      : AppDesignColors.textSecondary,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Quick-amount or quick-quantity pill; highlights ONLY when [selected] is true.
class AppQuickChip extends StatelessWidget {
  const AppQuickChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap?.call();
              },
        borderRadius: AppDesignRadii.pillRadius,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? AppDesignColors.primaryTint
                : AppDesignColors.surfaceWell,
            borderRadius: AppDesignRadii.pillRadius,
            border: Border.all(
              color: selected
                  ? AppDesignColors.primary
                  : AppDesignColors.borderSubtle,
            ),
          ),
          child: Center(
            widthFactor: 1.0,
            heightFactor: 1.0,
            child: Text(
              label,
              style: AppDesignTypography.labelMd
                  .copyWith(
                    color: selected
                        ? AppDesignColors.primary
                        : AppDesignColors.textPrimary,
                  )
                  .tnum,
            ),
          ),
        ),
      ),
    );
  }
}

enum AppSyncState { allSynced, syncing, offline, pending, failed }

/// Shows a green dot when synced; in [compact] mode (top bar) renders a compact
/// dot/icon + count so shop and branch names keep >= 60% bar width at 360dp.
class AppSyncIndicator extends StatelessWidget {
  const AppSyncIndicator({
    super.key,
    required this.state,
    this.pendingCount = 0,
    this.compact = true,
    this.onTap,
  });

  final AppSyncState state;
  final int pendingCount;
  final bool compact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tooltipText = switch (state) {
      AppSyncState.allSynced => l10n?.allSynced ?? 'All synced',
      AppSyncState.syncing => l10n?.syncing ?? 'Syncing…',
      AppSyncState.offline => l10n?.offlineMode ?? 'Offline',
      AppSyncState.pending => '$pendingCount waiting',
      AppSyncState.failed =>
        pendingCount == 1 ? '1 needs attention' : '$pendingCount need attention',
    };

    Widget wrapTap(Widget child) {
      return Semantics(
        button: onTap != null,
        label: tooltipText,
        child: Tooltip(
          message: tooltipText,
          child: onTap == null
              ? child
              : InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onTap!.call();
                  },
                  borderRadius: AppDesignRadii.pillRadius,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: AppDesignSpacing.minTouchTarget,
                      minWidth: 28,
                    ),
                    child: Center(
                      widthFactor: 1.0,
                      heightFactor: 1.0,
                      child: child,
                    ),
                  ),
                ),
        ),
      );
    }

    if (state == AppSyncState.allSynced && compact) {
      return wrapTap(
        Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
            color: AppDesignColors.jama,
            shape: BoxShape.circle,
          ),
        ),
      );
    }

    if (!compact) {
      final (label, tone, icon) = switch (state) {
        AppSyncState.syncing => (
            l10n?.syncing ?? 'Syncing',
            AppStatusTone.info,
            AppIcons.sync,
          ),
        AppSyncState.offline => (
            l10n?.offlineMode ?? 'Offline',
            AppStatusTone.warning,
            AppIcons.offline,
          ),
        AppSyncState.pending => (
            '$pendingCount waiting',
            AppStatusTone.warning,
            AppIcons.sync,
          ),
        AppSyncState.failed => (
            pendingCount == 1 ? '1 issue' : '$pendingCount issues',
            AppStatusTone.danger,
            AppIcons.error,
          ),
        AppSyncState.allSynced => (
            l10n?.allSynced ?? 'All synced',
            AppStatusTone.positive,
            AppIcons.verified,
          ),
      };
      return wrapTap(AppStatusPill(label: label, tone: tone, icon: icon));
    }

    final (bg, fg, dotColor, icon, countText) = switch (state) {
      AppSyncState.pending => (
          AppDesignColors.warningTint,
          AppDesignColors.warningText,
          AppDesignColors.warning,
          null,
          '$pendingCount',
        ),
      AppSyncState.failed => (
          AppDesignColors.udhaarTint,
          AppDesignColors.udhaar,
          AppDesignColors.udhaar,
          AppIcons.error,
          pendingCount > 0 ? '$pendingCount' : '!',
        ),
      AppSyncState.syncing => (
          AppDesignColors.infoTint,
          AppDesignColors.info,
          AppDesignColors.info,
          AppIcons.sync,
          pendingCount > 0 ? '$pendingCount' : '',
        ),
      AppSyncState.offline => (
          AppDesignColors.warningTint,
          AppDesignColors.warningText,
          AppDesignColors.warning,
          AppIcons.offline,
          pendingCount > 0 ? '$pendingCount' : '',
        ),
      AppSyncState.allSynced => (
          AppDesignColors.jamaTint,
          AppDesignColors.jama,
          AppDesignColors.jama,
          null,
          '',
        ),
    };

    return wrapTap(
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: AppDesignRadii.pillRadius,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null)
              AppIcon(icon, size: 13, color: fg)
            else
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
            if (countText.isNotEmpty) ...[
              const SizedBox(width: 4),
              Text(
                countText,
                style: AppDesignTypography.labelSm.copyWith(color: fg).tnum,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Persistent calm warning strip displayed when the device is offline.
class AppOfflineBanner extends StatelessWidget {
  const AppOfflineBanner({
    super.key,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final text = message ??
        AppLocalizations.of(context)?.offlineBannerText ??
        'Offline · Saved on this phone, will sync';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppDesignColors.warningTint,
        borderRadius: AppDesignRadii.inputRadius,
        border: Border.all(color: AppDesignColors.warningBorder),
      ),
      child: Row(
        children: [
          const AppIcon(
            AppIcons.offline,
            size: 18,
            color: AppDesignColors.warning,
          ),
          const SizedBox(width: AppDesignSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: AppDesignTypography.labelSm.copyWith(
                color: AppDesignColors.warningText,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: AppDesignColors.warningText,
                minimumSize: const Size(48, 36),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: Text(
                actionLabel!,
                style: AppDesignTypography.labelSm.copyWith(
                  color: AppDesignColors.warningText,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
