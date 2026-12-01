import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/mobile/gallery/m1_s2_debug_preview.dart';
import 'package:frantend/mobile/gallery/m1_s3_debug_preview.dart';
import 'package:frantend/mobile/gallery/m2_s1_debug_preview.dart';
import 'package:frantend/mobile/gallery/m2_s2_debug_preview.dart';
import 'package:frantend/mobile/gallery/m2_s3_debug_preview.dart';
import 'package:frantend/mobile/gallery/m3_s1_debug_preview.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Debug component gallery showcasing all M0 tokens, buttons, inputs,
/// chips, aging bar, Khata tile, calculator sheet, and screen states.
class M0GalleryScreen extends StatefulWidget {
  const M0GalleryScreen({super.key, this.onOpenHomePreview, this.onOpenIconSheet});

  final VoidCallback? onOpenHomePreview;
  final VoidCallback? onOpenIconSheet;

  @override
  State<M0GalleryScreen> createState() => _M0GalleryScreenState();
}

class _M0GalleryScreenState extends State<M0GalleryScreen> {
  int _segment = 0;
  bool _isGrid = true;
  int _qty = 2;
  int _amount = 1250;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Pak Khata · M0 Gallery',
                    style: AppDesignTypography.headlineSm,
                  ),
                ),
                const AppStatusPill(label: 'M0', tone: AppStatusTone.info),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            if (widget.onOpenHomePreview != null || widget.onOpenIconSheet != null) ...[
              Row(
                children: [
                  if (widget.onOpenHomePreview != null)
                    Expanded(
                      child: AppButton(
                        label: 'Home Shell',
                        variant: AppButtonVariant.secondary,
                        onPressed: widget.onOpenHomePreview,
                      ),
                    ),
                  if (widget.onOpenHomePreview != null &&
                      widget.onOpenIconSheet != null)
                    const SizedBox(width: AppDesignSpacing.sm),
                  if (widget.onOpenIconSheet != null)
                    Expanded(
                      child: AppButton(
                        label: 'Icon Sheet',
                        variant: AppButtonVariant.secondary,
                        onPressed: widget.onOpenIconSheet,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppDesignSpacing.md),
            ],
            if (!kReleaseMode) ...[
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Owner Shell',
                      variant: AppButtonVariant.secondary,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              const M1S2DebugShellPreview(asOwner: true),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppDesignSpacing.sm),
                  Expanded(
                    child: AppButton(
                      label: 'Cashier Shell',
                      variant: AppButtonVariant.secondary,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              const M1S2DebugShellPreview(asOwner: false),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppDesignSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Banners Shell',
                      variant: AppButtonVariant.secondary,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              const M1S3DebugBannersShellPreview(),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppDesignSpacing.sm),
                  Expanded(
                    child: AppButton(
                      label: 'Sync Center',
                      variant: AppButtonVariant.secondary,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const M1S3DebugSyncCenterPreview(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppDesignSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Plan Expired',
                      variant: AppButtonVariant.secondary,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              const M1S3DebugSubscriptionExpiredPreview(),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppDesignSpacing.sm),
                  Expanded(
                    child: AppButton(
                      label: 'No Access',
                      variant: AppButtonVariant.secondary,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const M1S3DebugNoAccessPreview(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppDesignSpacing.sm),
              AppButton(
                label: '5,000 Products Shell (M2-S1)',
                variant: AppButtonVariant.secondary,
                expand: true,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const M2S1Debug5kShellPreview(),
                  ),
                ),
              ),
              const SizedBox(height: AppDesignSpacing.sm),
              AppButton(
                label: 'M2-S2 Offline Checkout & Sync',
                variant: AppButtonVariant.secondary,
                expand: true,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const M2S2DebugOfflineSyncPreview(),
                  ),
                ),
              ),
              const SizedBox(height: AppDesignSpacing.sm),
              AppButton(
                label: 'M2-S3 Receipt, Return & Parties',
                variant: AppButtonVariant.secondary,
                expand: true,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const M2S3DebugPreview(),
                  ),
                ),
              ),
              const SizedBox(height: AppDesignSpacing.sm),
              AppButton(
                label: 'M3-S1 Khata Hub',
                variant: AppButtonVariant.secondary,
                expand: true,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const M3S1DebugKhataTabOnly(),
                  ),
                ),
              ),
              const SizedBox(height: AppDesignSpacing.md),
            ],
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Segmented Tabs & Buttons', style: AppDesignTypography.labelSm),
                  const SizedBox(height: AppDesignSpacing.sm),
                  AppSegmentedTabs<int>(
                    selected: _segment,
                    onChanged: (v) => setState(() => _segment = v),
                    items: const [
                      AppSegmentedTabItem(value: 0, label: 'Sale', icon: AppIcons.posSale),
                      AppSegmentedTabItem(value: 1, label: 'Purchase', icon: AppIcons.posPurchase),
                      AppSegmentedTabItem(value: 2, label: 'Customers', icon: AppIcons.posCustomers),
                    ],
                  ),
                  const SizedBox(height: AppDesignSpacing.md12),
                  AppButton(
                    label: 'Primary Action · 52dp',
                    expand: true,
                    onPressed: () => showAppUndoSnackbar(
                      context,
                      message: 'Saved on this phone',
                      onUndo: () {},
                    ),
                  ),
                  const SizedBox(height: AppDesignSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          label: 'Secondary',
                          variant: AppButtonVariant.secondary,
                          onPressed: () {},
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: AppButton(
                          label: 'Ghost',
                          variant: AppButtonVariant.ghost,
                          onPressed: () {},
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: AppButton(
                          label: 'Delete',
                          variant: AppButtonVariant.destructive,
                          onPressed: () => showAppConfirmDialog(
                            context: context,
                            title: 'Delete draft?',
                            message: 'This removes the unsynced draft.',
                            confirmLabel: 'Delete',
                            destructive: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppDesignSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          label: 'Receive payment',
                          variant: AppButtonVariant.jama,
                          onPressed: () {},
                        ),
                      ),
                      const SizedBox(width: AppDesignSpacing.sm),
                      Expanded(
                        child: AppButton(
                          label: 'Give udhaar',
                          variant: AppButtonVariant.udhaar,
                          onPressed: () {},
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDesignSpacing.md12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Status, Offline & Search', style: AppDesignTypography.labelSm),
                  const SizedBox(height: AppDesignSpacing.sm),
                  const Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      AppStatusPill(label: 'Low · 4', tone: AppStatusTone.warning),
                      AppStatusPill(label: 'Settled', tone: AppStatusTone.positive),
                      AppStatusPill(label: 'Overdue', tone: AppStatusTone.danger),
                      AppStatusPill(label: 'Official', tone: AppStatusTone.info),
                    ],
                  ),
                  const SizedBox(height: AppDesignSpacing.sm),
                  const AppOfflineBanner(),
                  const SizedBox(height: AppDesignSpacing.md12),
                  AppSearchField(
                    hint: AppLocalizations.of(context)?.searchProductHint ??
                        'Search or scan',
                    isGridMode: _isGrid,
                    onBarcodeTap: () {},
                    onToggleViewMode: () => setState(() => _isGrid = !_isGrid),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDesignSpacing.md12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Currency, Stepper & Calculator', style: AppDesignTypography.labelSm),
                  const SizedBox(height: AppDesignSpacing.sm),
                  AppCurrencyField(
                    valueText: formatMoneyNumber(_amount, hideZeroDecimals: true),
                    onQuickAmountTap: (delta) => setState(() => _amount += delta),
                  ),
                  const SizedBox(height: AppDesignSpacing.md12),
                  Row(
                    children: [
                      AppQuantityStepper(
                        quantityText: '$_qty',
                        onDecrement: () => setState(() => _qty = (_qty - 1).clamp(1, 999)),
                        onIncrement: () => setState(() => _qty++),
                      ),
                      const SizedBox(width: AppDesignSpacing.sm),
                      Expanded(
                        child: AppButton(
                          label: 'Open Qty Sheet',
                          variant: AppButtonVariant.secondary,
                          onPressed: () => showAppBottomSheet<void>(
                            context: context,
                            builder: (_) => AppQuantityCalculatorSheet(
                              productId: 'prod-panadol',
                              category: 'Medicines',
                              glyph: AppProductGlyph.strip,
                              productName: 'Panadol Extra 500mg',
                              unitPrice: Decimal.fromInt(45),
                              unitLabel: 'strip',
                              stockText: '120 in stock',
                              initialExpression: '2×3',
                              onConfirm: (_) => Navigator.of(context).pop(),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDesignSpacing.md12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Khata Tile & Aging Breakdown', style: AppDesignTypography.labelSm),
                  const SizedBox(height: AppDesignSpacing.sm),
                  const AppKhataPartyTile(
                    partyName: 'Al-Madina Pharmacy',
                    subtitle: 'Today · 2:15 PM',
                    balanceAmount: 14500,
                  ),
                  const SizedBox(height: AppDesignSpacing.md12),
                  const AppAgingBar(
                    days0to30: 45,
                    days31to60: 25,
                    days61to90: 18,
                    days90Plus: 12,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDesignSpacing.md12),
            const AppProductGridSkeleton(itemCount: 2),
            const SizedBox(height: AppDesignSpacing.md12),
            AppEmptyState(
              illustration: AppIllustrations.emptyCatalog,
              message: 'No products in this category yet.',
              actionLabel: 'Add Product',
              onAction: () {},
            ),
            const SizedBox(height: AppDesignSpacing.md12),
            AppErrorState(
              message: "Couldn't load catalog right now.",
              subtitle: 'Saved on this phone.',
              onRetry: () {},
            ),
          ],
        ),
      ),
    );
  }
}
