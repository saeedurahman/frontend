import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Displays the entire bespoke SVG icon set (`assets/icons/*.svg`) rendered
/// through [AppIcon] and [AppEmptyIllustration].
class M0IconSheetScreen extends StatelessWidget {
  const M0IconSheetScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDesignSpacing.screenHorizontal,
            vertical: AppDesignSpacing.sm,
          ),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Custom SVG Set · 1.75px',
                    style: AppDesignTypography.titleMd,
                  ),
                ),
                const AppStatusPill(label: 'assets/icons', tone: AppStatusTone.neutral),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            const _SectionCard(
              title: '1. Bottom Nav (Distinct 3-Dot More)',
              columns: 5,
              items: [
                _IconEntry('Home', AppIcons.navHome, active: true),
                _IconEntry('Khata', AppIcons.navKhata),
                _IconEntry('Dashboard', AppIcons.navDashboard),
                _IconEntry('Sales', AppIcons.navSales),
                _IconEntry('More', AppIcons.navMore),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            const _SectionCard(
              title: '2. POS & Catalog (Duotone Hero)',
              columns: 5,
              items: [
                _IconEntry('Sale', AppIcons.posSale, heroDuo: true),
                _IconEntry('Purchase', AppIcons.posPurchase),
                _IconEntry('Customers', AppIcons.posCustomers),
                _IconEntry('Scan', AppIcons.posBarcode),
                _IconEntry('Grid', AppIcons.posGrid),
                _IconEntry('List', AppIcons.posList),
                _IconEntry('Search', AppIcons.search),
                _IconEntry('Cart', AppIcons.cart, heroDuo: true),
                _IconEntry('Add', AppIcons.plus),
                _IconEntry('Del', AppIcons.backspace),
                _IconEntry('Strip', AppIcons.catStrip, heroDuo: true),
                _IconEntry('Bottle', AppIcons.catBottle, heroDuo: true),
                _IconEntry('Tube', AppIcons.catTube, heroDuo: true),
                _IconEntry('Box', AppIcons.catBox, heroDuo: true),
                _IconEntry('Tag', AppIcons.catGeneric, heroDuo: true),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            const _SectionCard(
              title: '3. Khata & Payments',
              columns: 4,
              items: [
                _IconEntry('Cash', AppIcons.payCash),
                _IconEntry('Bank', AppIcons.payBank),
                _IconEntry('Wallet', AppIcons.payMobile),
                _IconEntry('Receive', AppIcons.khataReceive, color: AppDesignColors.jama),
                _IconEntry('Udhaar', AppIcons.khataPay, color: AppDesignColors.udhaar),
                _IconEntry('Promise', AppIcons.promiseClock),
                _IconEntry('Remind', AppIcons.reminderChat),
                _IconEntry('Share', AppIcons.share),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            const _SectionCard(
              title: '4. Status & System Glyphs',
              columns: 5,
              items: [
                _IconEntry('Back', AppIcons.back),
                _IconEntry('Close', AppIcons.close),
                _IconEntry('Shift', AppIcons.verified, heroDuo: true),
                _IconEntry('Warn', AppIcons.warning, color: AppDesignColors.warning),
                _IconEntry('Error', AppIcons.error, color: AppDesignColors.udhaar),
                _IconEntry('Offline', AppIcons.offline),
                _IconEntry('Lock', AppIcons.lock),
                _IconEntry('Alerts', AppIcons.bell),
                _IconEntry('User', AppIcons.user),
                _IconEntry('Sync', AppIcons.sync),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            AppCard(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('5. Empty State Illustrations (SVG)', style: AppDesignTypography.labelSm),
                  const SizedBox(height: 6),
                  const Row(
                    children: [
                      Expanded(
                        child: _IllustrationBox(
                          label: 'Catalog',
                          illustration: AppIllustrations.emptyCatalog,
                        ),
                      ),
                      SizedBox(width: AppDesignSpacing.sm),
                      Expanded(
                        child: _IllustrationBox(
                          label: 'Ledger',
                          illustration: AppIllustrations.emptyLedger,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IconEntry {
  const _IconEntry(
    this.label,
    this.icon, {
    this.active = false,
    this.heroDuo = false,
    this.color,
  });

  final String label;
  final AppIcons icon;
  final bool active;
  final bool heroDuo;
  final Color? color;
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.columns,
    required this.items,
  });

  final String title;
  final int columns;
  final List<_IconEntry> items;

  @override
  Widget build(BuildContext context) {
    final textScale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 2.0);
    return AppCard(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppDesignTypography.labelSm),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: 2,
              crossAxisSpacing: 4,
              mainAxisExtent: (36.0 + 18.0 * textScale).ceilToDouble(),
            ),
            itemBuilder: (_, i) {
              final entry = items[i];
              final fg = entry.active
                  ? AppDesignColors.primary
                  : (entry.color ?? AppDesignColors.textPrimary);
              final duo = entry.active
                  ? AppDesignColors.surfaceCard
                  : (entry.heroDuo ? AppDesignColors.primaryTint : null);
              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: entry.active
                          ? AppDesignColors.primaryTint
                          : Colors.transparent,
                      borderRadius: AppDesignRadii.pillRadius,
                    ),
                    child: AppIcon(entry.icon, size: 22, color: fg, duotoneColor: duo),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      entry.label,
                      maxLines: 1,
                      style: AppDesignTypography.bodySm.copyWith(
                        color: entry.active
                            ? AppDesignColors.primary
                            : AppDesignColors.textSecondary,
                        fontWeight:
                            entry.active ? FontWeight.w700 : FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _IllustrationBox extends StatelessWidget {
  const _IllustrationBox({required this.label, required this.illustration});

  final String label;
  final AppIllustrations illustration;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppDesignSpacing.sm),
      decoration: BoxDecoration(
        color: AppDesignColors.surfaceWell,
        borderRadius: AppDesignRadii.inputRadius,
      ),
      child: Column(
        children: [
          AppEmptyIllustration(illustration, width: 76, height: 52),
          const SizedBox(height: 2),
          Text(label, style: AppDesignTypography.bodySm),
        ],
      ),
    );
  }
}
