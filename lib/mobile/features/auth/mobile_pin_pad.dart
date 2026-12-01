import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Animated PIN entry indicator dots (tabular width, primary active fill).
class MobilePinDots extends StatelessWidget {
  const MobilePinDots({
    super.key,
    required this.length,
    this.maxLength = 6,
    this.hasError = false,
  });

  final int length;
  final int maxLength;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    final activeColor =
        hasError ? AppDesignColors.udhaar : AppDesignColors.primary;
    return Semantics(
      label: '$length of $maxLength digits entered',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < maxLength; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            AnimatedContainer(
              duration: AppDesignMotion.durationOf(
                context,
                AppDesignMotion.fast,
              ),
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: i < length ? activeColor : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(
                  width: 2,
                  color: i < length ? activeColor : AppDesignColors.borderSubtle,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Shared 3x4 numeric keypad styled per `login_pin_offline_390x844.png` and
/// `idle_lock_390x844.png`.
class MobileNumericPinPad extends StatelessWidget {
  const MobileNumericPinPad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    required this.onClear,
    this.enabled = true,
    this.clearLabel = 'Clear',
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onClear;
  final bool enabled;
  final String clearLabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ]) ...[
          Row(
            children: [
              for (var i = 0; i < row.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: _PinKey(
                    label: row[i],
                    onTap: enabled ? () => onDigit(row[i]) : null,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
        ],
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: enabled
                    ? () {
                        HapticFeedback.selectionClick();
                        onClear();
                      }
                    : null,
                borderRadius: AppDesignRadii.buttonRadius,
                child: SizedBox(
                  height: 54,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        clearLabel,
                        style: AppDesignTypography.labelMd.copyWith(
                          color: AppDesignColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PinKey(
                label: '0',
                onTap: enabled ? () => onDigit('0') : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Material(
                color: AppDesignColors.surfaceWell,
                borderRadius: AppDesignRadii.buttonRadius,
                child: InkWell(
                  onTap: enabled
                      ? () {
                          HapticFeedback.lightImpact();
                          onBackspace();
                        }
                      : null,
                  borderRadius: AppDesignRadii.buttonRadius,
                  child: Container(
                    height: 54,
                    decoration: BoxDecoration(
                      borderRadius: AppDesignRadii.buttonRadius,
                      border: Border.all(color: AppDesignColors.borderSubtle),
                    ),
                    child: const Center(
                      child: AppIcon(
                        AppIcons.backspace,
                        size: 20,
                        semanticLabel: 'Backspace',
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PinKey extends StatelessWidget {
  const _PinKey({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppDesignColors.surfaceCard,
      borderRadius: AppDesignRadii.buttonRadius,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        borderRadius: AppDesignRadii.buttonRadius,
        child: Container(
          height: 54,
          decoration: BoxDecoration(
            borderRadius: AppDesignRadii.buttonRadius,
            border: Border.all(color: AppDesignColors.borderSubtle),
          ),
          child: Center(
            child: Text(
              label,
              style: AppDesignTypography.headlineSm.tnum,
            ),
          ),
        ),
      ),
    );
  }
}
