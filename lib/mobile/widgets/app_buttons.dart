import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/mobile/widgets/app_icon.dart';

enum AppButtonVariant {
  primary,
  secondary,
  ghost,
  destructive,
  jama,
  udhaar,
}

/// Tactile mobile button with >= 48dp touch height, 0.97 press scale, and haptics.
class AppButton extends StatefulWidget {
  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.leadingIcon,
    this.trailingIcon,
    this.expand = false,
    this.loading = false,
    this.height,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppIcons? leadingIcon;
  final AppIcons? trailingIcon;
  final bool expand;
  final bool loading;
  final double? height;

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.loading;
    final minHeight = widget.height ??
        (widget.variant == AppButtonVariant.primary
            ? AppDesignSpacing.primaryButtonHeight
            : AppDesignSpacing.minTouchTarget);

    final (bg, fg, border) = switch (widget.variant) {
      AppButtonVariant.primary => (
          AppDesignColors.primary,
          AppDesignColors.onPrimary,
          null,
        ),
      AppButtonVariant.secondary => (
          AppDesignColors.surfaceWell,
          AppDesignColors.textPrimary,
          Border.all(color: AppDesignColors.borderSubtle),
        ),
      AppButtonVariant.ghost => (
          Colors.transparent,
          AppDesignColors.primary,
          null,
        ),
      AppButtonVariant.destructive || AppButtonVariant.udhaar => (
          AppDesignColors.udhaar,
          AppDesignColors.onPrimary,
          null,
        ),
      AppButtonVariant.jama => (
          AppDesignColors.jama,
          AppDesignColors.onPrimary,
          null,
        ),
    };

    final child = AnimatedScale(
      scale: _pressed && enabled ? AppDesignMotion.pressScale : 1.0,
      duration: AppDesignMotion.durationOf(context, AppDesignMotion.fast),
      curve: AppDesignMotion.easeOut,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.48,
        child: Container(
          constraints: BoxConstraints(
            minHeight: minHeight,
            minWidth: AppDesignSpacing.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppDesignSpacing.md,
            vertical: AppDesignSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: AppDesignRadii.buttonRadius,
            border: border,
          ),
          child: Row(
            mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.loading) ...[
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: fg,
                  ),
                ),
                const SizedBox(width: AppDesignSpacing.sm),
              ] else if (widget.leadingIcon != null) ...[
                AppIcon(widget.leadingIcon!, size: 18, color: fg),
                const SizedBox(width: AppDesignSpacing.sm),
              ],
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: AppDesignTypography.labelLg.copyWith(color: fg),
                  ),
                ),
              ),
              if (widget.trailingIcon != null) ...[
                const SizedBox(width: AppDesignSpacing.sm),
                AppIcon(widget.trailingIcon!, size: 18, color: fg),
              ],
            ],
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: enabled
            ? () {
                HapticFeedback.lightImpact();
                widget.onPressed?.call();
              }
            : null,
        child: child,
      ),
    );
  }
}

/// Circular icon button guaranteeing a >= 48x48 touch target while keeping a compact visual circle.
class AppIconCircleButton extends StatelessWidget {
  const AppIconCircleButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    this.onPressed,
    this.visualSize = 36,
    this.hitWidth = AppDesignSpacing.minTouchTarget,
    this.iconSize = 18,
    this.backgroundColor = AppDesignColors.canvas,
    this.iconColor = AppDesignColors.primary,
    this.borderColor = AppDesignColors.borderSubtle,
    this.showBadgeDot = false,
    this.badgeCount = 0,
  });

  final AppIcons icon;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final double visualSize;
  final double hitWidth;
  final double iconSize;
  final Color backgroundColor;
  final Color iconColor;
  final Color? borderColor;
  final bool showBadgeDot;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final badgeLabel = badgeCount > 99 ? '99+' : '$badgeCount';
    return Semantics(
      button: true,
      label: badgeCount > 0 ? '$semanticLabel ($badgeCount)' : semanticLabel,
      child: Tooltip(
        message: semanticLabel,
        child: InkWell(
          onTap: onPressed == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onPressed?.call();
                },
          borderRadius: AppDesignRadii.pillRadius,
          child: SizedBox(
            width: hitWidth,
            height: AppDesignSpacing.minTouchTarget,
            child: Center(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: visualSize,
                    height: visualSize,
                    decoration: BoxDecoration(
                      color: backgroundColor,
                      shape: BoxShape.circle,
                      border: borderColor == null
                          ? null
                          : Border.all(color: borderColor!),
                    ),
                    child: Center(
                      child: AppIcon(icon, size: iconSize, color: iconColor),
                    ),
                  ),
                  if (badgeCount > 0)
                    Positioned.directional(
                      textDirection: Directionality.of(context),
                      end: -4,
                      top: -4,
                      child: Container(
                        constraints: const BoxConstraints(
                          minWidth: 18,
                          minHeight: 18,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: AppDesignColors.udhaar,
                          borderRadius: AppDesignRadii.pillRadius,
                          border: Border.all(
                            color: AppDesignColors.canvas,
                            width: 1.5,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            badgeLabel,
                            style: AppDesignTypography.labelSm
                                .copyWith(
                                  color: AppDesignColors.onPrimary,
                                  height: 1.0,
                                )
                                .tnum,
                          ),
                        ),
                      ),
                    )
                  else if (showBadgeDot)
                    Positioned.directional(
                      textDirection: Directionality.of(context),
                      end: 2,
                      top: 2,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: AppDesignColors.udhaar,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppDesignColors.canvas,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
