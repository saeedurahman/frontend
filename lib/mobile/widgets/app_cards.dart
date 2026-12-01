import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:frantend/core/constants/api_constants.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/mobile/widgets/app_buttons.dart';
import 'package:frantend/mobile/widgets/app_chips.dart';
import 'package:frantend/mobile/widgets/app_icon.dart';

/// Category glyph shown on fallback product tiles when no photo is available.
enum AppProductGlyph { strip, bottle, tube, box, generic, none }

/// Standard mobile card container (`#FFFFFF`, 16px radius, 1px `#E3E6E1` border).
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppDesignSpacing.md12),
    this.backgroundColor = AppDesignColors.surfaceCard,
    this.borderColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color backgroundColor;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: AppDesignRadii.cardRadius,
        border: borderColor == null
            ? AppDesignElevation.cardBorder
            : Border.all(color: borderColor!, width: 1.5),
        boxShadow: AppDesignElevation.level1,
      ),
      child: child,
    );

    if (onTap == null) return box;
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap?.call();
      },
      borderRadius: AppDesignRadii.cardRadius,
      child: box,
    );
  }
}

/// Restrained product thumbnail: renders real image if present; otherwise a
/// deterministic very light tint keyed by [productId] or [category] with a
/// custom category glyph (`~40px` at 96dp), or small initials when no glyph fits.
class AppProductThumbnail extends StatelessWidget {
  const AppProductThumbnail({
    super.key,
    required this.name,
    this.productId,
    this.category,
    this.glyph,
    this.imageProvider,
    this.imageUrl,
    this.size = 96,
    this.radius = 12,
  });

  final String name;
  final String? productId;
  final String? category;
  final AppProductGlyph? glyph;
  final ImageProvider? imageProvider;
  final String? imageUrl;
  final double size;
  final double radius;

  static String? resolveImageUrl(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmed.startsWith('/')) {
      final base = Uri.tryParse(ApiConstants.baseUrl);
      if (base != null && base.hasAuthority) {
        return '${base.scheme}://${base.authority}$trimmed';
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final seed = productId ?? category ?? name;
    final swatch = AppDesignColors.initialsSwatchFor(seed);
    final resolvedGlyph = glyph ?? _inferGlyph('$name ${category ?? ''}');
    final resolvedUrl = resolveImageUrl(imageUrl);
    final hasAnyImage = imageProvider != null || resolvedUrl != null;

    Widget fallback() => _FallbackTileBody(
      name: name,
      glyph: resolvedGlyph,
      color: swatch.fg,
      tileSize: size,
    );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: !hasAnyImage ? swatch.bg : AppDesignColors.surfaceWell,
        borderRadius: BorderRadius.circular(radius),
      ),
      clipBehavior: Clip.antiAlias,
      child: imageProvider != null
          ? Image(
              image: imageProvider!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => fallback(),
            )
          : resolvedUrl != null
          ? CachedNetworkImage(
              imageUrl: resolvedUrl,
              fit: BoxFit.cover,
              memCacheWidth: 240,
              memCacheHeight: 240,
              placeholder: (_, __) => fallback(),
              errorWidget: (_, __, ___) => fallback(),
            )
          : fallback(),
    );
  }

  static AppProductGlyph _inferGlyph(String text) {
    final lower = text.toLowerCase();
    if (lower.contains('strip') ||
        lower.contains('tablet') ||
        lower.contains('tab') ||
        lower.contains('capsule')) {
      return AppProductGlyph.strip;
    }
    if (lower.contains('syrup') ||
        lower.contains('bottle') ||
        lower.contains('liquid') ||
        lower.contains('suspension') ||
        lower.contains('ml')) {
      return AppProductGlyph.bottle;
    }
    if (lower.contains('ointment') ||
        lower.contains('cream') ||
        lower.contains('gel') ||
        lower.contains('tube')) {
      return AppProductGlyph.tube;
    }
    if (lower.contains('box') ||
        lower.contains('pack') ||
        lower.contains('carton')) {
      return AppProductGlyph.box;
    }
    return AppProductGlyph.generic;
  }
}

class _FallbackTileBody extends StatelessWidget {
  const _FallbackTileBody({
    required this.name,
    required this.glyph,
    required this.color,
    required this.tileSize,
  });

  final String name;
  final AppProductGlyph glyph;
  final Color color;
  final double tileSize;

  @override
  Widget build(BuildContext context) {
    final icon = switch (glyph) {
      AppProductGlyph.strip => AppIcons.catStrip,
      AppProductGlyph.bottle => AppIcons.catBottle,
      AppProductGlyph.tube => AppIcons.catTube,
      AppProductGlyph.box => AppIcons.catBox,
      AppProductGlyph.generic => AppIcons.catGeneric,
      AppProductGlyph.none => null,
    };

    if (icon != null) {
      final glyphSize = tileSize >= 80
          ? 40.0
          : (tileSize * 0.48).clamp(22.0, 36.0);
      return Center(
        child: AppIcon(
          icon,
          size: glyphSize,
          color: color,
          duotoneColor: Colors.white.withValues(alpha: 0.72),
        ),
      );
    }

    final initials = _twoInitials(name);
    final fontSize = tileSize >= 80 ? 15.0 : 12.0;
    return Center(
      child: Text(
        initials,
        style: AppDesignTypography.labelMd.copyWith(
          fontSize: fontSize,
          color: color,
        ),
      ),
    );
  }

  static String _twoInitials(String raw) {
    final parts = raw
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      final s = parts.first;
      return (s.length >= 2 ? s.substring(0, 2) : s).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }
}

/// Product card for 2-column and 3-column grid views.
///
/// Uses [gridExtent] so every card in a row reserves exact 2-line name and
/// status heights and pins the price row at the bottom with zero dead band.
class AppProductGridCard extends StatelessWidget {
  const AppProductGridCard({
    super.key,
    required this.name,
    required this.price,
    required this.stockLabel,
    this.productId,
    this.category,
    this.glyph,
    this.isLowStock = false,
    this.imageProvider,
    this.imageUrl,
    this.imageSize = 96,
    this.onTapCard,
    this.onQuickAdd,
  });

  final String name;
  final num price;
  final String stockLabel;
  final String? productId;
  final String? category;
  final AppProductGlyph? glyph;
  final bool isLowStock;
  final ImageProvider? imageProvider;
  final String? imageUrl;
  final double imageSize;
  final VoidCallback? onTapCard;
  final VoidCallback? onQuickAdd;

  /// Exact content-driven card height matching the internal slot heights.
  static double gridExtent({
    required double imageSize,
    required double textScale,
  }) {
    final nameHeight = (36.0 * textScale).ceilToDouble();
    final stockHeight = (26.0 * textScale).ceilToDouble();
    final priceRowHeight = math.max(48.0, (24.0 * textScale).ceilToDouble());
    // 18 (8*2 padding + 2 border) + image + 8 + name + 6 + stock + 4 + priceRow
    return 18.0 +
        imageSize +
        8.0 +
        nameHeight +
        6.0 +
        stockHeight +
        4.0 +
        priceRowHeight;
  }

  @override
  Widget build(BuildContext context) {
    final textScale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(
      1.0,
      2.0,
    );
    final nameHeight = (36.0 * textScale).ceilToDouble();
    final stockHeight = (26.0 * textScale).ceilToDouble();

    return AppCard(
      padding: const EdgeInsets.all(AppDesignSpacing.sm),
      onTap: onTapCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: AppProductThumbnail(
              name: name,
              productId: productId,
              category: category,
              glyph: glyph,
              imageProvider: imageProvider,
              imageUrl: imageUrl,
              size: imageSize,
            ),
          ),
          const SizedBox(height: AppDesignSpacing.sm),
          SizedBox(
            height: nameHeight,
            child: Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppDesignTypography.labelMd,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: stockHeight,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: _StockLine(stockLabel: stockLabel, isLowStock: isLowStock),
            ),
          ),
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    formatPKR(price, hideZeroDecimals: true),
                    maxLines: 1,
                    style: AppDesignTypography.currencyRow,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              _GhostAddCircle(productName: name, onTap: onQuickAdd),
            ],
          ),
        ],
      ),
    );
  }
}

/// List-mode product row: whole row tappable, 4-digit prices (`Rs. 12,450`)
/// never collide with `+` at 360px or 1.3x text scale.
class AppProductListTile extends StatelessWidget {
  const AppProductListTile({
    super.key,
    required this.name,
    required this.price,
    required this.stockLabel,
    this.productId,
    this.category,
    this.glyph,
    this.pack,
    this.subtitle,
    this.isLowStock = false,
    this.imageProvider,
    this.imageUrl,
    this.onTapRow,
    this.onQuickAdd,
  });

  final String name;
  final num price;
  final String stockLabel;
  final String? productId;
  final String? category;
  final AppProductGlyph? glyph;
  final String? pack;
  final String? subtitle;
  final bool isLowStock;
  final ImageProvider? imageProvider;
  final String? imageUrl;
  final VoidCallback? onTapRow;
  final VoidCallback? onQuickAdd;

  /// Strips a trailing/duplicate [pack] label from [name] so list rows show
  /// pack/unit info strictly on the secondary line.
  static String displayNameWithoutPack(String name, String? pack) {
    final trimmedName = name.trim();
    final trimmedPack = pack?.trim() ?? '';
    if (trimmedPack.isEmpty) return trimmedName;
    final lowerName = trimmedName.toLowerCase();
    final lowerPack = trimmedPack.toLowerCase();
    if (lowerName == lowerPack) return trimmedName;
    if (lowerName.endsWith(lowerPack)) {
      final cut = trimmedName
          .substring(0, trimmedName.length - trimmedPack.length)
          .replaceFirst(RegExp(r'[\s\-\·\(\[]+$'), '')
          .trim();
      if (cut.isNotEmpty) return cut;
    }
    return trimmedName;
  }

  @override
  Widget build(BuildContext context) {
    final effectivePack = (pack != null && pack!.trim().isNotEmpty)
        ? pack!.trim()
        : subtitle?.trim();
    final cleanName = displayNameWithoutPack(name, effectivePack);

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDesignSpacing.md12,
        vertical: 10,
      ),
      onTap: onTapRow,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          AppProductThumbnail(
            name: cleanName,
            productId: productId,
            category: category,
            glyph: glyph,
            imageProvider: imageProvider,
            imageUrl: imageUrl,
            size: 52,
            radius: 10,
          ),
          const SizedBox(width: AppDesignSpacing.md12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  cleanName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppDesignTypography.labelMd,
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (effectivePack != null && effectivePack.isNotEmpty)
                      Text(
                        effectivePack,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppDesignTypography.bodySm,
                      ),
                    _StockLine(stockLabel: stockLabel, isLowStock: isLowStock),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  formatPKR(price, hideZeroDecimals: true),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppDesignTypography.currencyRow,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppDesignSpacing.sm),
          _GhostAddCircle(productName: cleanName, onTap: onQuickAdd),
        ],
      ),
    );
  }
}

class _StockLine extends StatelessWidget {
  const _StockLine({required this.stockLabel, required this.isLowStock});

  final String stockLabel;
  final bool isLowStock;

  @override
  Widget build(BuildContext context) {
    if (isLowStock) {
      return AppStatusPill(label: stockLabel, tone: AppStatusTone.warning);
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: const BoxDecoration(
            color: AppDesignColors.jama,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            stockLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppDesignTypography.bodySm.tnum,
          ),
        ),
      ],
    );
  }
}

class _GhostAddCircle extends StatelessWidget {
  const _GhostAddCircle({required this.productName, this.onTap});

  final String productName;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Add $productName',
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.lightImpact();
                onTap?.call();
              },
        borderRadius: AppDesignRadii.pillRadius,
        child: SizedBox(
          width: 40,
          height: 48,
          child: Center(
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppDesignColors.canvas,
                shape: BoxShape.circle,
                border: Border.all(color: AppDesignColors.borderSubtle),
              ),
              child: const Center(
                child: AppIcon(
                  AppIcons.plus,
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

/// Customer / Supplier Khata list tile with right-aligned 2-decimal tabular balance.
class AppKhataPartyTile extends StatelessWidget {
  const AppKhataPartyTile({
    super.key,
    required this.partyName,
    required this.subtitle,
    required this.balanceAmount,
    this.isReceivable = true,
    this.onTap,
  });

  final String partyName;
  final String subtitle;
  final num balanceAmount;
  final bool isReceivable;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final amountColor = isReceivable
        ? AppDesignColors.jama
        : AppDesignColors.udhaar;
    final prefix = isReceivable ? '+' : '-';

    return AppCard(
      backgroundColor: isReceivable
          ? AppDesignColors.jamaTint
          : AppDesignColors.surfaceCard,
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxAmountWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth * 0.48
              : 180.0;
          return Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      partyName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppDesignTypography.labelMd,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppDesignTypography.bodySm,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppDesignSpacing.sm),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxAmountWidth),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    '$prefix${formatPKR(balanceAmount.abs(), hideZeroDecimals: false)}',
                    textAlign: TextAlign.end,
                    style: AppDesignTypography.currencyRow.copyWith(
                      color: amountColor,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Calm single-line active shift row ("Shift open · Main counter" or open/check hint).
class AppShiftStatusRow extends StatelessWidget {
  const AppShiftStatusRow({
    super.key,
    required this.counterName,
    this.isOpen = true,
    this.isChecking = false,
    this.onTap,
  });

  final String counterName;
  final bool isOpen;
  final bool isChecking;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = isChecking
        ? 'Checking shift · $counterName'
        : isOpen
        ? (AppLocalizations.of(context)?.shiftOpenCounter(counterName) ??
              'Shift open · $counterName')
        : 'No open shift · $counterName';
    final icon = isChecking
        ? AppIcons.sync
        : isOpen
        ? AppIcons.verified
        : AppIcons.warning;
    final color = isChecking
        ? AppDesignColors.textSecondary
        : isOpen
        ? AppDesignColors.jama
        : AppDesignColors.warning;
    final duotone = isChecking
        ? AppDesignColors.surfaceWell
        : isOpen
        ? AppDesignColors.jamaTint
        : AppDesignColors.warningTint;

    final row = Row(
      children: [
        AppIcon(icon, size: 16, color: color, duotoneColor: duotone),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppDesignTypography.bodySm.copyWith(
              color: !isOpen && !isChecking
                  ? AppDesignColors.warningText
                  : AppDesignColors.textSecondary,
            ),
          ),
        ),
      ],
    );

    if (onTap == null) return row;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: row,
      ),
    );
  }
}

/// Customer selector bar above the sticky cart bar (`Walk-in customer (cash)` + person icon).
class AppCustomerQuickBar extends StatelessWidget {
  const AppCustomerQuickBar({super.key, this.customerName, this.onChangeTap});

  final String? customerName;
  final VoidCallback? onChangeTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label =
        customerName ?? l10n?.walkInCustomerCash ?? 'Walk-in customer (cash)';

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      onTap: onChangeTap,
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              color: AppDesignColors.surfaceWell,
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: AppIcon(
                AppIcons.user,
                size: 18,
                color: AppDesignColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppDesignTypography.labelMd,
            ),
          ),
          const SizedBox(width: AppDesignSpacing.sm),
          AppButton(
            label: l10n?.change ?? 'Change',
            variant: AppButtonVariant.secondary,
            height: 40,
            onPressed: onChangeTap,
          ),
        ],
      ),
    );
  }
}
