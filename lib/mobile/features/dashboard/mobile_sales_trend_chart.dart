import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/dashboard/data/models/sales_trend_model.dart';

/// Clean, minimal custom-drawn sales trend chart using Pak Khata design tokens.
class MobileSalesTrendChart extends StatelessWidget {
  const MobileSalesTrendChart({
    super.key,
    required this.points,
    this.showProfit = false,
  });

  final List<SalesTrendPointModel> points;
  final bool showProfit;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return Container(
        height: 156,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppDesignColors.canvas,
          borderRadius: BorderRadius.circular(AppDesignRadii.input),
        ),
        child: Text(
          'No sales trend data for this period',
          style: AppDesignTypography.bodySm.copyWith(
            color: AppDesignColors.textSecondary,
          ),
        ),
      );
    }

    final maxVal = points.fold<double>(0, (prev, p) {
      final candidate = showProfit ? math.max(p.revenue, p.profit) : p.revenue;
      return math.max(prev, candidate);
    });
    final yMax = maxVal <= 0 ? 100.0 : maxVal * 1.15;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showProfit) ...[
          const Row(
            children: [
              _LegendDot(
                color: AppDesignColors.primary,
                label: 'Sales',
              ),
              SizedBox(width: AppDesignSpacing.md),
              _LegendDot(
                color: AppDesignColors.info,
                label: 'Profit',
              ),
            ],
          ),
          const SizedBox(height: AppDesignSpacing.sm),
        ],
        SizedBox(
          height: 168,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 48,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _compactAxis(yMax),
                      style: AppDesignTypography.labelSm.tnum.copyWith(
                        color: AppDesignColors.textSecondary,
                      ),
                    ),
                    Text(
                      _compactAxis(yMax / 2),
                      style: AppDesignTypography.labelSm.tnum.copyWith(
                        color: AppDesignColors.textSecondary,
                      ),
                    ),
                    Text(
                      '0',
                      style: AppDesignTypography.labelSm.tnum.copyWith(
                        color: AppDesignColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppDesignSpacing.sm),
              Expanded(
                child: CustomPaint(
                  painter: _SalesTrendPainter(
                    points: points,
                    yMax: yMax,
                    showProfit: showProfit,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppDesignSpacing.xs),
        Padding(
          padding: const EdgeInsets.only(left: 56),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: _xLabels(points)
                .map(
                  (label) => Text(
                    label,
                    style: AppDesignTypography.labelSm.copyWith(
                      color: AppDesignColors.textSecondary,
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      ],
    );
  }

  String _compactAxis(double value) {
    if (value >= 100000) {
      return '${(value / 100000).toStringAsFixed(1)}L';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(0)}k';
    }
    return formatPKR(value, hideZeroDecimals: true).replaceAll('Rs. ', '');
  }

  List<String> _xLabels(List<SalesTrendPointModel> items) {
    if (items.length <= 3) {
      return items.map((e) => _shortLabel(e.label)).toList();
    }
    final mid = items.length ~/ 2;
    return [
      _shortLabel(items.first.label),
      _shortLabel(items[mid].label),
      _shortLabel(items.last.label),
    ];
  }

  String _shortLabel(String raw) {
    final dt = DateTime.tryParse(raw);
    if (dt != null) {
      const months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      return '${dt.day} ${months[dt.month - 1]}';
    }
    return raw.length > 8 ? raw.substring(0, 8) : raw;
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: AppDesignSpacing.xs),
        Text(
          label,
          style: AppDesignTypography.labelSm.copyWith(
            color: AppDesignColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _SalesTrendPainter extends CustomPainter {
  const _SalesTrendPainter({
    required this.points,
    required this.yMax,
    required this.showProfit,
  });

  final List<SalesTrendPointModel> points;
  final double yMax;
  final bool showProfit;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = AppDesignColors.borderSubtle
      ..strokeWidth = 1;

    for (final ratio in [0.0, 0.5, 1.0]) {
      final y = size.height * ratio;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final revOffsets = _offsets((p) => p.revenue, size);
    if (revOffsets.length == 1) {
      final dotPaint = Paint()..color = AppDesignColors.primary;
      canvas.drawCircle(revOffsets.first, 4, dotPaint);
      return;
    }

    final linePath = Path()..moveTo(revOffsets.first.dx, revOffsets.first.dy);
    for (var i = 1; i < revOffsets.length; i++) {
      final prev = revOffsets[i - 1];
      final curr = revOffsets[i];
      final midX = (prev.dx + curr.dx) / 2;
      linePath.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
    }

    final fillPath = Path.from(linePath)
      ..lineTo(revOffsets.last.dx, size.height)
      ..lineTo(revOffsets.first.dx, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AppDesignColors.primary.withValues(alpha: 0.16),
          AppDesignColors.primary.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    final linePaint = Paint()
      ..color = AppDesignColors.primary
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(linePath, linePaint);

    if (showProfit) {
      final profitOffsets = _offsets((p) => p.profit, size);
      final profitPath = Path()
        ..moveTo(profitOffsets.first.dx, profitOffsets.first.dy);
      for (var i = 1; i < profitOffsets.length; i++) {
        final prev = profitOffsets[i - 1];
        final curr = profitOffsets[i];
        final midX = (prev.dx + curr.dx) / 2;
        profitPath.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
      }
      final profitPaint = Paint()
        ..color = AppDesignColors.info
        ..strokeWidth = 1.8
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(profitPath, profitPaint);
    }

    final dotFill = Paint()..color = AppDesignColors.surfaceCard;
    final dotStroke = Paint()
      ..color = AppDesignColors.primary
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (final pt in [revOffsets.first, revOffsets.last]) {
      canvas.drawCircle(pt, 3.5, dotFill);
      canvas.drawCircle(pt, 3.5, dotStroke);
    }
  }

  List<Offset> _offsets(
    double Function(SalesTrendPointModel) selector,
    Size size,
  ) {
    final count = points.length;
    return [
      for (var i = 0; i < count; i++)
        Offset(
          count == 1 ? size.width / 2 : (i / (count - 1)) * size.width,
          size.height -
              ((selector(points[i]).clamp(0, yMax) / yMax) * size.height),
        ),
    ];
  }

  @override
  bool shouldRepaint(covariant _SalesTrendPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.yMax != yMax ||
      oldDelegate.showProfit != showProfit;
}
