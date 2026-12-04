import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/mobile/widgets/app_buttons.dart';
import 'package:frantend/mobile/widgets/app_chips.dart';
import 'package:frantend/mobile/widgets/app_icon.dart';

/// Strong trailing fade for edge-to-edge horizontal scrollers.
class AppHorizontalFade extends StatelessWidget {
  const AppHorizontalFade({
    super.key,
    required this.child,
    this.fadeFraction = 0.24,
  });

  final Widget child;
  final double fadeFraction;

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final s1 = (1.0 - fadeFraction).clamp(0.45, 0.92);
    final s2 = (s1 + fadeFraction * 0.45).clamp(s1, 0.96);
    final s3 = (s1 + fadeFraction * 0.78).clamp(s2, 0.99);
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (Rect bounds) {
        return LinearGradient(
          begin: isRtl ? Alignment.centerRight : Alignment.centerLeft,
          end: isRtl ? Alignment.centerLeft : Alignment.centerRight,
          colors: const [
            Colors.white,
            Colors.white,
            Color(0x80FFFFFF),
            Color(0x18FFFFFF),
            Colors.transparent,
          ],
          stops: [0.0, s1, s2, s3, 1.0],
        ).createShader(bounds);
      },
      child: child,
    );
  }
}

/// Edge-to-edge category chip strip with strong trailing fade and snap-to-chip
/// alignment when scrolling stops.
class AppCategoryChipRow extends StatefulWidget {
  const AppCategoryChipRow({
    super.key,
    required this.categories,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<String> categories;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  State<AppCategoryChipRow> createState() => _AppCategoryChipRowState();
}

class _AppCategoryChipRowState extends State<AppCategoryChipRow> {
  final ScrollController _controller = ScrollController();
  late List<GlobalKey> _keys = _makeKeys();
  bool _snapping = false;

  List<GlobalKey> _makeKeys() =>
      List<GlobalKey>.generate(widget.categories.length, (_) => GlobalKey());

  @override
  void didUpdateWidget(covariant AppCategoryChipRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.categories.length != widget.categories.length) {
      _keys = _makeKeys();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _snapToNearestChip() {
    if (_snapping || !_controller.hasClients) return;
    final pos = _controller.position;
    if (pos.maxScrollExtent <= 0) return;

    final listBox = context.findRenderObject() as RenderBox?;
    if (listBox == null || !listBox.hasSize) return;

    const leadPadding = AppDesignSpacing.screenHorizontal;
    double bestDelta = double.infinity;
    for (final key in _keys) {
      final chipBox = key.currentContext?.findRenderObject() as RenderBox?;
      if (chipBox == null || !chipBox.hasSize) continue;
      final topLeft = chipBox.localToGlobal(Offset.zero, ancestor: listBox);
      final delta = topLeft.dx - leadPadding;
      if (delta.abs() < bestDelta.abs()) {
        bestDelta = delta;
      }
    }

    if (bestDelta.isFinite && bestDelta.abs() > 1.0) {
      final target = (_controller.offset + bestDelta).clamp(
        0.0,
        pos.maxScrollExtent,
      );
      final duration = AppDesignMotion.durationOf(
        context,
        AppDesignMotion.fast,
      );
      if (duration == Duration.zero) {
        _controller.jumpTo(target);
        return;
      }
      _snapping = true;
      _controller
          .animateTo(target, duration: duration, curve: Curves.easeOut)
          .whenComplete(() => _snapping = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppHorizontalFade(
      fadeFraction: 0.24,
      child: SizedBox(
        height: 48,
        child: NotificationListener<ScrollEndNotification>(
          onNotification: (_) {
            _snapToNearestChip();
            return false;
          },
          child: ListView.separated(
            controller: _controller,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: AppDesignSpacing.screenHorizontal,
            ),
            itemCount: widget.categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, i) => KeyedSubtree(
              key: _keys[i],
              child: AppCategoryChip(
                label: widget.categories[i],
                selected: i == widget.selectedIndex,
                onTap: () => widget.onSelected(i),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Top bar for mobile shell: neutral logo tile, 1-line shop · branch, sync
/// dot/pill, notification bell, and profile button.
class AppMobileTopBar extends StatelessWidget {
  const AppMobileTopBar({
    super.key,
    required this.shopName,
    required this.branchName,
    this.syncState = AppSyncState.allSynced,
    this.pendingCount = 0,
    this.hasUnreadNotifications = false,
    this.unreadNotificationCount = 0,
    this.showNotifications = true,
    this.showBranchChevron = false,
    this.onBranchTap,
    this.onSyncTap,
    this.onNotificationsTap,
    this.onProfileTap,
  });

  final String shopName;
  final String branchName;
  final AppSyncState syncState;
  final int pendingCount;
  final bool hasUnreadNotifications;
  final int unreadNotificationCount;
  final bool showNotifications;
  final bool showBranchChevron;
  final VoidCallback? onBranchTap;
  final VoidCallback? onSyncTap;
  final VoidCallback? onNotificationsTap;
  final VoidCallback? onProfileTap;

  @override
  Widget build(BuildContext context) {
    // While the shop's name is still being read, the branch alone.
    final fullHeaderTitle = branchName.trim().isEmpty
        ? shopName
        : shopName.trim().isEmpty
        ? branchName
        : '$shopName · $branchName';
    final showChevron = showBranchChevron || onBranchTap != null;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDesignSpacing.screenHorizontal,
        vertical: AppDesignSpacing.xs,
      ),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Semantics(
                    key: const Key('mobile_top_bar_branch_switcher'),
                    button: onBranchTap != null,
                    label: 'Switch branch: $fullHeaderTitle',
                    child: InkWell(
                      onTap: onBranchTap,
                      borderRadius: BorderRadius.circular(12),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: AppDesignSpacing.minTouchTarget,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              key: const Key('mobile_top_bar_brand_badge'),
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: AppDesignColors.primaryTint,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: const Center(
                                child: AppIcon(
                                  AppIcons.navKhata,
                                  size: 17,
                                  color: AppDesignColors.primary,
                                  duotoneColor: AppDesignColors.surfaceCard,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Container(
                                constraints: const BoxConstraints(
                                  minHeight: 34,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppDesignColors.surfaceCard,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AppDesignColors.borderSubtle,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        fullHeaderTitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppDesignTypography.labelMd,
                                      ),
                                    ),
                                    if (showChevron) ...[
                                      const SizedBox(width: 4),
                                      const AppIcon(
                                        AppIcons.chevronDown,
                                        size: 14,
                                        color: AppDesignColors.textSecondary,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                AppSyncIndicator(
                  state: syncState,
                  pendingCount: pendingCount,
                  compact: true,
                  onTap: onSyncTap,
                ),
              ],
            ),
          ),
          if (showNotifications)
            AppIconCircleButton(
              icon: AppIcons.bell,
              semanticLabel: 'Notifications',
              visualSize: 34,
              hitWidth: 40,
              backgroundColor: Colors.transparent,
              borderColor: null,
              iconColor: AppDesignColors.textSecondary,
              showBadgeDot: hasUnreadNotifications,
              badgeCount: unreadNotificationCount,
              onPressed: onNotificationsTap,
            ),
          AppIconCircleButton(
            icon: AppIcons.user,
            semanticLabel: 'Account',
            visualSize: 34,
            hitWidth: 40,
            backgroundColor: AppDesignColors.surfaceCard,
            borderColor: AppDesignColors.borderSubtle,
            iconColor: AppDesignColors.textPrimary,
            onPressed: onProfileTap,
          ),
        ],
      ),
    );
  }
}

class AppSegmentedTabItem<T> {
  const AppSegmentedTabItem({
    required this.value,
    required this.label,
    required this.icon,
  });

  final T value;
  final String label;
  final AppIcons icon;
}

/// Smooth 3-tab segmented switcher (Sale | Purchase | Customers) tested at 360px & 1.3x.
class AppSegmentedTabs<T> extends StatelessWidget {
  const AppSegmentedTabs({
    super.key,
    required this.items,
    required this.selected,
    required this.onChanged,
  });

  final List<AppSegmentedTabItem<T>> items;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppDesignColors.surfaceWell,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppDesignColors.borderSubtle),
      ),
      child: Row(
        children: [
          for (final item in items)
            Expanded(
              child: _SegmentItem(
                item: item,
                isSelected: item.value == selected,
                onTap: () => onChanged(item.value),
              ),
            ),
        ],
      ),
    );
  }
}

class _SegmentItem<T> extends StatelessWidget {
  const _SegmentItem({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  final AppSegmentedTabItem<T> item;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = isSelected
        ? AppDesignColors.primary
        : AppDesignColors.textSecondary;
    return Semantics(
      button: true,
      selected: isSelected,
      label: item.label,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: AppDesignMotion.durationOf(context, AppDesignMotion.fast),
          curve: AppDesignMotion.easeOut,
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? AppDesignColors.primaryTint
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppIcon(
                  item.icon,
                  size: 16,
                  color: fg,
                  duotoneColor: isSelected ? AppDesignColors.surfaceCard : null,
                ),
                const SizedBox(width: 5),
                Text(
                  item.label,
                  maxLines: 1,
                  style: AppDesignTypography.labelMd.copyWith(
                    color: fg,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum AppMobileNavTab { home, khata, dashboard, sales, more }

/// Bottom navigation bar (`Home | Khata | Dashboard | Sales | More`) using
/// bespoke SVGs and light neutral/tint active pill.
class AppBottomNavBar extends StatelessWidget {
  const AppBottomNavBar({
    super.key,
    required this.activeTab,
    required this.onSelect,
    this.visibleTabs = AppMobileNavTab.values,
  });

  final AppMobileNavTab activeTab;
  final ValueChanged<AppMobileNavTab> onSelect;
  final List<AppMobileNavTab> visibleTabs;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      decoration: const BoxDecoration(
        color: AppDesignColors.surfaceCard,
        border: Border(top: BorderSide(color: AppDesignColors.borderSubtle)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: [
              for (final tab in visibleTabs)
                Expanded(
                  child: _BottomNavItem(
                    label: _labelFor(tab, l10n),
                    icon: _iconFor(tab),
                    active: tab == activeTab,
                    onTap: () => onSelect(tab),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _labelFor(AppMobileNavTab tab, AppLocalizations? l10n) =>
      switch (tab) {
        AppMobileNavTab.home => l10n?.navHome ?? 'Home',
        AppMobileNavTab.khata => l10n?.navKhata ?? 'Khata',
        AppMobileNavTab.dashboard => l10n?.navDashboard ?? 'Dashboard',
        AppMobileNavTab.sales => l10n?.navSales ?? 'Sales',
        AppMobileNavTab.more => l10n?.navMore ?? 'More',
      };

  AppIcons _iconFor(AppMobileNavTab tab) => switch (tab) {
    AppMobileNavTab.home => AppIcons.navHome,
    AppMobileNavTab.khata => AppIcons.navKhata,
    AppMobileNavTab.dashboard => AppIcons.navDashboard,
    AppMobileNavTab.sales => AppIcons.navSales,
    AppMobileNavTab.more => AppIcons.navMore,
  };
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final AppIcons icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = active ? AppDesignColors.primary : AppDesignColors.textSecondary;
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: AppDesignMotion.durationOf(
                context,
                AppDesignMotion.fast,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              decoration: BoxDecoration(
                color: active
                    ? AppDesignColors.primaryTint
                    : Colors.transparent,
                borderRadius: AppDesignRadii.pillRadius,
              ),
              child: AppIcon(
                icon,
                size: 20,
                color: fg,
                duotoneColor: active ? AppDesignColors.surfaceCard : null,
              ),
            ),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: AppDesignTypography.labelSm.copyWith(
                    color: fg,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Solid canvas dock with a subtle top fade so scrolling content never peeks
/// beneath or between the sticky cart bar and the bottom navigation bar.
class AppStickyCartDock extends StatelessWidget {
  const AppStickyCartDock({
    super.key,
    required this.itemCount,
    required this.totalAmount,
    required this.onReviewTap,
  });

  static const double reservedBottomScrollPadding = 92;

  final int itemCount;
  final num totalAmount;
  final VoidCallback? onReviewTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IgnorePointer(
          child: Container(
            height: 12,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppDesignColors.canvas.withValues(alpha: 0),
                  AppDesignColors.canvas,
                ],
              ),
            ),
          ),
        ),
        Container(
          color: AppDesignColors.canvas,
          padding: const EdgeInsets.fromLTRB(
            AppDesignSpacing.screenHorizontal,
            0,
            AppDesignSpacing.screenHorizontal,
            AppDesignSpacing.sm,
          ),
          child: AppStickyCartBar(
            itemCount: itemCount,
            totalAmount: totalAmount,
            onReviewTap: onReviewTap,
          ),
        ),
      ],
    );
  }
}

/// Sticky primary cart bar anchored in the thumb zone above bottom navigation.
class AppStickyCartBar extends StatelessWidget {
  const AppStickyCartBar({
    super.key,
    required this.itemCount,
    required this.totalAmount,
    required this.onReviewTap,
  });

  final int itemCount;
  final num totalAmount;
  final VoidCallback? onReviewTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final itemsText =
        l10n?.itemsCount(itemCount) ??
        '$itemCount ${itemCount == 1 ? 'item' : 'items'}';
    final payLabel = l10n?.reviewAndPay ?? 'Review & Pay';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppDesignColors.primary,
        borderRadius: AppDesignRadii.cardRadius,
        boxShadow: AppDesignElevation.level2Floating,
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: AppIcon(
                AppIcons.cart,
                size: 20,
                color: AppDesignColors.onPrimary,
                duotoneColor: Colors.white.withValues(alpha: 0.22),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  itemsText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppDesignTypography.bodySm
                      .copyWith(
                        color: AppDesignColors.onPrimary.withValues(alpha: 0.9),
                      )
                      .tnum,
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    formatPKR(totalAmount, hideZeroDecimals: true),
                    maxLines: 1,
                    style: AppDesignTypography.titleMd
                        .copyWith(color: AppDesignColors.onPrimary)
                        .tnum,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppDesignSpacing.sm),
          Flexible(
            flex: 0,
            child: InkWell(
              onTap: onReviewTap == null
                  ? null
                  : () {
                      HapticFeedback.lightImpact();
                      onReviewTap?.call();
                    },
              borderRadius: BorderRadius.circular(11),
              child: Container(
                constraints: const BoxConstraints(minHeight: 42, maxWidth: 168),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppDesignColors.surfaceCard,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        payLabel,
                        style: AppDesignTypography.labelMd.copyWith(
                          color: AppDesignColors.primary,
                        ),
                      ),
                      const SizedBox(width: 5),
                      const AppIcon(
                        AppIcons.arrowRight,
                        size: 16,
                        color: AppDesignColors.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
