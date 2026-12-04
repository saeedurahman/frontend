import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/platform/secure_key_store.dart';
import 'package:frantend/core/router/route_guards.dart';
import 'package:frantend/core/security/idle_lock_service.dart';
import 'package:frantend/core/storage/preferences_storage.dart';
import 'package:frantend/core/storage/secure_storage.dart';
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
import 'package:frantend/mobile/features/notifications/mobile_notifications_page.dart';
import 'package:frantend/mobile/shell/mobile_access_map.dart';
import 'package:frantend/mobile/shell/mobile_branch_selector_sheet.dart';
import 'package:frantend/mobile/shell/mobile_more_page.dart';
import 'package:frantend/mobile/shell/mobile_shell_page.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryKeyStore implements SecureKeyStore {
  final Map<String, String> _map = {};
  @override
  Future<void> delete(String key) async => _map.remove(key);
  @override
  Future<void> deleteAll() async => _map.clear();
  @override
  Future<String?> read(String key) async => _map[key];
  @override
  Future<void> write(String key, String value) async => _map[key] = value;
}

class _FakeAuthLocal implements AuthLocalDataSource {
  bool isDemo = false;

  @override
  Future<void> saveIsDemo(bool value) async => isDemo = value;

  @override
  Future<bool> getIsDemo() async => isDemo;

  _FakeAuthLocal(this.user);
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

class _FakeBranchesRepo implements BranchesRepository {
  _FakeBranchesRepo(this.branches);
  final List<BranchModel> branches;
  @override
  Future<Either<Failure, BranchModel>> getBranchById(String branchId) async =>
      Right(branches.firstWhere((b) => b.id == branchId));
  @override
  Future<Either<Failure, List<BranchModel>>> getBranches() async =>
      Right(branches);
}

class _FakeNotificationsRepo implements NotificationsRepository {
  List<NotificationModel> items = [
    NotificationModel(
      id: 'n-1',
      businessId: 'biz-1',
      notificationType: 'low_stock',
      channel: 'in_app',
      title: 'Low stock · Brufen Oral Syrup',
      body: '4 bottles left at Lahore Main',
      isRead: false,
      createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
    ),
    NotificationModel(
      id: 'n-2',
      businessId: 'biz-1',
      notificationType: 'khata_promise',
      channel: 'in_app',
      title: 'Khata promise due today',
      body: 'Al-Madina Pharmacy · Rs. 14,500',
      isRead: false,
      createdAt: DateTime.now().subtract(const Duration(hours: 1)),
    ),
    NotificationModel(
      id: 'n-3',
      businessId: 'biz-1',
      notificationType: 'shift_closed',
      channel: 'in_app',
      title: 'Shift closed cleanly',
      body: 'Yesterday Rs. 48,200',
      isRead: true,
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
  ];

  Failure? nextFailure;

  @override
  Future<Either<Failure, ({int expiry, int lowStock})>> checkAlerts() async =>
      const Right((expiry: 0, lowStock: 1));

  @override
  Future<Either<Failure, void>> deleteNotification(String id) async {
    items.removeWhere((n) => n.id == id);
    return const Right(null);
  }

  @override
  Future<Either<Failure, PaginatedNotificationsModel>> getNotifications({
    String? branchId,
    bool? isRead,
    String? notificationType,
    int skip = 0,
    int limit = 50,
  }) async {
    if (nextFailure != null) return Left(nextFailure!);
    final filtered = isRead == false
        ? items.where((n) => !n.isRead).toList()
        : List<NotificationModel>.from(items);
    return Right(
      PaginatedNotificationsModel(
        total: filtered.length,
        unreadCount: items.where((n) => !n.isRead).length,
        skip: skip,
        limit: limit,
        items: filtered,
      ),
    );
  }

  @override
  Future<Either<Failure, int>> markAllRead() async {
    final unread = items.where((n) => !n.isRead).length;
    items = items.map((n) => n.copyWith(isRead: true)).toList();
    return Right(unread);
  }

  @override
  Future<Either<Failure, int>> markRead(List<String> notificationIds) async {
    items = items
        .map((n) => notificationIds.contains(n.id) ? n.copyWith(isRead: true) : n)
        .toList();
    return Right(notificationIds.length);
  }
}

NotificationsCubit _makeNotifCubit(
  _FakeNotificationsRepo repo,
  UserModel user,
) =>
    NotificationsCubit(
      getNotificationsUseCase: GetNotificationsUseCase(repo),
      markNotificationsReadUseCase: MarkNotificationsReadUseCase(repo),
      markAllNotificationsReadUseCase: MarkAllNotificationsReadUseCase(repo),
      deleteNotificationUseCase: DeleteNotificationUseCase(repo),
      checkNotificationAlertsUseCase: CheckNotificationAlertsUseCase(repo),
      authLocalDataSource: _FakeAuthLocal(user),
    );

Widget _harness(
  Widget child, {
  double width = 390,
  double height = 844,
  double textScale = 1.0,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: Size(width, height),
      textScaler: TextScaler.linear(textScale),
      disableAnimations: true,
    ),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppMobileTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

void main() {
  test('MobileAccessMap gates tabs, home modes, bell, and More strictly by Perm.*', () {
    const owner = UserAccess(role: 'owner');
    expect(MobileAccessMap.visibleTabsFor(owner), AppMobileNavTab.values);
    expect(MobileAccessMap.visibleHomeModesFor(owner), MobileHomeMode.values);
    expect(MobileAccessMap.canViewNotifications(owner), isTrue);
    expect(MobileAccessMap.visibleMoreActionsFor(owner).length, 12);

    const cashier = UserAccess(
      role: 'cashier',
      permissionKeys: [
        Perm.salesCreate,
        Perm.salesView,
        Perm.productsView,
        Perm.shiftsView,
      ],
    );
    expect(
      MobileAccessMap.visibleTabsFor(cashier),
      [AppMobileNavTab.home, AppMobileNavTab.sales, AppMobileNavTab.more],
    );
    expect(
      MobileAccessMap.visibleHomeModesFor(cashier),
      [MobileHomeMode.sale],
    );
    expect(MobileAccessMap.canViewNotifications(cashier), isFalse);
    expect(
      MobileAccessMap.visibleMoreActionsFor(cashier),
      [
        MobileMoreAction.products,
        MobileMoreAction.cashRegister,
        MobileMoreAction.syncCenter,
        MobileMoreAction.printerSettings,
        MobileMoreAction.helpSupport,
      ],
    );

    // Non-owner with explicit permission keys receives exact granted tabs.
    const delegatedManager = UserAccess(
      role: 'manager',
      permissionKeys: [
        Perm.salesCreate,
        Perm.khataView,
        Perm.reportsView,
        Perm.notificationsView,
      ],
    );
    expect(
      MobileAccessMap.visibleTabsFor(delegatedManager),
      [
        AppMobileNavTab.home,
        AppMobileNavTab.khata,
        AppMobileNavTab.dashboard,
        AppMobileNavTab.more,
      ],
    );
    expect(MobileAccessMap.canViewNotifications(delegatedManager), isTrue);
  });

  testWidgets(
    'MobileShellPage shows Owner vs Cashier UI, opens Branch Selector, More, and Notifications',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = PreferencesStorage(await SharedPreferences.getInstance());
      final storage = SecureStorage(_MemoryKeyStore());
      final guard = AuthGuard(storage)..setAuthenticated(true);
      final lockService = IdleLockService(
        preferences: prefs,
        authChanges: guard,
        isAuthenticated: () => true,
      );

      const ownerUser = UserModel(
        id: 'owner-1',
        email: 'saeed@sehat.pk',
        name: 'Saeed Ahmed',
        role: 'owner',
        businessSlug: 'Sehat Pharmacy',
        branchId: 'b-main',
      );
      const branches = [
        BranchModel(id: 'b-main', businessId: 'biz-1', name: 'Lahore Main', isDefault: true),
        BranchModel(id: 'b-m2', businessId: 'biz-1', name: 'Model Town'),
      ];
      final branchCubit = BranchSelectorCubit(
        BranchesUseCases(_FakeBranchesRepo(branches)),
        _FakeAuthLocal(ownerUser),
      );
      await branchCubit.startSession();

      final notifRepo = _FakeNotificationsRepo();
      final notifCubit = _makeNotifCubit(notifRepo, ownerUser);
      await notifCubit.loadNotifications(reset: true);

      await tester.pumpWidget(
        _harness(
          MobileShellPage(
            accessOverride: const UserAccess(role: 'owner'),
            userOverride: ownerUser,
            branchSelectorCubit: branchCubit,
            notificationsCubit: notifCubit,
            syncStatusSource: const StubSyncStatusSource(
              SyncStatus(isOnline: true, pending: 3),
            ),
            idleLockService: lockService,
            preferencesStorage: prefs,
            initialGrid: false,
          ),
        ),
      );
      await tester.pump();

      // Owner top bar + 5 bottom tabs + 3 Home tabs + compact sync & bell badges.
      expect(find.text('Sehat Pharmacy · Lahore Main'), findsOneWidget);
      expect(find.byTooltip('3 waiting'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('Khata'), findsOneWidget);
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('Purchase'), findsOneWidget);

      // Open Branch Selector bottom sheet via green-tinted badge and via pill.
      await tester.tap(find.byKey(const Key('mobile_top_bar_brand_badge')));
      await tester.pumpAndSettle();
      expect(find.text('Switch branch'), findsOneWidget);
      await tester.tap(find.text('Model Town'));
      await tester.pumpAndSettle();
      expect(find.text('Sehat Pharmacy · Model Town'), findsOneWidget);

      await tester.tap(find.text('Sehat Pharmacy · Model Town'));
      await tester.pumpAndSettle();
      expect(find.text('Switch branch'), findsOneWidget);
      await tester.tap(find.text('Lahore Main'));
      await tester.pumpAndSettle();
      expect(find.text('Sehat Pharmacy · Lahore Main'), findsOneWidget);

      // Navigate to Notifications via Bell.
      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();
      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('Unread (2)'), findsOneWidget);
      await tester.tap(find.text('Mark all read'));
      await tester.pump();
      expect(find.text('Unread (0)'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();

      // Navigate to More menu and test Lock screen button.
      await tester.tap(find.text('More'));
      await tester.pump();
      expect(find.text('Saeed Ahmed'), findsOneWidget);
      expect(find.text('Cash Register & Shifts'), findsOneWidget);
      expect(find.text('Staff & Roles'), findsOneWidget);
      await tester.drag(find.byType(ListView).last, const Offset(0, -600));
      await tester.pump();
      await tester.tap(find.text('Lock screen'));
      expect(lockService.locked.value, isTrue);

      // Cashier shell omits Khata, Dashboard, Purchase, Customers, and Bell.
      const cashierUser = UserModel(
        id: 'cashier-1',
        email: 'bilal@sehat.pk',
        name: 'Bilal Ahmad',
        role: 'cashier',
        businessSlug: 'Sehat Pharmacy',
        permissionKeys: [
          Perm.salesCreate,
          Perm.salesView,
          Perm.productsView,
          Perm.shiftsView,
        ],
      );
      await tester.pumpWidget(
        _harness(
          MobileShellPage(
            accessOverride: UserAccess(
              role: cashierUser.role,
              permissionKeys: cashierUser.permissionKeys,
            ),
            userOverride: cashierUser,
            branchSelectorCubit: branchCubit,
            notificationsCubit: notifCubit,
            idleLockService: lockService,
            preferencesStorage: prefs,
            initialGrid: false,
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Khata'), findsNothing);
      expect(find.text('Dashboard'), findsNothing);
      expect(find.text('Purchase'), findsNothing);
      expect(find.byTooltip('Notifications'), findsNothing);

      lockService.dispose();
      await branchCubit.close();
      await notifCubit.close();
    },
  );

  testWidgets(
    'MobileNotificationsPage supports unread filter, empty state, and error retry',
    (tester) async {
      const ownerUser = UserModel(
        id: 'owner-1',
        email: 'saeed@sehat.pk',
        name: 'Saeed Ahmed',
        role: 'owner',
      );
      final repo = _FakeNotificationsRepo();
      final cubit = _makeNotifCubit(repo, ownerUser);
      await cubit.loadNotifications(reset: true);

      await tester.pumpWidget(
        _harness(MobileNotificationsPage(cubit: cubit, autoLoad: false)),
      );
      await tester.pump();

      expect(find.text('Low stock · Brufen Oral Syrup'), findsOneWidget);
      expect(
        tester.getCenter(find.text('Unread (2)')).dy,
        tester.getCenter(find.text('All (3)')).dy,
      );
      await tester.tap(find.text('Unread (2)'));
      await tester.pump();
      expect(find.text('Shift closed cleanly'), findsNothing);

      await tester.tap(find.text('Mark all read'));
      await tester.pump();
      expect(find.text("You're all caught up"), findsOneWidget);

      repo.nextFailure = const NetworkFailure('Offline');
      await cubit.refresh();
      await tester.pump();
      expect(find.text('Try Again'), findsOneWidget);

      await cubit.close();
    },
  );

  testWidgets(
    'M1-S2 zero RenderFlex overflow stress test across fractional 355..412dp widths and 1.0/1.3x',
    (tester) async {
      const widths = [355.0, 355.4, 360.0, 360.7, 390.0, 392.7, 412.0, 412.5];
      const scales = [1.0, 1.3];

      Future<void> check(
        String label,
        Widget child,
        double w,
        double h,
        double scale,
      ) async {
        tester.view.physicalSize = Size(w, h);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final errors = <FlutterErrorDetails>[];
        final prev = FlutterError.onError;
        FlutterError.onError = errors.add;
        try {
          await tester.pumpWidget(
            _harness(child, width: w, height: h, textScale: scale),
          );
          await tester.pump();
        } finally {
          FlutterError.onError = prev;
        }
        expect(
          errors,
          isEmpty,
          reason:
              '$label overflowed at width=$w, textScale=$scale: ${errors.map((e) => e.exceptionAsString()).join('\n')}',
        );
      }

      SharedPreferences.setMockInitialValues({});
      final prefs = PreferencesStorage(await SharedPreferences.getInstance());
      const ownerUser = UserModel(
        id: 'owner-1',
        email: 'saeed@sehat.pk',
        name: 'Saeed Ahmed',
        role: 'owner',
        businessSlug: 'Sehat Pharmacy',
        branchId: 'b-main',
      );
      const branches = [
        BranchModel(
          id: 'b-main',
          businessId: 'biz-1',
          name: 'Lahore Main',
          address: 'Gulberg III',
          isDefault: true,
        ),
        BranchModel(
          id: 'b-m2',
          businessId: 'biz-1',
          name: 'Model Town Branch',
          address: 'C-Block Market',
        ),
      ];
      final branchCubit = BranchSelectorCubit(
        BranchesUseCases(_FakeBranchesRepo(branches)),
        _FakeAuthLocal(ownerUser),
      );
      await branchCubit.startSession();
      final notifCubit = _makeNotifCubit(_FakeNotificationsRepo(), ownerUser);
      await notifCubit.loadNotifications(reset: true);

      for (final w in widths) {
        final h = w < 380 ? 640.0 : 844.0;
        for (final scale in scales) {
          await check(
            'MobileShellPage(Owner)',
            MobileShellPage(
              accessOverride: const UserAccess(role: 'owner'),
              userOverride: ownerUser,
              branchSelectorCubit: branchCubit,
              notificationsCubit: notifCubit,
              syncStatusSource: const StubSyncStatusSource(
                SyncStatus(isOnline: true, pending: 3),
              ),
              preferencesStorage: prefs,
              initialGrid: false,
            ),
            w,
            h,
            scale,
          );
          await check(
            'MobileShellPage(Cashier)',
            MobileShellPage(
              accessOverride: const UserAccess(
                role: 'cashier',
                permissionKeys: [
                  Perm.salesCreate,
                  Perm.salesView,
                  Perm.productsView,
                  Perm.shiftsView,
                ],
              ),
              userOverride: ownerUser,
              branchSelectorCubit: branchCubit,
              notificationsCubit: notifCubit,
              preferencesStorage: prefs,
              initialGrid: false,
            ),
            w,
            h,
            scale,
          );
          await check(
            'MobileBranchSelectorSheet',
            Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: Material(
                  color: AppDesignColors.surfaceCard,
                  child: MobileBranchSelectorSheet(
                    branchState: branchCubit.state,
                    onSelectBranch: (_) {},
                  ),
                ),
              ),
            ),
            w,
            h,
            scale,
          );
          await check(
            'MobileMorePage',
            Scaffold(
              body: MobileMorePage(
                userName: 'Saeed Ahmed',
                roleLabel: 'Owner · All permissions',
                access: const UserAccess(role: 'owner'),
                syncStatus: const SyncStatus(isOnline: true, pending: 3),
                onActionTap: (_) {},
                onLockScreen: () {},
                onSignOut: () {},
              ),
            ),
            w,
            h,
            scale,
          );
          await check(
            'MobileNotificationsPage',
            MobileNotificationsPage(cubit: notifCubit, autoLoad: false),
            w,
            h,
            scale,
          );
        }
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await branchCubit.close();
      await notifCubit.close();
    },
  );
}
