import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/tax/tax_settings.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/pos/domain/utils/pricing_engine.dart';
import 'package:frantend/mobile/widgets/app_buttons.dart';
import 'package:frantend/mobile/widgets/app_cards.dart';
import 'package:frantend/mobile/widgets/app_chips.dart';
import 'package:frantend/mobile/widgets/app_icon.dart';
import 'package:frantend/shared/utils/quantity_expression.dart';

/// Backend-aligned aging breakdown bar:
/// `0-30` green, `31-60` amber, `61-90` orange, `90+` red (Condition #3).
class AppAgingBar extends StatelessWidget {
  const AppAgingBar({
    super.key,
    required this.days0to30,
    required this.days31to60,
    required this.days61to90,
    required this.days90Plus,
  });

  final double days0to30;
  final double days31to60;
  final double days61to90;
  final double days90Plus;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final total = days0to30 + days31to60 + days61to90 + days90Plus;
    final segments = [
      (
        label: l10n?.aging0to30 ?? '0-30',
        value: days0to30,
        color: AppDesignColors.jama,
      ),
      (
        label: l10n?.aging31to60 ?? '31-60',
        value: days31to60,
        color: AppDesignColors.warning,
      ),
      (
        label: l10n?.aging61to90 ?? '61-90',
        value: days61to90,
        color: AppDesignColors.aging61to90,
      ),
      (
        label: l10n?.aging90Plus ?? '90+',
        value: days90Plus,
        color: AppDesignColors.udhaar,
      ),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        ClipRRect(
          borderRadius: AppDesignRadii.pillRadius,
          child: SizedBox(
            height: 10,
            child: total <= 0
                ? Container(color: AppDesignColors.surfaceWell)
                : Row(
                    children: [
                      for (final seg in segments)
                        if (seg.value > 0)
                          Expanded(
                            flex: (seg.value * 100).round().clamp(1, 100000),
                            child: Container(
                              margin: const EdgeInsetsDirectional.only(end: 2),
                              color: seg.color,
                            ),
                          ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: AppDesignSpacing.sm),
        Row(
          children: [
            for (var i = 0; i < segments.length; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppDesignColors.surfaceWell,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: segments[i].color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          segments[i].label,
                          maxLines: 1,
                          style: AppDesignTypography.labelSm
                              .copyWith(
                                color: i == 3
                                    ? AppDesignColors.udhaar
                                    : AppDesignColors.textSecondary,
                              )
                              .tnum,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Text(
          l10n?.daysLabel ?? 'days',
          style: AppDesignTypography.bodySm,
        ),
      ],
    );
  }
}

/// 4x4 quantity calculator keypad with digits `0-9`, `.`, `×`, `+`, `-`, `C`, and backspace.
class AppCalculatorKeypad extends StatelessWidget {
  const AppCalculatorKeypad({
    super.key,
    required this.onInput,
    required this.onBackspace,
    required this.onClear,
  });

  final ValueChanged<String> onInput;
  final VoidCallback onBackspace;
  final VoidCallback onClear;

  static const _rows = [
    ['7', '8', '9', '×'],
    ['4', '5', '6', '+'],
    ['1', '2', '3', '-'],
    ['.', '0', 'C', '⌫'],
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var r = 0; r < _rows.length; r++) ...[
          if (r > 0) const SizedBox(height: AppDesignSpacing.sm),
          Row(
            children: [
              for (var c = 0; c < _rows[r].length; c++) ...[
                if (c > 0) const SizedBox(width: AppDesignSpacing.sm),
                Expanded(child: _buildKey(_rows[r][c])),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildKey(String token) {
    final isOp = token == '×' ||
        token == '+' ||
        token == '-' ||
        token == 'C' ||
        token == '⌫';

    return Semantics(
      button: true,
      label: token == '⌫' ? 'Backspace' : token,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          if (token == '⌫') {
            onBackspace();
          } else if (token == 'C') {
            onClear();
          } else {
            onInput(token);
          }
        },
        borderRadius: AppDesignRadii.inputRadius,
        child: Container(
          height: 50,
          decoration: BoxDecoration(
            color: isOp
                ? AppDesignColors.surfaceCard
                : AppDesignColors.surfaceWell,
            borderRadius: AppDesignRadii.inputRadius,
            border: Border.all(color: AppDesignColors.borderSubtle),
          ),
          child: Center(
            child: token == '⌫'
                ? const AppIcon(
                    AppIcons.backspace,
                    size: 20,
                    color: AppDesignColors.primary,
                  )
                : Text(
                    token == '-' ? '−' : token,
                    style: AppDesignTypography.headlineSm
                        .copyWith(
                          color: isOp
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

/// Quantity calculator bottom sheet body (Condition #4):
/// - Product image, name, unit price, available stock
/// - Card: small "Quantity" label above, hero quantity number, smaller
///   expression (`"2 × 3 = 6"`) below, then tax line and live total
/// - Quick chips `1, 2, 3, 5, 10` highlighted ONLY when quantity == chip
/// - Keypad with `× + -` and backspace + big `52dp` "Add to cart" button
class AppQuantityCalculatorSheet extends StatefulWidget {
  const AppQuantityCalculatorSheet({
    super.key,
    required this.productName,
    required this.unitPrice,
    required this.stockText,
    this.productId,
    this.category,
    this.glyph,
    this.unitLabel,
    this.imageProvider,
    this.imageUrl,
    this.initialExpression = '1',
    this.taxRatePercent = 0,
    this.taxLabel,
    this.taxInclusive,
    this.allowDecimal = false,
    this.onConfirm,
    this.onClose,
  });

  final String productName;
  final Decimal unitPrice;
  final String stockText;
  final String? productId;
  final String? category;
  final AppProductGlyph? glyph;
  final String? unitLabel;
  final ImageProvider? imageProvider;
  final String? imageUrl;
  final String initialExpression;
  final double taxRatePercent;
  final String? taxLabel;
  final bool? taxInclusive;
  final bool allowDecimal;
  final ValueChanged<Decimal>? onConfirm;
  final VoidCallback? onClose;

  @override
  State<AppQuantityCalculatorSheet> createState() =>
      _AppQuantityCalculatorSheetState();
}

class _AppQuantityCalculatorSheetState
    extends State<AppQuantityCalculatorSheet> {
  late String _expr = widget.initialExpression;
  static const _quickChips = [1, 2, 3, 5, 10];

  QuantityCheck get _check =>
      QuantityRules.parse(_expr, allowDecimal: widget.allowDecimal);

  void _append(String token) {
    setState(() {
      if (_expr == '1' && !QuantityExpression.isOperator(token) && token != '.') {
        _expr = token;
        return;
      }
      if (QuantityExpression.isOperator(token) &&
          _expr.isNotEmpty &&
          QuantityExpression.isOperator(_expr[_expr.length - 1])) {
        _expr = _expr.substring(0, _expr.length - 1) + token;
        return;
      }
      _expr += token;
    });
  }

  void _backspace() {
    setState(() {
      if (_expr.length <= 1) {
        _expr = '1';
      } else {
        _expr = _expr.substring(0, _expr.length - 1);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final check = _check;
    final qty = check.quantity;
    final qtyDisplay = qty?.toString() ?? '—';

    final formattedUnit = formatPKR(widget.unitPrice, hideZeroDecimals: false);
    final unitText = widget.unitLabel == null || widget.unitLabel!.isEmpty
        ? formattedUnit
        : '$formattedUnit / ${widget.unitLabel}';

    final settings = TaxSettingsHolder.current;
    final inclusive = widget.taxInclusive ?? settings.inclusive;
    final rateDecimal = Decimal.tryParse('${widget.taxRatePercent}') ?? Decimal.zero;
    final lineAmounts = qty == null
        ? null
        : PricingEngine.calculateLineTotal(
            qty: qty,
            unitPrice: widget.unitPrice,
            discountPct: Decimal.zero,
            discountAmount: Decimal.zero,
            taxRate: rateDecimal,
            inclusive: inclusive,
          );
    final saleAmounts = lineAmounts == null
        ? SaleAmounts.zero
        : PricingEngine.totalsOf(
            [lineAmounts],
            roundingMode: settings.roundingMode,
          );
    final taxAmount = saleAmounts.totalTax;
    final grandTotal = saleAmounts.totalAmount;
    final taxTitle = (widget.taxLabel != null && widget.taxLabel!.trim().isNotEmpty)
        ? widget.taxLabel!.trim()
        : 'Tax';

    final hasExpression =
        QuantityExpression.normalize(_expr) != qtyDisplay && qty != null;

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppDesignSpacing.md,
        AppDesignSpacing.md12,
        AppDesignSpacing.md,
        AppDesignSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AppDesignColors.surfaceCard,
        borderRadius: AppDesignRadii.sheetTopRadius,
      ),
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: AppDesignColors.borderSubtle,
              borderRadius: AppDesignRadii.pillRadius,
            ),
          ),
          const SizedBox(height: AppDesignSpacing.md12),
          Row(
            children: [
              AppProductThumbnail(
                name: widget.productName,
                productId: widget.productId,
                category: widget.category,
                glyph: widget.glyph,
                imageProvider: widget.imageProvider,
                imageUrl: widget.imageUrl,
                size: 56,
                radius: 12,
              ),
              const SizedBox(width: AppDesignSpacing.md12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.productName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppDesignTypography.titleMd,
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 8,
                      children: [
                        Text(
                          unitText,
                          style: AppDesignTypography.labelMd.tnum,
                        ),
                        Text(
                          '• ${widget.stockText}',
                          style: AppDesignTypography.bodySm.tnum,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              AppIconCircleButton(
                icon: AppIcons.close,
                semanticLabel: 'Close',
                backgroundColor: AppDesignColors.surfaceWell,
                borderColor: null,
                iconColor: AppDesignColors.textSecondary,
                onPressed: widget.onClose ?? () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
          const SizedBox(height: AppDesignSpacing.md12),
          // Quantity & Live Total Card (Condition #4 exact hierarchy)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppDesignColors.canvas,
              borderRadius: AppDesignRadii.inputRadius,
              border: Border.all(color: AppDesignColors.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n?.quantityLabel ?? 'Quantity',
                  style: AppDesignTypography.labelSm,
                ),
                const SizedBox(height: 2),
                Text(
                  qtyDisplay,
                  style: AppDesignTypography.currencyHero,
                ),
                if (hasExpression) ...[
                  const SizedBox(height: 2),
                  Text(
                    '${QuantityExpression.normalize(_expr)} = $qtyDisplay',
                    style: AppDesignTypography.bodySm.tnum,
                  ),
                ],
                if (!check.isOk && check.message != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    check.message!,
                    style: AppDesignTypography.labelSm.copyWith(
                      color: AppDesignColors.udhaar,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                const Divider(),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$taxTitle (${widget.taxRatePercent.toStringAsFixed(0)}%): ${formatPKR(taxAmount, hideZeroDecimals: false)}',
                        style: AppDesignTypography.bodySm.tnum,
                      ),
                    ),
                    Text(
                      formatPKR(grandTotal, hideZeroDecimals: false),
                      style: AppDesignTypography.headlineSm
                          .copyWith(color: AppDesignColors.primary)
                          .tnum,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDesignSpacing.md12),
          Row(
            children: [
              for (var i = 0; i < _quickChips.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: AppQuickChip(
                    label: '${_quickChips[i]}',
                    // Highlight ONLY when resolved quantity == chip (Condition #4).
                    selected: qty == Decimal.fromInt(_quickChips[i]),
                    onTap: () => setState(() => _expr = '${_quickChips[i]}'),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppDesignSpacing.md12),
          AppCalculatorKeypad(
            onInput: _append,
            onBackspace: _backspace,
            onClear: () => setState(() => _expr = '1'),
          ),
          const SizedBox(height: AppDesignSpacing.md12),
          AppButton(
            label:
                '${l10n?.addToCart ?? 'Add to cart'} · ${formatPKR(grandTotal, hideZeroDecimals: false)}',
            expand: true,
            onPressed: check.isOk && widget.onConfirm != null
                ? () => widget.onConfirm!(qty!)
                : null,
          ),
        ],
        ), // Column
      ), // SingleChildScrollView
    ); // Container
  }
}
