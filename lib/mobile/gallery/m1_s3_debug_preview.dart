import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/sync/outbox_op.dart';
import 'package:frantend/core/sync/sync_engine.dart';
import 'package:frantend/core/sync/sync_status.dart';
import 'package:frantend/features/auth/data/models/user_model.dart';
import 'package:frantend/features/branches/domain/usecases/branches_usecases.dart';
import 'package:frantend/features/branches/presentation/cubit/branch_selector_cubit.dart';
import 'package:frantend/features/notifications/domain/usecases/notifications_usecases.dart';
import 'package:frantend/features/notifications/presentation/cubit/notifications_cubit.dart';
import 'package:frantend/features/subscription/data/subscription_status.dart';
import 'package:frantend/features/subscription/presentation/cubit/subscription_cubit.dart';
import 'package:frantend/mobile/features/access/mobile_no_access_page.dart';
import 'package:frantend/mobile/features/access/mobile_subscription_expired_page.dart';
import 'package:frantend/mobile/features/sync/mobile_sync_center_page.dart';
import 'package:frantend/mobile/gallery/m1_s2_debug_preview.dart';
import 'package:frantend/mobile/gallery/m2_s1_debug_preview.dart';
import 'package:frantend/mobile/shell/mobile_shell_page.dart';

/// Debug-only wrapper showing [MobileShellPage] with offline + expiry
/// banners and compact sync indicator (`3`).
class M1S3DebugBannersShellPreview extends StatefulWidget {
  const M1S3DebugBannersShellPreview({super.key});

  @override
  State<M1S3DebugBannersShellPreview> createState() =>
      _M1S3DebugBannersShellPreviewState();
}

class _M1S3DebugBannersShellPreviewState
    extends State<M1S3DebugBannersShellPreview> {
  static const _ownerUser = UserModel(
    id: 'owner-1',
    email: 'saeed@sehat.pk',
    name: 'Saeed Ahmed',
    role: 'owner',
    businessId: 'biz-1',
    branchId: 'b-main',
    businessSlug: 'Sehat Pharmacy',
  );

  late final BranchSelectorCubit _branchCubit;
  late final NotificationsCubit _notifCubit;
  late final SubscriptionCubit _subCubit;
  late final PreviewPosCubit _posCubit = createM0PreviewPosCubit();
  final SyncStatusSource _syncSource = const StubSyncStatusSource(
    SyncStatus(isOnline: false, pending: 3),
  );

  @override
  void initState() {
    super.initState();
    _branchCubit = BranchSelectorCubit(
      BranchesUseCases(const DebugPreviewBranchesRepo(true)),
      DebugPreviewAuthLocal(_ownerUser),
    )..startSession();

    _notifCubit = NotificationsCubit(
      getNotificationsUseCase: const GetNotificationsUseCase(
        DebugPreviewNotifRepo(),
      ),
      markNotificationsReadUseCase: const MarkNotificationsReadUseCase(
        DebugPreviewNotifRepo(),
      ),
      markAllNotificationsReadUseCase: const MarkAllNotificationsReadUseCase(
        DebugPreviewNotifRepo(),
      ),
      deleteNotificationUseCase: const DeleteNotificationUseCase(
        DebugPreviewNotifRepo(),
      ),
      checkNotificationAlertsUseCase: const CheckNotificationAlertsUseCase(
        DebugPreviewNotifRepo(),
      ),
      authLocalDataSource: DebugPreviewAuthLocal(_ownerUser),
    )..startSession();

    _subCubit = SubscriptionCubit(
      fetchStatus: () async => const SubscriptionStatus(
        status: 'active',
        planName: 'Standard',
        daysLeft: 3,
        contact: SubscriptionContact(
          phone: '+923001234567',
          whatsapp: '+923001234567',
        ),
      ),
    )..load();
  }

  @override
  void dispose() {
    _branchCubit.close();
    _notifCubit.close();
    _subCubit.close();
    _posCubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MobileShellPage(
      accessOverride: const UserAccess(role: 'owner'),
      userOverride: _ownerUser,
      branchSelectorCubit: _branchCubit,
      notificationsCubit: _notifCubit,
      subscriptionCubit: _subCubit,
      posCubit: _posCubit,
      syncStatusSource: _syncSource,
      initialGrid: false,
      onOpenSyncCenterOverride: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const M1S3DebugSyncCenterPreview(),
          ),
        );
      },
      onSignOut: () async {
        if (mounted) Navigator.of(context).pop();
        return null;
      },
    );
  }
}

/// Debug-only preview for [MobileSyncCenterPage] using real [OpDescriber] models.
class M1S3DebugSyncCenterPreview extends StatelessWidget {
  const M1S3DebugSyncCenterPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final t1 = now.subtract(const Duration(minutes: 4));
    final t2 = now.subtract(const Duration(minutes: 12));
    final t3 = now.subtract(const Duration(minutes: 25));

    final sampleOps = [
      OutboxOp(
        opId: 'op-1',
        type: OpTypes.saleCreate,
        payload: {
          'client_receipt_no': '#1042',
          'lines': [1, 2, 3],
        },
        status: OutboxStatus.pending,
        attempts: 0,
        createdAt: t1,
        occurredAt: t1.toIso8601String(),
      ),
      OutboxOp(
        opId: 'op-2',
        type: OpTypes.customerPayment,
        payload: {'amount': '5,000'},
        status: OutboxStatus.pending,
        attempts: 0,
        createdAt: t2,
        occurredAt: t2.toIso8601String(),
      ),
      OutboxOp(
        opId: 'op-3',
        type: OpTypes.expenseCreate,
        payload: {'amount': '450'},
        status: OutboxStatus.pending,
        attempts: 1,
        createdAt: t3,
        occurredAt: t3.toIso8601String(),
        nextAttemptAt: now.add(const Duration(minutes: 2)),
      ),
    ];

    return MobileSyncCenterPage(
      syncStatusSource: StubSyncStatusSource(
        SyncStatus(
          isOnline: true,
          pending: 3,
          failed: 1,
          lastSyncedAt: now.subtract(const Duration(minutes: 2)),
        ),
      ),
      engineStateOverride: SyncEngineState(
        syncing: false,
        lastSyncedAt: now.subtract(const Duration(minutes: 2)),
        lastError: 'Price changed on server',
      ),
      opsOverride: sampleOps,
      failedCountOverride: 1,
      onSyncNowOverride: () async {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      },
      onReviewFailed: () {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('1 failed item ready to retry in FailedItemsPage'),
            ),
          );
      },
    );
  }
}

/// Debug-only preview for [MobileSubscriptionExpiredPage].
class M1S3DebugSubscriptionExpiredPreview extends StatefulWidget {
  const M1S3DebugSubscriptionExpiredPreview({super.key});

  @override
  State<M1S3DebugSubscriptionExpiredPreview> createState() =>
      _M1S3DebugSubscriptionExpiredPreviewState();
}

class _M1S3DebugSubscriptionExpiredPreviewState
    extends State<M1S3DebugSubscriptionExpiredPreview> {
  late final SubscriptionCubit _cubit;

  @override
  void initState() {
    super.initState();
    _cubit = SubscriptionCubit(
      fetchStatus: () async => SubscriptionStatus(
        status: 'expired',
        planName: 'Standard',
        subscriptionEndsAt: DateTime.now().subtract(const Duration(days: 1)),
        contact: const SubscriptionContact(
          phone: '+923001234567',
          whatsapp: '+923001234567',
        ),
      ),
    )..load();
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MobileSubscriptionExpiredPage(
      cubit: _cubit,
      shopName: 'Sehat Pharmacy',
      onRefreshOverride: () async => false,
      onSignOut: () async {
        if (context.mounted) Navigator.of(context).pop();
      },
    );
  }
}

/// Debug-only preview for [MobileNoAccessPage].
class M1S3DebugNoAccessPreview extends StatelessWidget {
  const M1S3DebugNoAccessPreview({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      body: SafeArea(
        child: MobileNoAccessPage(
          sectionName: 'Reports & Dashboard',
          onGoHome: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }
}
