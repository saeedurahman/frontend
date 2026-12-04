import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/mobile/widgets/app_buttons.dart';
import 'package:frantend/mobile/widgets/app_cards.dart';
import 'package:frantend/mobile/widgets/app_icon.dart';

/// Opens a calm spring/ease-out bottom sheet respecting safe areas & reduce-motion.
Future<T?> showAppBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    // A tall sheet (or one pushed up by the keyboard) stops below the status
    // bar instead of sliding under it.
    useSafeArea: true,
    backgroundColor: AppDesignColors.surfaceCard,
    barrierColor: AppDesignColors.scrim,
    shape: RoundedRectangleBorder(
      borderRadius: AppDesignRadii.sheetTopRadius,
    ),
    builder: (ctx) => SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        // The keyboard is accounted for once, here: a sheet that adds the
        // inset itself would otherwise be lifted twice (taller than the
        // screen, with its button pushed out of reach).
        child: MediaQuery.removeViewInsets(
          context: ctx,
          removeBottom: true,
          child: Builder(builder: builder),
        ),
      ),
    ),
  );
}

/// Calm confirmation dialog adhering to Pak Khata shape and typography rules.
Future<bool?> showAppConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  String? cancelLabel,
  bool destructive = false,
}) {
  return showDialog<bool>(
    context: context,
    barrierColor: AppDesignColors.scrim,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: AppDesignTypography.headlineSm),
      content: Text(
        message,
        style: AppDesignTypography.bodyMd.copyWith(
          color: AppDesignColors.textSecondary,
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: cancelLabel ??
                    AppLocalizations.of(ctx)?.cancel ??
                    'Cancel',
                variant: AppButtonVariant.secondary,
                onPressed: () => Navigator.of(ctx).pop(false),
              ),
            ),
            const SizedBox(width: AppDesignSpacing.sm),
            Expanded(
              child: AppButton(
                label: confirmLabel,
                variant: destructive
                    ? AppButtonVariant.destructive
                    : AppButtonVariant.primary,
                onPressed: () => Navigator.of(ctx).pop(true),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

/// Floating snackbar with optional UNDO action.
void showAppUndoSnackbar(
  BuildContext context, {
  required String message,
  String? undoLabel,
  VoidCallback? onUndo,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        action: onUndo == null
            ? null
            : SnackBarAction(
                label: undoLabel ?? AppLocalizations.of(context)?.undo ?? 'UNDO',
                textColor: AppDesignColors.mintAccent,
                onPressed: onUndo,
              ),
      ),
    );
}

/// Shimmering/calm skeleton placeholder block respecting OS reduce-motion.
class AppSkeletonBox extends StatefulWidget {
  const AppSkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 8,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  State<AppSkeletonBox> createState() => _AppSkeletonBoxState();
}

class _AppSkeletonBoxState extends State<AppSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppDesignMotion.reduceMotionOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = AppDesignMotion.reduceMotionOf(context);
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        final color = reduce
            ? AppDesignColors.surfaceWell
            : Color.lerp(
                AppDesignColors.surfaceWell,
                AppDesignColors.borderSubtle,
                _controller.value,
              )!;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}

/// 2-column skeleton grid for loading catalogs.
class AppProductGridSkeleton extends StatelessWidget {
  const AppProductGridSkeleton({super.key, this.itemCount = 4});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    final textScale =
        (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 2.0);
    final extent = AppProductGridCard.gridExtent(
      imageSize: 96,
      textScale: textScale,
    );

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: itemCount,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: AppDesignSpacing.md12,
        crossAxisSpacing: AppDesignSpacing.md12,
        mainAxisExtent: extent,
      ),
      itemBuilder: (_, __) => Container(
        padding: const EdgeInsets.all(AppDesignSpacing.sm),
        decoration: BoxDecoration(
          color: AppDesignColors.surfaceCard,
          borderRadius: AppDesignRadii.cardRadius,
          border: AppDesignElevation.cardBorder,
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: AppSkeletonBox(width: 96, height: 96, radius: 12)),
            SizedBox(height: 10),
            AppSkeletonBox(height: 14, radius: 6),
            SizedBox(height: 6),
            AppSkeletonBox(width: 72, height: 12, radius: 6),
            Spacer(),
            AppSkeletonBox(width: 64, height: 16, radius: 6),
          ],
        ),
      ),
    );
  }
}

/// Empty state: custom SVG illustration, ONE sentence, ONE primary action.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    super.key,
    required this.illustration,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final AppIllustrations illustration;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppDesignSpacing.lg),
      decoration: BoxDecoration(
        color: AppDesignColors.surfaceCard,
        borderRadius: AppDesignRadii.cardRadius,
        border: AppDesignElevation.cardBorder,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppEmptyIllustration(illustration),
          const SizedBox(height: AppDesignSpacing.md),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppDesignTypography.labelLg,
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppDesignSpacing.md),
            AppButton(
              label: actionLabel!,
              expand: true,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}

/// Friendly error card with single retry CTA.
class AppErrorState extends StatelessWidget {
  const AppErrorState({
    super.key,
    required this.message,
    this.subtitle,
    this.retryLabel,
    this.onRetry,
  });

  final String message;
  final String? subtitle;
  final String? retryLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppDesignSpacing.lg),
      decoration: BoxDecoration(
        color: AppDesignColors.surfaceCard,
        borderRadius: AppDesignRadii.cardRadius,
        border: AppDesignElevation.cardBorder,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              color: AppDesignColors.udhaarTint,
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: AppIcon(
                AppIcons.error,
                size: 26,
                color: AppDesignColors.udhaar,
                duotoneColor: AppDesignColors.udhaarTint,
              ),
            ),
          ),
          const SizedBox(height: AppDesignSpacing.md),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppDesignTypography.labelLg,
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: AppDesignTypography.bodySm,
            ),
          ],
          if (onRetry != null) ...[
            const SizedBox(height: AppDesignSpacing.md),
            AppButton(
              label: retryLabel ??
                  AppLocalizations.of(context)?.tryAgain ??
                  'Try Again',
              expand: true,
              onPressed: onRetry,
            ),
          ],
        ],
      ),
    );
  }
}
