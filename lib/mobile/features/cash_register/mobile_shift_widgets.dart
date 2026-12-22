import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/core/utils/currency_label.dart';
import 'package:frantend/features/cash_register/data/models/shift_cash_movement.dart';
import 'package:frantend/features/cash_register/domain/shift_math.dart';
import 'package:frantend/features/cash_register/domain/shift_report.dart';
import 'package:frantend/features/cash_register/domain/shift_text.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Pieces shared by the cash register screens.
class ShiftScaffold extends StatelessWidget {
  const ShiftScaffold({
    super.key,
    required this.title,
    required this.body,
    this.action,
    this.bottom,
  });

  final String title;
  final Widget body;
  final Widget? action;

  /// The screen's one primary action, kept above the keyboard.
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppDesignSpacing.sm),
              child: Row(
                children: [
                  AppIconCircleButton(
                    icon: AppIcons.back,
                    semanticLabel: 'Back',
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: AppDesignSpacing.sm),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppDesignTypography.headlineSm,
                    ),
                  ),
                  ?action,
                ],
              ),
            ),
            Expanded(child: body),
            if (bottom != null)
              Container(
                color: AppDesignColors.surfaceCard,
                padding: const EdgeInsets.fromLTRB(
                  AppDesignSpacing.screenHorizontal,
                  AppDesignSpacing.md12,
                  AppDesignSpacing.screenHorizontal,
                  AppDesignSpacing.md12,
                ),
                child: bottom,
              ),
          ],
        ),
      ),
    );
  }
}

class ShiftCard extends StatelessWidget {
  const ShiftCard({super.key, this.title, required this.children});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppDesignSpacing.md12),
      padding: const EdgeInsets.all(AppDesignSpacing.md),
      decoration: BoxDecoration(
        color: AppDesignColors.surfaceCard,
        borderRadius: AppDesignRadii.cardRadius,
        border: AppDesignElevation.cardBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            Text(title!, style: AppDesignTypography.titleMd),
            const SizedBox(height: AppDesignSpacing.sm),
          ],
          ...children,
        ],
      ),
    );
  }
}

/// A big money figure with its label.
class ShiftBigNumber extends StatelessWidget {
  const ShiftBigNumber({
    super.key,
    required this.label,
    required this.amount,
    this.color = AppDesignColors.primary,
  });

  final String label;
  final Decimal amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppDesignTypography.labelMd.copyWith(
            color: AppDesignColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppDesignSpacing.xs),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            formatPKR(amount),
            style: AppDesignTypography.currencyDisplay.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

/// Label on the start side, tabular money on the end side.
class ShiftMoneyRow extends StatelessWidget {
  const ShiftMoneyRow({
    super.key,
    required this.label,
    required this.value,
    this.strong = false,
  });

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final style = strong
        ? AppDesignTypography.labelLg
        : AppDesignTypography.bodyMd;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppDesignSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: AppDesignSpacing.sm),
          ShiftAmountText(value, style: style.tnum),
        ],
      ),
    );
  }
}

/// End-aligned money that shrinks rather than overflow on a narrow phone.
class ShiftAmountText extends StatelessWidget {
  const ShiftAmountText(this.value, {super.key, required this.style});

  final String value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.45,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerEnd,
        child: Text(value, style: style),
      ),
    );
  }
}

/// Over (blue), short (red) or exact (green).
class ShiftDifferenceBadge extends StatelessWidget {
  const ShiftDifferenceBadge({super.key, required this.difference});

  final Decimal difference;

  static (Color, Color) colorsFor(Decimal difference) =>
      switch (ShiftMath.kindOf(difference)) {
        ShiftDifference.exact => (AppDesignColors.jama, AppDesignColors.jamaTint),
        ShiftDifference.over => (AppDesignColors.info, AppDesignColors.infoTint),
        ShiftDifference.short =>
          (AppDesignColors.udhaar, AppDesignColors.udhaarTint),
      };

  @override
  Widget build(BuildContext context) {
    final (color, tint) = colorsFor(difference);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppDesignSpacing.md12),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: AppDesignRadii.inputRadius,
      ),
      child: Text(
        ShiftReport.differenceText(difference),
        textAlign: TextAlign.center,
        style: AppDesignTypography.titleMd.tnum.copyWith(color: color),
      ),
    );
  }
}

class ShiftNotice extends StatelessWidget {
  const ShiftNotice(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppDesignSpacing.md12),
      padding: const EdgeInsets.all(AppDesignSpacing.md12),
      decoration: BoxDecoration(
        color: AppDesignColors.warningTint,
        borderRadius: AppDesignRadii.inputRadius,
        border: Border.all(color: AppDesignColors.warningBorder),
      ),
      child: Text(message, style: AppDesignTypography.bodySm),
    );
  }
}

/// Money typed on the number keyboard.
class ShiftAmountField extends StatelessWidget {
  const ShiftAmountField({
    super.key,
    required this.label,
    required this.controller,
    this.help,
    this.errorText,
    this.onChanged,
    this.autofocus = false,
  });

  final String label;
  final TextEditingController controller;
  final String? help;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final bool autofocus;

  /// The typed amount; null when empty or not a number.
  static Decimal? read(TextEditingController controller) => Decimal.tryParse(
        controller.text.trim().replaceFirst(RegExp(r'\.$'), ''),
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: AppDesignTypography.labelMd),
        const SizedBox(height: AppDesignSpacing.xs),
        TextField(
          controller: controller,
          autofocus: autofocus,
          onChanged: onChanged,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d{0,9}(\.\d{0,2})?')),
          ],
          style: AppDesignTypography.currencyDisplay,
          decoration: InputDecoration(
            // An icon slot, not `prefixText`: that one is hidden while the
            // field is empty but keeps its space, leaving the 0 off to one
            // side.
            prefixIcon: Padding(
              padding: const EdgeInsets.only(
                left: AppDesignSpacing.md,
                right: AppDesignSpacing.sm,
              ),
              child: Text(
                currencyLabel,
                style: AppDesignTypography.currencyDisplay,
              ),
            ),
            prefixIconConstraints: const BoxConstraints(),
            hintText: '0',
            errorText: errorText,
            helperText: help,
            helperMaxLines: 2,
            errorMaxLines: 2,
            filled: true,
            fillColor: AppDesignColors.surfaceCard,
            border: OutlineInputBorder(
              borderRadius: AppDesignRadii.inputRadius,
            ),
          ),
        ),
      ],
    );
  }
}

class ShiftMovementTile extends StatelessWidget {
  const ShiftMovementTile({super.key, required this.movement});

  final ShiftCashMovement movement;

  @override
  Widget build(BuildContext context) {
    final into = movement.intoDrawer;
    final color = into ? AppDesignColors.jama : AppDesignColors.udhaar;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppDesignSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(
            into ? AppIcons.cashIn : AppIcons.cashOut,
            size: 18,
            color: color,
          ),
          const SizedBox(width: AppDesignSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ShiftReport.movementTitle(movement),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppDesignTypography.bodyMd,
                ),
                if (movement.time != null)
                  Text(
                    ShiftReport.when(movement.time),
                    style: AppDesignTypography.labelSm.copyWith(
                      color: AppDesignColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppDesignSpacing.sm),
          ShiftAmountText(
            '${into ? '+' : '−'} ${formatPKR(movement.amount)}',
            style: AppDesignTypography.labelMd.tnum.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

/// The movements card of the home screen and the summary.
class ShiftMovementsCard extends StatelessWidget {
  const ShiftMovementsCard({super.key, required this.movements});

  final List<ShiftCashMovement> movements;

  @override
  Widget build(BuildContext context) {
    return ShiftCard(
      title: ShiftText.movements,
      children: [
        if (movements.isEmpty)
          Text(
            ShiftText.noMovements,
            style: AppDesignTypography.bodySm.copyWith(
              color: AppDesignColors.textSecondary,
            ),
          )
        else
          for (final m in movements) ShiftMovementTile(movement: m),
      ],
    );
  }
}
