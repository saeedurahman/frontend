import 'package:dartz/dartz.dart' show Either, Right;
import 'package:flutter/material.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/sync/sync_status.dart';
import 'package:frantend/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:frantend/features/auth/data/models/user_model.dart';
import 'package:frantend/features/branches/domain/repositories/branches_repository.dart';
import 'package:frantend/features/branches/domain/usecases/branches_usecases.dart';
import 'package:frantend/features/branches/presentation/cubit/branch_selector_cubit.dart';
import 'package:frantend/features/notifications/data/models/notification_model.dart';
import 'package:frantend/features/notifications/data/models/paginated_notifications_model.dart';
import 'package:frantend/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:frantend/features/notifications/domain/usecases/notifications_usecases.dart';
import 'package:frantend/features/notifications/presentation/cubit/notifications_cubit.dart';
import 'package:frantend/features/settings/data/models/branch_model.dart';
import 'package:frantend/mobile/gallery/m2_s1_debug_preview.dart';
import 'package:frantend/mobile/shell/mobile_shell_page.dart';

/// Debug-only wrapper for launching real [MobileShellPage] with sample Owner
/// or Cashier permissions, branches, sync state, and notifications on device.
class M1S2DebugShellPreview extends StatefulWidget {
  const M1S2DebugShellPreview({super.key, required this.asOwner});

  final bool asOwner;

  @override
  State<M1S2DebugShellPreview> createState() => _M1S2DebugShellPreviewState();
}

class _M1S2DebugShellPreviewState extends State<M1S2DebugShellPreview> {
  late final UserModel _user;
  late final UserAccess _access;
  late final BranchSelectorCubit _branchCubit;
  late final NotificationsCubit _notifCubit;
  late final PreviewPosCubit _posCubit;
  late final SyncStatusSource _syncSource;

  @override
  void initState() {
    super.initState();
    _user = widget.asOwner
        ? const UserModel(
            id: 'owner-1',
            email: 'saeed@sehat.pk',
            name: 'Saeed Ahmed',
            role: 'owner',
            businessId: 'biz-1',
            branchId: 'b-main',
            businessSlug: 'Sehat Pharmacy',
          )
        : const UserModel(
            id: 'cashier-1',
            email: 'bilal@sehat.pk',
            name: 'Bilal Ahmad',
            role: 'cashier',
            businessId: 'biz-1',
            branchId: 'b-counter2',
            businessSlug: 'Sehat Pharmacy',
            permissionKeys: [
              Perm.salesCreate,
              Perm.salesView,
              Perm.productsView,
              Perm.shiftsView,
              Perm.notificationsView,
            ],
          );

    _access = UserAccess(
      role: _user.role,
      roles: _user.roles,
      permissionKeys: _user.permissionKeys,
    );

    _branchCubit = BranchSelectorCubit(
      BranchesUseCases(DebugPreviewBranchesRepo(widget.asOwner)),
      DebugPreviewAuthLocal(_user),
    )..startSession();

    _notifCubit = NotificationsCubit(
      getNotificationsUseCase: const GetNotificationsUseCase(DebugPreviewNotifRepo()),
      markNotificationsReadUseCase:
          const MarkNotificationsReadUseCase(DebugPreviewNotifRepo()),
      markAllNotificationsReadUseCase:
          const MarkAllNotificationsReadUseCase(DebugPreviewNotifRepo()),
      deleteNotificationUseCase:
          const DeleteNotificationUseCase(DebugPreviewNotifRepo()),
      checkNotificationAlertsUseCase:
          const CheckNotificationAlertsUseCase(DebugPreviewNotifRepo()),
      authLocalDataSource: DebugPreviewAuthLocal(_user),
    )..startSession();

    _syncSource = StubSyncStatusSource(
      widget.asOwner
          ? const SyncStatus(isOnline: true, pending: 3)
          : SyncStatus.idleOnline,
    );
    _posCubit = createM0PreviewPosCubit();
  }

  @override
  void dispose() {
    _branchCubit.close();
    _notifCubit.close();
    _posCubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MobileShellPage(
      accessOverride: _access,
      userOverride: _user,
      branchSelectorCubit: _branchCubit,
      notificationsCubit: _notifCubit,
      posCubit: _posCubit,
      syncStatusSource: _syncSource,
      initialGrid: false,
      onSignOut: () async {
        if (mounted) Navigator.of(context).pop();
        return null;
      },
    );
  }
}

class DebugPreviewAuthLocal implements AuthLocalDataSource {
  bool isDemo = false;

  @override
  Future<void> saveIsDemo(bool value) async => isDemo = value;

  @override
  Future<bool> getIsDemo() async => isDemo;

  DebugPreviewAuthLocal(this.user);
  final UserModel user;

  @override
  Future<void> cacheUser(UserModel u) async {}

  @override
  Future<void> clearSession() async {}

  @override
  Future<UserModel?> getCachedUser() async => user;

  @override
  Future<bool> hasSession() async => true;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
    String? tenantId,
    String? userId,
  }) async {}
}

class DebugPreviewBranchesRepo implements BranchesRepository {
  const DebugPreviewBranchesRepo(this.multi);
  final bool multi;

  static const _branches = [
    BranchModel(
      id: 'b-main',
      businessId: 'biz-1',
      name: 'Lahore Main',
      address: 'Gulberg III',
      isDefault: true,
    ),
    BranchModel(
      id: 'b-counter2',
      businessId: 'biz-1',
      name: 'Model Town Branch',
      address: 'C-Block Market',
    ),
    BranchModel(
      id: 'b-johar',
      businessId: 'biz-1',
      name: 'Johar Town Express',
      address: 'G1 Market',
    ),
  ];

  @override
  Future<Either<Failure, BranchModel>> getBranchById(String branchId) async {
    return Right(
      _branches.firstWhere((b) => b.id == branchId, orElse: () => _branches[1]),
    );
  }

  @override
  Future<Either<Failure, List<BranchModel>>> getBranches() async {
    return Right(multi ? _branches : [_branches[1]]);
  }
}

class DebugPreviewNotifRepo implements NotificationsRepository {
  const DebugPreviewNotifRepo();

  @override
  Future<Either<Failure, ({int expiry, int lowStock})>> checkAlerts() async =>
      const Right((expiry: 0, lowStock: 1));

  @override
  Future<Either<Failure, void>> deleteNotification(String id) async =>
      const Right(null);

  @override
  Future<Either<Failure, PaginatedNotificationsModel>> getNotifications({
    String? branchId,
    bool? isRead,
    String? notificationType,
    int skip = 0,
    int limit = 50,
  }) async {
    final now = DateTime.now();
    final items = [
      NotificationModel(
        id: 'n-1',
        businessId: 'biz-1',
        notificationType: 'low_stock',
        channel: 'in_app',
        title: 'Low stock · Brufen Oral Syrup',
        body: '4 bottles left at Lahore Main',
        isRead: false,
        createdAt: now.subtract(const Duration(minutes: 5)),
      ),
      NotificationModel(
        id: 'n-2',
        businessId: 'biz-1',
        notificationType: 'khata_promise',
        channel: 'in_app',
        title: 'Khata promise due today',
        body: 'Al-Madina Pharmacy · Rs. 14,500',
        isRead: false,
        createdAt: now.subtract(const Duration(hours: 1)),
      ),
      NotificationModel(
        id: 'n-3',
        businessId: 'biz-1',
        notificationType: 'sync_alert',
        channel: 'in_app',
        title: '1 offline sale needs attention',
        body: 'Review price conflict in Sync Center',
        isRead: false,
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      NotificationModel(
        id: 'n-4',
        businessId: 'biz-1',
        notificationType: 'shift_closed',
        channel: 'in_app',
        title: 'Shift closed cleanly · Counter 2',
        body: 'Bilal Ahmad · Yesterday Rs. 48,200',
        isRead: true,
        createdAt: now.subtract(const Duration(days: 1)),
      ),
    ];
    final filtered = isRead == false
        ? items.where((i) => !i.isRead).toList()
        : items;
    return Right(
      PaginatedNotificationsModel(
        total: filtered.length,
        unreadCount: items.where((i) => !i.isRead).length,
        skip: skip,
        limit: limit,
        items: filtered,
      ),
    );
  }

  @override
  Future<Either<Failure, int>> markAllRead() async => const Right(3);

  @override
  Future<Either<Failure, int>> markRead(List<String> notificationIds) async =>
      Right(notificationIds.length);
}
