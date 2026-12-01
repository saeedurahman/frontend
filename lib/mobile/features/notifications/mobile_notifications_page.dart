import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/user_error_message.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/features/notifications/data/models/notification_model.dart';
import 'package:frantend/features/notifications/presentation/cubit/notifications_cubit.dart';
import 'package:frantend/features/notifications/presentation/cubit/notifications_state.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Mobile Notifications screen matching `notifications_390x844.png`.
/// Backed by the shared [NotificationsCubit] with Unread/All filtering,
/// mark-read actions, pagination, and skeleton/empty/error states.
class MobileNotificationsPage extends StatefulWidget {
  const MobileNotificationsPage({super.key, this.cubit, this.autoLoad = true});

  final NotificationsCubit? cubit;
  final bool autoLoad;

  @override
  State<MobileNotificationsPage> createState() =>
      _MobileNotificationsPageState();
}

class _MobileNotificationsPageState extends State<MobileNotificationsPage> {
  late final NotificationsCubit _cubit = widget.cubit ?? sl<NotificationsCubit>();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    if (widget.autoLoad &&
        (_cubit.state is NotificationsInitial ||
            _cubit.state is NotificationsError)) {
      unawaited(_cubit.loadNotifications(reset: true));
    }
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 160) {
      unawaited(_cubit.loadMore());
    }
  }

  String _relativeTime(DateTime createdAt) {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} h ago';
    if (diff.inDays == 1) return 'Yesterday';
    return '${diff.inDays} days ago';
  }

  (AppIcons, Color, Color) _iconFor(NotificationModel item) {
    final t = item.notificationType.toLowerCase();
    if (t.contains('stock') || t.contains('expiry') || t.contains('warn')) {
      return (
        AppIcons.warning,
        AppDesignColors.warningText,
        AppDesignColors.warningTint,
      );
    }
    if (t.contains('sync') || t.contains('fail') || t.contains('alert')) {
      return (
        AppIcons.error,
        AppDesignColors.udhaar,
        AppDesignColors.udhaarTint,
      );
    }
    if (t.contains('khata') || t.contains('promise') || t.contains('credit')) {
      return (
        AppIcons.promiseClock,
        AppDesignColors.primary,
        AppDesignColors.primaryTint,
      );
    }
    if (t.contains('shift') || t.contains('sale') || t.contains('complete')) {
      return (
        AppIcons.verified,
        AppDesignColors.jama,
        AppDesignColors.jamaTint,
      );
    }
    return (AppIcons.sync, AppDesignColors.info, AppDesignColors.infoTint);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      body: SafeArea(
        child: BlocBuilder<NotificationsCubit, NotificationsState>(
          bloc: _cubit,
          builder: (context, state) {
            final unreadCount = switch (state) {
              NotificationsLoaded(:final unreadCount) => unreadCount,
              _ => 0,
            };
            final totalCount = switch (state) {
              NotificationsLoaded(:final total) => total,
              _ => 0,
            };
            final filter = switch (state) {
              NotificationsLoaded(:final filter) => filter,
              _ => NotificationFilter.all,
            };

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  color: AppDesignColors.surfaceCard,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDesignSpacing.sm,
                    vertical: AppDesignSpacing.xs,
                  ),
                  child: Row(
                    children: [
                      AppIconCircleButton(
                        icon: AppIcons.back,
                        semanticLabel: 'Back',
                        backgroundColor: Colors.transparent,
                        borderColor: null,
                        iconColor: AppDesignColors.textPrimary,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          l10n?.notificationsTitle ?? 'Notifications',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppDesignTypography.headlineSm,
                        ),
                      ),
                      if (unreadCount > 0)
                        AppButton(
                          label: l10n?.markAllRead ?? 'Mark all read',
                          variant: AppButtonVariant.ghost,
                          onPressed: () => unawaited(_cubit.markAllAsRead()),
                        ),
                    ],
                  ),
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: AppDesignColors.borderSubtle,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppDesignSpacing.screenHorizontal,
                    AppDesignSpacing.md12,
                    AppDesignSpacing.screenHorizontal,
                    AppDesignSpacing.sm,
                  ),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      AppCategoryChip(
                        label:
                            l10n?.notificationsFilterUnread(unreadCount) ??
                            'Unread ($unreadCount)',
                        selected: filter == NotificationFilter.unread,
                        onTap: () =>
                            _cubit.setFilter(NotificationFilter.unread),
                      ),
                      AppCategoryChip(
                        label:
                            l10n?.notificationsFilterAll(totalCount) ??
                            'All ($totalCount)',
                        selected: filter == NotificationFilter.all,
                        onTap: () => _cubit.setFilter(NotificationFilter.all),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: switch (state) {
                    NotificationsInitial() || NotificationsLoading() =>
                      ListView.separated(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppDesignSpacing.screenHorizontal,
                          vertical: AppDesignSpacing.sm,
                        ),
                        itemCount: 4,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppDesignSpacing.sm),
                        itemBuilder: (_, __) => const AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppSkeletonBox(width: 180, height: 14),
                              SizedBox(height: 8),
                              AppSkeletonBox(height: 12),
                              SizedBox(height: 6),
                              AppSkeletonBox(width: 90, height: 12),
                            ],
                          ),
                        ),
                      ),
                    NotificationsError(:final message) => AppErrorState(
                      message: UserErrorMessage.clean(message),
                      onRetry: () => unawaited(_cubit.refresh()),
                    ),
                    NotificationsLoaded(:final notifications, :final isLoadingMore) =>
                      notifications.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(
                                AppDesignSpacing.screenHorizontal,
                              ),
                              child: Center(
                                child: AppEmptyState(
                                  illustration:
                                      AppIllustrations.emptyNotifications,
                                  message: filter == NotificationFilter.unread
                                      ? (l10n?.notificationsEmptyTitle ??
                                          "You're all caught up")
                                      : (l10n?.notificationsEmptyAll ??
                                          'Alerts for stock, khata promises, and sync will appear here.'),
                                ),
                              ),
                            )
                          : RefreshIndicator(
                              color: AppDesignColors.primary,
                              onRefresh: _cubit.refresh,
                              child: ListView.separated(
                                controller: _scrollController,
                                padding: const EdgeInsets.fromLTRB(
                                  AppDesignSpacing.screenHorizontal,
                                  AppDesignSpacing.xs,
                                  AppDesignSpacing.screenHorizontal,
                                  AppDesignSpacing.lg,
                                ),
                                itemCount: notifications.length +
                                    (isLoadingMore ? 1 : 0),
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: AppDesignSpacing.sm),
                                itemBuilder: (_, index) {
                                  if (index >= notifications.length) {
                                    return const Padding(
                                      padding: EdgeInsets.all(12),
                                      child: AppSkeletonBox(height: 52),
                                    );
                                  }
                                  final item = notifications[index];
                                  final (icon, fg, bg) = _iconFor(item);
                                  return _NotificationItemCard(
                                    item: item,
                                    icon: icon,
                                    iconFg: fg,
                                    iconBg: bg,
                                    timeLabel: _relativeTime(item.createdAt),
                                    onTap: () {
                                      if (!item.isRead) {
                                        HapticFeedback.selectionClick();
                                        unawaited(_cubit.markAsRead(item.id));
                                      }
                                    },
                                  );
                                },
                              ),
                            ),
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NotificationItemCard extends StatelessWidget {
  const _NotificationItemCard({
    required this.item,
    required this.icon,
    required this.iconFg,
    required this.iconBg,
    required this.timeLabel,
    required this.onTap,
  });

  final NotificationModel item;
  final AppIcons icon;
  final Color iconFg;
  final Color iconBg;
  final String timeLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final unread = !item.isRead;
    return AppCard(
      onTap: onTap,
      backgroundColor: unread ? AppDesignColors.surfaceCard : AppDesignColors.canvas,
      borderColor: unread
          ? AppDesignColors.primary.withValues(alpha: 0.25)
          : null,
      padding: const EdgeInsets.all(AppDesignSpacing.md12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: AppIcon(
                icon,
                size: 18,
                color: iconFg,
                duotoneColor: AppDesignColors.surfaceCard,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppDesignTypography.labelMd,
                      ),
                    ),
                    if (unread)
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsetsDirectional.only(start: 6),
                        decoration: const BoxDecoration(
                          color: AppDesignColors.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
                if (item.message.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    item.message,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppDesignTypography.bodySm.copyWith(
                      color: AppDesignColors.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  timeLabel,
                  style: AppDesignTypography.bodySm
                      .copyWith(color: AppDesignColors.textTertiary)
                      .tnum,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
