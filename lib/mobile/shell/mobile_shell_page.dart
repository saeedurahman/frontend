import 'dart:async';

import 'package:frantend/core/data_changes/data_change_bus.dart';
import 'package:frantend/core/offline/local_catalog.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/brand/app_brand.dart';
import 'package:frantend/core/connectivity/connectivity_probe.dart';
import 'package:frantend/mobile/features/cash_register/mobile_cash_register_page.dart';
import 'package:frantend/mobile/features/expenses/mobile_expenses_page.dart';
import 'package:frantend/mobile/features/inventory/mobile_inventory_page.dart';
import 'package:frantend/mobile/features/purchases/mobile_purchase_orders_page.dart';
import 'package:frantend/mobile/features/suppliers/mobile_suppliers_list_page.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/network/dio_client.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/router/route_guards.dart';
import 'package:frantend/core/security/idle_lock_service.dart';
import 'package:frantend/core/session/access_cubit.dart';
import 'package:frantend/core/session/session_services.dart';
import 'package:frantend/core/storage/preferences_storage.dart';
import 'package:frantend/core/sync/sync_status.dart';
import 'package:frantend/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:frantend/features/auth/data/models/user_model.dart';
import 'package:frantend/features/branches/presentation/cubit/branch_selector_cubit.dart';
import 'package:frantend/features/branches/presentation/cubit/branch_selector_state.dart';
import 'package:frantend/features/customers/presentation/cubit/customers_list_cubit.dart';
import 'package:frantend/features/dashboard/data/datasources/dashboard_remote_datasource.dart';
import 'package:frantend/features/dashboard/domain/usecases/get_dashboard_summary_usecase.dart';
import 'package:frantend/features/inventory/data/expiry_report.dart';
import 'package:frantend/features/khata/data/khata_repository.dart';
import 'package:frantend/features/khata/domain/khata_events.dart';
import 'package:frantend/features/khata/presentation/cubit/khata_hub_cubit.dart';
import 'package:frantend/features/notifications/presentation/cubit/notifications_cubit.dart';
import 'package:frantend/features/notifications/presentation/cubit/notifications_state.dart';
import 'package:frantend/features/pos/presentation/cubit/customer_picker_cubit.dart';
import 'package:frantend/features/pos/presentation/cubit/pos_cubit.dart';
import 'package:frantend/features/reports/data/datasources/reports_remote_datasource.dart';
import 'package:frantend/features/sales/presentation/cubit/sales_list_cubit.dart';
import 'package:frantend/features/sales/presentation/cubit/sales_list_state.dart';
import 'package:frantend/features/suppliers/presentation/cubit/suppliers_list_cubit.dart';
import 'package:frantend/features/subscription/presentation/contact_launcher.dart';
import 'package:frantend/features/subscription/presentation/cubit/subscription_cubit.dart';
import 'package:frantend/mobile/features/access/mobile_no_access_page.dart';
import 'package:frantend/mobile/features/dashboard/mobile_dashboard_cubit.dart';
import 'package:frantend/mobile/features/dashboard/mobile_dashboard_view.dart';
import 'package:frantend/mobile/features/home/mobile_home_view.dart';
import 'package:frantend/mobile/features/khata/mobile_khata_hub_view.dart';
import 'package:frantend/mobile/features/notifications/mobile_notifications_page.dart';
import 'package:frantend/mobile/features/products/mobile_products_list_page.dart';
import 'package:frantend/mobile/features/sales/mobile_sales_tab_view.dart';
import 'package:frantend/mobile/features/sync/mobile_sync_center_page.dart';
import 'package:frantend/mobile/shell/mobile_access_map.dart';
import 'package:frantend/mobile/shell/mobile_banners.dart';
import 'package:frantend/mobile/shell/mobile_branch_selector_sheet.dart';
import 'package:frantend/mobile/shell/mobile_coming_soon.dart';
import 'package:frantend/mobile/shell/mobile_more_page.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:frantend/shared/widgets/layout/sign_out_flow.dart'
    show pendingWorkMessage;

/// Production permission-driven mobile shell for Pak Khata.
/// Renders top bar (shop + branch chip, live sync indicator, bell), active
/// module body, and permission-filtered bottom navigation.
class MobileShellPage extends StatefulWidget {
  const MobileShellPage({
    super.key,
    this.accessOverride,
    this.userOverride,
    this.branchSelectorCubit,
    this.notificationsCubit,
    this.subscriptionCubit,
    this.posCubit,
    this.customersCubit,
    this.suppliersCubit,
    this.customerPickerCubit,
    this.salesListCubit,
    this.khataHubCubit,
    this.dashboardCubit,
    this.syncStatusSource,
    this.idleLockService,
    this.preferencesStorage,
    this.onSignOut,
    this.onOpenDebugGallery,
    this.onOpenSyncCenterOverride,
    this.initialGrid,
    this.isDemoOverride,
    this.onExitDemoOverride,
  });

  final UserAccess? accessOverride;
  final UserModel? userOverride;
  final BranchSelectorCubit? branchSelectorCubit;
  final NotificationsCubit? notificationsCubit;
  final SubscriptionCubit? subscriptionCubit;
  final PosCubit? posCubit;
  final CustomersListCubit? customersCubit;
  final SuppliersListCubit? suppliersCubit;
  final CustomerPickerCubit? customerPickerCubit;
  final SalesListCubit? salesListCubit;
  final KhataHubCubit? khataHubCubit;
  final MobileDashboardCubit? dashboardCubit;
  final SyncStatusSource? syncStatusSource;
  final IdleLockService? idleLockService;
  final PreferencesStorage? preferencesStorage;
  final Future<String?> Function()? onSignOut;
  final VoidCallback? onOpenDebugGallery;
  final VoidCallback? onOpenSyncCenterOverride;
  final bool? initialGrid;
  final bool? isDemoOverride;
  final Future<void> Function()? onExitDemoOverride;

  @override
  State<MobileShellPage> createState() => _MobileShellPageState();
}

class _MobileShellPageState extends State<MobileShellPage> {
  AppMobileNavTab _activeTab = AppMobileNavTab.home;
  UserModel? _cachedUser;
  String? _signOutError;
  bool _signingOut = false;
  bool _exitingDemo = false;

  late final BranchSelectorCubit? _branchCubit =
      widget.branchSelectorCubit ??
      (sl.isRegistered<BranchSelectorCubit>()
          ? sl<BranchSelectorCubit>()
          : null);
  late final NotificationsCubit? _notifCubit =
      widget.notificationsCubit ??
      (sl.isRegistered<NotificationsCubit>() ? sl<NotificationsCubit>() : null);
  late final SubscriptionCubit? _subscriptionCubit =
      widget.subscriptionCubit ??
      (sl.isRegistered<SubscriptionCubit>() ? sl<SubscriptionCubit>() : null);
  late final PosCubit? _ownedPosCubit =
      widget.posCubit == null && sl.isRegistered<PosCubit>()
      ? sl<PosCubit>()
      : null;
  late final CustomersListCubit? _ownedCustomersCubit =
      widget.customersCubit == null && sl.isRegistered<CustomersListCubit>()
      ? sl<CustomersListCubit>()
      : null;
  late final SuppliersListCubit? _ownedSuppliersCubit =
      widget.suppliersCubit == null && sl.isRegistered<SuppliersListCubit>()
      ? sl<SuppliersListCubit>()
      : null;
  late final SalesListCubit? _ownedSalesListCubit =
      widget.salesListCubit == null && sl.isRegistered<SalesListCubit>()
      ? sl<SalesListCubit>()
      : null;
  late final KhataHubCubit? _ownedKhataHubCubit =
      widget.khataHubCubit == null && sl.isRegistered<KhataRepository>()
      ? KhataHubCubit(
          sl<KhataRepository>(),
          branchId: _branchCubit?.state.selectedBranchId,
          probe: sl.isRegistered<ConnectivityProbe>()
              ? sl<ConnectivityProbe>()
              : null,
        )
      : null;
  late final MobileDashboardCubit? _ownedDashboardCubit =
      widget.dashboardCubit == null &&
          sl.isRegistered<GetDashboardSummaryUseCase>() &&
          sl.isRegistered<DashboardRemoteDataSource>() &&
          sl.isRegistered<ReportsRemoteDataSource>() &&
          sl.isRegistered<DioClient>() &&
          sl.isRegistered<KhataEvents>()
      ? MobileDashboardCubit(
          getDashboardSummary: sl<GetDashboardSummaryUseCase>(),
          dashboardRemote: sl<DashboardRemoteDataSource>(),
          reportsRemote: sl<ReportsRemoteDataSource>(),
          loadExpiryReport: ({required int withinDays, String? branchId}) =>
              ExpiryReportApi(
                sl<DioClient>().dio,
              ).load(withinDays: withinDays, branchId: branchId),
          khataEvents: sl<KhataEvents>(),
          probe: sl.isRegistered<ConnectivityProbe>()
              ? sl<ConnectivityProbe>()
              : null,
          initialAccess: _resolveAccess(),
          initialBranchId: _branchCubit?.state.selectedBranchId,
        )
      : null;

  PosCubit? get _posCubit => widget.posCubit ?? _ownedPosCubit;
  CustomersListCubit? get _customersCubit =>
      widget.customersCubit ?? _ownedCustomersCubit;
  SuppliersListCubit? get _suppliersCubit =>
      widget.suppliersCubit ?? _ownedSuppliersCubit;
  SalesListCubit? get _salesListCubit =>
      widget.salesListCubit ?? _ownedSalesListCubit;
  KhataHubCubit? get _khataHubCubit =>
      widget.khataHubCubit ?? _ownedKhataHubCubit;
  MobileDashboardCubit? get _dashboardCubit =>
      widget.dashboardCubit ?? _ownedDashboardCubit;

  late final SyncStatusSource _syncSource =
      widget.syncStatusSource ??
      (sl.isRegistered<SyncStatusSource>()
          ? sl<SyncStatusSource>()
          : const StubSyncStatusSource());

  /// The business name from the pulled settings, for a signed-in user whose
  /// cached profile lacks it.
  String? _pulledBusinessName;
  StreamSubscription<DataChange>? _settingsSub;
  StreamSubscription<BranchSelectorState>? _branchSub;
  String? _followedBranch;

  /// The branch can change without a tap here: it is resolved after the shell
  /// is up, or replaced when the one remembered is gone. Every tab reads for
  /// the branch the top bar names.
  void _followBranch(String? branchId) {
    if (!mounted || branchId == null || branchId == _followedBranch) return;
    _followedBranch = branchId;
    final pos = _posCubit;
    if (pos != null) unawaited(pos.switchBranch(branchId));
    final khata = _khataHubCubit;
    if (khata != null) unawaited(khata.onBranchChanged(branchId));
    final dashboard = _dashboardCubit;
    if (dashboard != null) unawaited(dashboard.followBranch(branchId));
    final sales = _salesListCubit;
    // A list not opened yet reads the branch when it starts.
    if (sales != null && sales.state is! SalesListInitial) {
      sales.applyBranchFilter(branchId);
    }
  }

  /// What the top bar calls the shop: its name ("Sehat Pharmacy Demo"),
  /// never the sign-in code ("demo-pharmacy") unless nothing else is known.
  String _shopName() {
    String? clean(String? v) => v?.trim().isNotEmpty == true ? v!.trim() : null;
    final name = clean(_cachedUser?.businessName) ?? clean(_pulledBusinessName);
    if (name != null) return name;
    // The signed-in user is read from the device a moment after the first
    // frame: show nothing rather than a label that is replaced at once.
    if (!_userRead) return '';
    return clean(_cachedUser?.businessSlug) ?? AppBrand.current.shortName;
  }

  /// The cached user has been read (or was given).
  bool _userRead = false;

  Future<void> _readPulledBusinessName() async {
    if (!sl.isRegistered<LocalCatalog>()) return;
    try {
      final settings = await sl<LocalCatalog>().settings();
      final name = settings?['business_name']?.toString().trim();
      if (mounted &&
          name != null &&
          name.isNotEmpty &&
          name != _pulledBusinessName) {
        setState(() => _pulledBusinessName = name);
      }
    } catch (_) {
      // The top bar keeps whatever name it has.
    }
  }

  @override
  void initState() {
    super.initState();
    _cachedUser = widget.userOverride;
    if (widget.userOverride == null) {
      unawaited(_readPulledBusinessName());
      // The settings row arrives with the first download.
      _settingsSub = DataChangeBus.instance.changes
          .where((c) => c.topics.contains(DataTopic.taxRates))
          .listen((_) => unawaited(_readPulledBusinessName()));
    }
    if (_cachedUser == null && sl.isRegistered<AuthLocalDataSource>()) {
      unawaited(
        sl<AuthLocalDataSource>()
            .getCachedUser()
            .then<UserModel?>((user) => user, onError: (_) => null)
            .then((user) {
              if (!mounted) return;
              setState(() {
                _userRead = true;
                if (user != null) _cachedUser = user;
              });
            }),
      );
    } else {
      _userRead = true;
    }
    if (_ownedPosCubit != null) {
      unawaited(_ownedPosCubit.init());
    }
    _followedBranch = _branchCubit?.state.selectedBranchId;
    _branchSub = _branchCubit?.stream.listen(
      (state) => _followBranch(state.selectedBranchId),
    );
  }

  @override
  void dispose() {
    unawaited(_settingsSub?.cancel());
    unawaited(_branchSub?.cancel());
    unawaited(_ownedPosCubit?.close() ?? Future<void>.value());
    unawaited(_ownedCustomersCubit?.close() ?? Future<void>.value());
    unawaited(_ownedSuppliersCubit?.close() ?? Future<void>.value());
    unawaited(_ownedSalesListCubit?.close() ?? Future<void>.value());
    unawaited(_ownedKhataHubCubit?.close() ?? Future<void>.value());
    unawaited(_ownedDashboardCubit?.close() ?? Future<void>.value());
    super.dispose();
  }

  UserAccess _resolveAccess() {
    if (widget.accessOverride != null) return widget.accessOverride!;
    if (sl.isRegistered<AccessCubit>()) {
      final live = sl<AccessCubit>().state.access;
      if (live != UserAccess.none) return live;
    }
    if (sl.isRegistered<AuthGuard>()) {
      final guarded = sl<AuthGuard>().access;
      if (guarded != UserAccess.none) return guarded;
    }
    final user = _cachedUser;
    if (user == null) return UserAccess.none;
    return UserAccess(
      role: user.role,
      roles: user.roles,
      permissionKeys: user.permissionKeys,
    );
  }

  AppSyncState _mapSyncState(SyncStatus status) => switch (status.kind) {
    SyncStatusKind.online => AppSyncState.allSynced,
    SyncStatusKind.offline => AppSyncState.offline,
    SyncStatusKind.syncing => AppSyncState.syncing,
    SyncStatusKind.pending => AppSyncState.pending,
    SyncStatusKind.failed => AppSyncState.failed,
  };

  Future<void> _handleSignOut() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context: context,
      title: l10n?.signOutConfirmTitle ?? 'Sign out?',
      message:
          l10n?.signOutConfirmMessage ??
          'You can sign back in with your phone or PIN.',
      confirmLabel: l10n?.moreSignOut ?? 'Sign out',
      destructive: true,
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _signingOut = true;
      _signOutError = null;
    });
    String? blockedMsg;
    if (widget.onSignOut != null) {
      blockedMsg = await widget.onSignOut!();
    } else {
      final blocked = await SessionServices.logout();
      if (blocked != null) blockedMsg = pendingWorkMessage(blocked);
    }
    if (!mounted) return;
    setState(() {
      _signingOut = false;
      _signOutError = blockedMsg;
    });
  }

  Future<void> _handleExitDemo() async {
    if (_exitingDemo) return;
    setState(() => _exitingDemo = true);
    try {
      if (widget.onExitDemoOverride != null) {
        await widget.onExitDemoOverride!();
      } else {
        await SessionServices.exitDemo();
      }
    } finally {
      if (mounted) setState(() => _exitingDemo = false);
    }
  }

  void _handleMoreAction(MobileMoreAction action) {
    if (action == MobileMoreAction.products) {
      unawaited(MobileProductsListPage.open(context, access: _resolveAccess()));
      return;
    }
    if (action == MobileMoreAction.inventory) {
      unawaited(MobileInventoryPage.open(context, access: _resolveAccess()));
      return;
    }
    if (action == MobileMoreAction.purchases) {
      unawaited(
        MobilePurchaseOrdersPage.open(context, access: _resolveAccess()),
      );
      return;
    }
    if (action == MobileMoreAction.suppliers) {
      unawaited(
        MobileSuppliersListPage.open(context, access: _resolveAccess()),
      );
      return;
    }
    if (action == MobileMoreAction.cashRegister) {
      unawaited(
        MobileCashRegisterPage.open(context, access: _resolveAccess()),
      );
      return;
    }
    if (action == MobileMoreAction.expenses) {
      unawaited(MobileExpensesPage.open(context, access: _resolveAccess()));
      return;
    }
    if (action == MobileMoreAction.syncCenter) {
      _openSyncCenter();
      return;
    }
    if (action == MobileMoreAction.subscription) {
      _showSubscriptionSheet(
        _subscriptionCubit?.state ?? const SubscriptionState(),
      );
      return;
    }
    final name = switch (action) {
      MobileMoreAction.products => 'Products & Catalog',
      MobileMoreAction.inventory => 'Inventory & Stock',
      MobileMoreAction.purchases => 'Purchase Orders',
      MobileMoreAction.suppliers => 'Suppliers',
      MobileMoreAction.cashRegister => 'Cash Register & Shifts',
      MobileMoreAction.expenses => 'Expenses',
      MobileMoreAction.reports => 'Reports & Exports',
      MobileMoreAction.staff => 'Staff & Roles',
      MobileMoreAction.subscription => 'Subscription & Plan',
      MobileMoreAction.syncCenter => 'Sync Center',
      MobileMoreAction.printerSettings => 'Printer & Settings',
      MobileMoreAction.helpSupport => 'Help & Support',
    };
    // Sections from Phase M6 on that are not built and tested on a phone.
    if (MobileComingSoon.gates(action)) {
      unawaited(
        MobileComingSoon.open(
          context,
          title: name,
          icon: MobileMoreActionVisuals.iconOf(action),
        ),
      );
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('$name opens in the next section')),
      );
  }

  void _openSyncCenter() {
    if (widget.onOpenSyncCenterOverride != null) {
      widget.onOpenSyncCenterOverride!();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MobileSyncCenterPage(syncStatusSource: _syncSource),
      ),
    );
  }

  Future<void> _showSubscriptionSheet(SubscriptionState subState) async {
    final call = ContactLinks.call(subState.contact);
    final whatsapp = ContactLinks.whatsapp(subState.contact);
    final planName = subState.status?.planName ?? 'Standard';
    final statusText = subState.isGraceReadOnly
        ? 'Read-only grace period'
        : subState.daysLeft != null
        ? '${subState.daysLeft} days remaining'
        : (subState.status?.status ?? 'Active');

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppDesignColors.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppDesignSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Subscription & Plan',
                style: AppDesignTypography.headlineSm,
              ),
              const SizedBox(height: AppDesignSpacing.xs),
              Text(
                '$planName · $statusText',
                style: AppDesignTypography.bodyMd.copyWith(
                  color: AppDesignColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppDesignSpacing.md),
              if (whatsapp != null || call != null)
                Row(
                  children: [
                    if (whatsapp != null)
                      Expanded(
                        child: AppButton(
                          label: 'WhatsApp',
                          leadingIcon: AppIcons.whatsapp,
                          variant: AppButtonVariant.primary,
                          onPressed: () =>
                              unawaited(defaultUrlOpener(whatsapp)),
                        ),
                      ),
                    if (whatsapp != null && call != null)
                      const SizedBox(width: AppDesignSpacing.sm),
                    if (call != null)
                      Expanded(
                        child: AppButton(
                          label: 'Call support',
                          leadingIcon: AppIcons.phone,
                          variant: AppButtonVariant.secondary,
                          onPressed: () => unawaited(defaultUrlOpener(call)),
                        ),
                      ),
                  ],
                )
              else
                Text(
                  'Contact support to renew your subscription.',
                  style: AppDesignTypography.bodySm.copyWith(
                    color: AppDesignColors.textSecondary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _openNotifications() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MobileNotificationsPage(
          cubit: _notifCubit,
          autoLoad: widget.notificationsCubit == null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final access = _resolveAccess();
    final visibleTabs = MobileAccessMap.visibleTabsFor(access);
    final currentTab = visibleTabs.contains(_activeTab)
        ? _activeTab
        : visibleTabs.first;
    final showBell = MobileAccessMap.canViewNotifications(access);
    final shopName = _shopName();

    return StreamBuilder<SyncStatus>(
      initialData: _syncSource.current,
      stream: _syncSource.changes,
      builder: (context, syncSnap) {
        final syncStatus = syncSnap.data ?? _syncSource.current;
        Widget buildWithBranch(BranchSelectorState resolvedBranchState) {
          Widget buildWithNotif(NotificationsState notifState) {
            final unreadCount = switch (notifState) {
              NotificationsLoaded(:final unreadCount) => unreadCount,
              _ => 0,
            };
            Widget buildScaffold(SubscriptionState subState) {
              return Scaffold(
                backgroundColor: AppDesignColors.canvas,
                body: SafeArea(
                  bottom: false,
                  child: Column(
                    children: [
                      AppMobileTopBar(
                        shopName: shopName,
                        branchName: resolvedBranchState.selectedBranchName,
                        syncState: _mapSyncState(syncStatus),
                        pendingCount: syncStatus.failed > 0
                            ? syncStatus.failed
                            : syncStatus.pending,
                        showNotifications: showBell,
                        unreadNotificationCount: unreadCount,
                        hasUnreadNotifications: unreadCount > 0,
                        showBranchChevron: resolvedBranchState.canSwitch,
                        onBranchTap:
                            resolvedBranchState.canSwitch &&
                                _branchCubit != null
                            ? () => showMobileBranchSelectorSheet(
                                context: context,
                                branchState: resolvedBranchState,
                                // Every tab follows the selector.
                                onSelectBranch: _branchCubit.selectBranch,
                              )
                            : null,
                        onSyncTap: _openSyncCenter,
                        onNotificationsTap: showBell
                            ? _openNotifications
                            : null,
                        onProfileTap: () =>
                            setState(() => _activeTab = AppMobileNavTab.more),
                      ),
                      MobileShellBanners(
                        syncStatus: syncStatus,
                        subscriptionState: subState,
                        isDemo:
                            widget.isDemoOverride ??
                            (sl.isRegistered<AuthGuard>() &&
                                sl<AuthGuard>().isDemo),
                        exitingDemo: _exitingDemo,
                        onExitDemo: () => unawaited(_handleExitDemo()),
                        onOpenSyncCenter: _openSyncCenter,
                        onRenewTap: () => _showSubscriptionSheet(subState),
                      ),
                      Expanded(
                        child: IndexedStack(
                          index: visibleTabs
                              .indexOf(currentTab)
                              .clamp(0, visibleTabs.length - 1),
                          children: [
                            for (final tab in visibleTabs)
                              _buildTabBody(
                                tab,
                                access,
                                visibleTabs,
                                syncStatus,
                                resolvedBranchState.selectedBranchName,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                bottomNavigationBar: AppBottomNavBar(
                  activeTab: currentTab,
                  visibleTabs: visibleTabs,
                  onSelect: (tab) => setState(() => _activeTab = tab),
                ),
              );
            }

            if (_subscriptionCubit == null) {
              return buildScaffold(const SubscriptionState());
            }
            return BlocBuilder<SubscriptionCubit, SubscriptionState>(
              bloc: _subscriptionCubit,
              builder: (context, subState) => buildScaffold(subState),
            );
          }

          if (_notifCubit == null) {
            return buildWithNotif(const NotificationsInitial());
          }
          return BlocBuilder<NotificationsCubit, NotificationsState>(
            bloc: _notifCubit,
            builder: (context, notifState) => buildWithNotif(notifState),
          );
        }

        if (_branchCubit == null) {
          return buildWithBranch(const BranchSelectorState());
        }
        return BlocBuilder<BranchSelectorCubit, BranchSelectorState>(
          bloc: _branchCubit,
          builder: (context, branchState) => buildWithBranch(branchState),
        );
      },
    );
  }

  Widget _buildTabBody(
    AppMobileNavTab tab,
    UserAccess access,
    List<AppMobileNavTab> visibleTabs,
    SyncStatus syncStatus,
    String branchName,
  ) {
    if (!visibleTabs.contains(tab)) {
      return MobileNoAccessPage(
        onGoHome: () => setState(() => _activeTab = AppMobileNavTab.home),
      );
    }
    switch (tab) {
      case AppMobileNavTab.home:
        return MobileHomeContent(
          permittedModes: MobileAccessMap.visibleHomeModesFor(access),
          posCubit: _posCubit,
          customersCubit: _customersCubit,
          suppliersCubit: _suppliersCubit,
          autoInitCubits: widget.posCubit == null,
          initialGrid: widget.initialGrid,
          preferences: widget.preferencesStorage,
          counterName: branchName,
          branchId:
              widget.branchSelectorCubit?.state.selectedBranchId ??
              (_branchCubit?.state.selectedBranchId),
          userAccess: access,
          customerPickerCubit: widget.customerPickerCubit,
          onViewSalesHistory: visibleTabs.contains(AppMobileNavTab.sales)
              ? () => setState(() => _activeTab = AppMobileNavTab.sales)
              : null,
        );
      case AppMobileNavTab.more:
        final userName = _cachedUser?.name.isNotEmpty == true
            ? _cachedUser!.name
            : 'Shop user';
        final roleLabel = access.isOwner
            ? 'Owner · All permissions'
            : '${_cachedUser?.role ?? 'Staff'} · ${access.permissionKeys.length} permissions';
        return MobileMorePage(
          userName: userName,
          roleLabel: roleLabel,
          access: access,
          syncStatus: syncStatus,
          branchSummary: branchName,
          isSigningOut: _signingOut,
          signOutError: _signOutError,
          onActionTap: _handleMoreAction,
          onLockScreen: () {
            final service =
                widget.idleLockService ??
                (sl.isRegistered<IdleLockService>()
                    ? sl<IdleLockService>()
                    : null);
            service?.lock();
          },
          onSignOut: () => unawaited(_handleSignOut()),
          onOpenDebugGallery: !kReleaseMode ? widget.onOpenDebugGallery : null,
        );
      case AppMobileNavTab.khata:
        final khataCubit = _khataHubCubit;
        if (khataCubit != null) {
          return MobileKhataHubView(
            cubit: khataCubit,
            autoLoad: widget.khataHubCubit == null,
            userAccess: access,
          );
        }
        return _ModuleComingSoonView(
          illustration: AppIllustrations.emptyLedger,
          title: 'Khata Ledger',
          subtitle:
              'Sign in with a shop account to view customer and supplier khata.',
          onGoHome: () => setState(() => _activeTab = AppMobileNavTab.home),
        );
      case AppMobileNavTab.dashboard:
        final dashCubit = _dashboardCubit;
        if (dashCubit != null) {
          return MobileDashboardView(
            cubit: dashCubit,
            access: access,
            autoLoad: widget.dashboardCubit == null,
            branches: _branchCubit?.state.availableBranches ?? const [],
            canSwitchBranch: _branchCubit?.state.canSwitch ?? false,
            onOpenKhata: visibleTabs.contains(AppMobileNavTab.khata)
                ? (type) {
                    unawaited(
                      _khataHubCubit?.setTab(type) ?? Future<void>.value(),
                    );
                    setState(() => _activeTab = AppMobileNavTab.khata);
                  }
                : null,
            onNewSale: visibleTabs.contains(AppMobileNavTab.home)
                ? () => setState(() => _activeTab = AppMobileNavTab.home)
                : null,
            onViewSales: visibleTabs.contains(AppMobileNavTab.sales)
                ? () => setState(() => _activeTab = AppMobileNavTab.sales)
                : null,
            onOpenSyncCenter: _openSyncCenter,
            onSelectBranch: (branchId) {
              if (branchId != null) _branchCubit?.selectBranch(branchId);
            },
          );
        }
        return _ModuleComingSoonView(
          illustration: AppIllustrations.emptyCatalog,
          title: 'Shop Dashboard',
          subtitle: 'Sign in with a shop account to view your dashboard.',
          onGoHome: () => setState(() => _activeTab = AppMobileNavTab.home),
        );
      case AppMobileNavTab.sales:
        final salesCubit = _salesListCubit;
        if (salesCubit != null) {
          return MobileSalesTabView(
            cubit: salesCubit,
            autoInit: widget.salesListCubit == null,
          );
        }
        return _ModuleComingSoonView(
          illustration: AppIllustrations.emptyCatalog,
          title: 'Sales History',
          subtitle:
              'Sign in with a shop account to view synced and pending sales.',
          onGoHome: () => setState(() => _activeTab = AppMobileNavTab.home),
        );
    }
  }
}

class _ModuleComingSoonView extends StatelessWidget {
  const _ModuleComingSoonView({
    required this.illustration,
    required this.title,
    required this.subtitle,
    required this.onGoHome,
  });

  final AppIllustrations illustration;
  final String title;
  final String subtitle;
  final VoidCallback onGoHome;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
      child: Center(
        child: AppEmptyState(
          illustration: illustration,
          message: '$title · $subtitle',
          actionLabel: 'Back to Home',
          onAction: onGoHome,
        ),
      ),
    );
  }
}
