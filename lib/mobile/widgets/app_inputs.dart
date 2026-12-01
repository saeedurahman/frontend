import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/core/utils/currency_label.dart';
import 'package:frantend/mobile/widgets/app_chips.dart';
import 'package:frantend/mobile/widgets/app_icon.dart';
import 'package:frantend/mobile/widgets/app_navigation.dart';

/// Standard 52dp mobile text field following Pak Khata border & focus rules.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    this.controller,
    this.label,
    this.hint,
    this.errorText,
    this.prefixIcon,
    this.suffix,
    this.keyboardType,
    this.obscureText = false,
    this.onChanged,
    this.readOnly = false,
    this.onTap,
  });

  final TextEditingController? controller;
  final String? label;
  final String? hint;
  final String? errorText;
  final AppIcons? prefixIcon;
  final Widget? suffix;
  final TextInputType? keyboardType;
  final bool obscureText;
  final ValueChanged<String>? onChanged;
  final bool readOnly;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Text(label!, style: AppDesignTypography.labelMd),
          const SizedBox(height: 6),
        ],
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppDesignSpacing.standardInputHeight,
          ),
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            obscureText: obscureText,
            onChanged: onChanged,
            readOnly: readOnly,
            onTap: onTap,
            style: AppDesignTypography.bodyLg,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: AppDesignTypography.bodyMd.copyWith(
                color: AppDesignColors.textTertiary,
              ),
              errorText: errorText,
              filled: true,
              fillColor: AppDesignColors.surfaceCard,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
              prefixIcon: prefixIcon == null
                  ? null
                  : Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: 14,
                        end: 10,
                      ),
                      child: AppIcon(
                        prefixIcon!,
                        size: 20,
                        color: AppDesignColors.textSecondary,
                      ),
                    ),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 44,
                minHeight: 44,
              ),
              suffixIcon: suffix,
              border: OutlineInputBorder(
                borderRadius: AppDesignRadii.inputRadius,
                borderSide: const BorderSide(
                  color: AppDesignColors.borderSubtle,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: AppDesignRadii.inputRadius,
                borderSide: const BorderSide(
                  color: AppDesignColors.borderSubtle,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: AppDesignRadii.inputRadius,
                borderSide: const BorderSide(
                  color: AppDesignColors.primary,
                  width: 2,
                ),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: AppDesignRadii.inputRadius,
                borderSide: const BorderSide(color: AppDesignColors.udhaar),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Currency entry well with fixed `currencyLabel` prefix, tabular digits, and optional quick chips.
class AppCurrencyField extends StatelessWidget {
  const AppCurrencyField({
    super.key,
    required this.valueText,
    this.label,
    this.focused = true,
    this.quickAmounts = const [100, 500, 1000, 5000],
    this.onQuickAmountTap,
    this.onTap,
  });

  final String valueText;
  final String? label;
  final bool focused;
  final List<int> quickAmounts;
  final ValueChanged<int>? onQuickAmountTap;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Text(label!, style: AppDesignTypography.labelMd),
          const SizedBox(height: 6),
        ],
        InkWell(
          onTap: onTap,
          borderRadius: AppDesignRadii.inputRadius,
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppDesignColors.surfaceCard,
              borderRadius: AppDesignRadii.inputRadius,
              border: Border.all(
                color: focused
                    ? AppDesignColors.primary
                    : AppDesignColors.borderSubtle,
                width: focused ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                Text(
                  currencyLabel,
                  style: AppDesignTypography.titleMd.copyWith(
                    color: AppDesignColors.textSecondary,
                  ),
                ),
                const SizedBox(width: AppDesignSpacing.sm),
                Expanded(
                  child: Text(
                    valueText,
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppDesignTypography.currencyHero,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (quickAmounts.isNotEmpty && onQuickAmountTap != null) ...[
          const SizedBox(height: AppDesignSpacing.sm),
          AppHorizontalFade(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsetsDirectional.only(end: 16),
              child: Row(
                children: [
                  for (var i = 0; i < quickAmounts.length; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    AppQuickChip(
                      label:
                          '+${formatMoneyNumber(quickAmounts[i], hideZeroDecimals: true)}',
                      onTap: () => onQuickAmountTap!(quickAmounts[i]),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Product search field with embedded camera barcode button and target-mode view toggle.
class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    required this.hint,
    this.controller,
    this.onChanged,
    this.onBarcodeTap,
    this.isGridMode = true,
    this.onToggleViewMode,
  });

  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onBarcodeTap;
  final bool isGridMode;
  final VoidCallback? onToggleViewMode;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            constraints: const BoxConstraints(
              minHeight: AppDesignSpacing.minTouchTarget,
            ),
            padding: const EdgeInsetsDirectional.only(start: 12, end: 6),
            decoration: BoxDecoration(
              color: AppDesignColors.surfaceCard,
              borderRadius: AppDesignRadii.inputRadius,
              border: Border.all(color: AppDesignColors.borderSubtle),
            ),
            child: Row(
              children: [
                const AppIcon(
                  AppIcons.search,
                  size: 18,
                  color: AppDesignColors.textSecondary,
                ),
                const SizedBox(width: AppDesignSpacing.sm),
                Expanded(
                  child: TextField(
                    controller: controller,
                    onChanged: onChanged,
                    style: AppDesignTypography.bodyMd,
                    decoration: InputDecoration(
                      hintText: hint,
                      hintStyle: AppDesignTypography.bodyMd.copyWith(
                        color: AppDesignColors.textTertiary,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                if (onBarcodeTap != null)
                  Tooltip(
                    message: 'Scan barcode',
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onBarcodeTap?.call();
                      },
                      borderRadius: BorderRadius.circular(9),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppDesignColors.surfaceWell,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: const Center(
                          child: AppIcon(
                            AppIcons.posBarcode,
                            size: 18,
                            color: AppDesignColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (onToggleViewMode != null) ...[
          const SizedBox(width: AppDesignSpacing.sm),
          // Toggle shows the icon of the mode you will switch to.
          Tooltip(
            message: isGridMode ? 'Switch to list' : 'Switch to grid',
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                onToggleViewMode?.call();
              },
              borderRadius: AppDesignRadii.inputRadius,
              child: Container(
                width: AppDesignSpacing.minTouchTarget,
                height: AppDesignSpacing.minTouchTarget,
                decoration: BoxDecoration(
                  color: AppDesignColors.surfaceCard,
                  borderRadius: AppDesignRadii.inputRadius,
                  border: Border.all(color: AppDesignColors.borderSubtle),
                ),
                child: Center(
                  child: AppIcon(
                    isGridMode ? AppIcons.posList : AppIcons.posGrid,
                    size: 20,
                    color: AppDesignColors.textPrimary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Inline quantity stepper with >= 48dp touch targets.
class AppQuantityStepper extends StatelessWidget {
  const AppQuantityStepper({
    super.key,
    required this.quantityText,
    required this.onDecrement,
    required this.onIncrement,
  });

  final String quantityText;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(
        minHeight: AppDesignSpacing.minTouchTarget,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: AppDesignColors.surfaceWell,
        borderRadius: AppDesignRadii.inputRadius,
        border: Border.all(color: AppDesignColors.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepTap(
            icon: AppIcons.minus,
            label: 'Decrease quantity',
            onTap: onDecrement,
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 28),
            child: Text(
              quantityText,
              textAlign: TextAlign.center,
              style: AppDesignTypography.labelLg.tnum,
            ),
          ),
          _StepTap(
            icon: AppIcons.plus,
            label: 'Increase quantity',
            onTap: onIncrement,
          ),
        ],
      ),
    );
  }
}

class _StepTap extends StatelessWidget {
  const _StepTap({
    required this.icon,
    required this.label,
    this.onTap,
  });

  final AppIcons icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap?.call();
              },
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 40,
          height: 44,
          child: Center(
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppDesignColors.surfaceCard,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppDesignColors.borderSubtle),
              ),
              child: Center(
                child: AppIcon(
                  icon,
                  size: 16,
                  color: AppDesignColors.primary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
