import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/app_error_mapper.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/error/user_error_message.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/sync/outbox_op.dart';
import 'package:frantend/core/sync/sync_engine.dart';
import 'package:frantend/core/sync/sync_status.dart';
import 'package:frantend/features/subscription/data/subscription_status.dart';
import 'package:frantend/features/subscription/presentation/cubit/subscription_cubit.dart';
import 'package:frantend/mobile/features/access/mobile_no_access_page.dart';
import 'package:frantend/mobile/features/access/mobile_subscription_expired_page.dart';
import 'package:frantend/mobile/features/sync/mobile_sync_center_page.dart';
import 'package:frantend/mobile/gallery/m1_s3_debug_preview.dart';
import 'package:frantend/mobile/shell/mobile_banners.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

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
  test('AppErrorMapper turns Failures and raw Dio errors into clean mobile copy', () {
    final dioErr = DioException(
      requestOptions: RequestOptions(path: '/sync'),
      type: DioExceptionType.connectionError,
      error: 'SocketException: connection refused',
    );
    final mappedOffline = AppErrorMapper.map(dioErr);
    expect(mappedOffline.isOffline, isTrue);
    expect(mappedOffline.message, UserErrorMessage.offline);
    expect(mappedOffline.message.contains('DioException'), isFalse);

    final rateLimited = AppErrorMapper.map(
      const RateLimitFailure(retryAfterSeconds: 42),
    );
    expect(rateLimited.isRateLimited, isTrue);
    expect(rateLimited.retryAfterSeconds, 42);
    expect(rateLimited.actionLabel, 'Wait 42s');

    final permission = AppErrorMapper.map(const PermissionDeniedFailure());
    expect(permission.isPermissionError, isTrue);

    final validation = AppErrorMapper.map(
      const ValidationFailure('Invalid', {'phone': 'Enter valid phone'}),
    );
    expect(validation.message, 'Enter valid phone');

    final subGrace = AppErrorMapper.map(
      const SubscriptionFailure(
        message: 'Read-only grace period',
        code: SubscriptionFailure.codeGraceReadOnly,
      ),
    );
    expect(subGrace.isSubscriptionError, isTrue);
    expect(subGrace.title, 'Read-only mode');
  });

  testWidgets(
    'AppMobileTopBar keeps >= 60% width for shop+branch at 360dp with compact pending count',
    (tester) async {
      await tester.pumpWidget(
        _harness(
          Scaffold(
            body: AppMobileTopBar(
              shopName: 'Sehat Pharmacy',
              branchName: 'Lahore Main',
              syncState: AppSyncState.pending,
              pendingCount: 3,
              showNotifications: true,
              unreadNotificationCount: 3,
              showBranchChevron: true,
              onBranchTap: () {},
              onSyncTap: () {},
              onNotificationsTap: () {},
              onProfileTap: () {},
            ),
          ),
          width: 360,
          height: 800,
        ),
      );

      final switcherSize = tester.getSize(
        find.byKey(const Key('mobile_top_bar_branch_switcher')),
      );
      const innerBarWidth = 360.0 - (AppDesignSpacing.screenHorizontal * 2);
      expect(switcherSize.width / innerBarWidth, greaterThanOrEqualTo(0.60));
      expect(find.byTooltip('3 waiting'), findsOneWidget);
      expect(find.text('3 waiting'), findsNothing);
    },
  );

  testWidgets(
    'MobileShellBanners shows offline, expiry warning, and grace read-only banners',
    (tester) async {
      var syncTapped = false;
      var renewTapped = false;

      await tester.pumpWidget(
        _harness(
          Scaffold(
            body: MobileShellBanners(
              syncStatus: const SyncStatus(isOnline: false, pending: 2),
              subscriptionState: const SubscriptionState(
                status: SubscriptionStatus(status: 'active', daysLeft: 3),
              ),
              onOpenSyncCenter: () => syncTapped = true,
              onRenewTap: () => renewTapped = true,
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('mobile-offline-banner')), findsOneWidget);
      expect(find.byKey(const Key('mobile-banner-expiry')), findsOneWidget);
      expect(find.text('Subscription ends in 3 days'), findsOneWidget);

      await tester.tap(find.text('Review'));
      expect(syncTapped, isTrue);
      await tester.tap(find.text('Renew'));
      expect(renewTapped, isTrue);

      await tester.pumpWidget(
        _harness(
          Scaffold(
            body: MobileShellBanners(
              syncStatus: SyncStatus.idleOnline,
              subscriptionState: const SubscriptionState(
                status: SubscriptionStatus(status: 'grace', inGrace: true),
              ),
              onRenewTap: () {},
            ),
          ),
        ),
      );
      expect(find.byKey(const Key('mobile-offline-banner')), findsNothing);
      expect(find.byKey(const Key('mobile-banner-read-only')), findsOneWidget);
      expect(find.text('Read-only mode · Grace period'), findsOneWidget);
    },
  );

  testWidgets(
    'MobileSyncCenterPage lists pending OpDescriber rows, failed card, and Sync now',
    (tester) async {
      var syncCalls = 0;
      var reviewCalls = 0;
      final now = DateTime.now();

      await tester.pumpWidget(
        _harness(
          MobileSyncCenterPage(
            syncStatusSource: StubSyncStatusSource(
              SyncStatus(
                isOnline: true,
                pending: 1,
                failed: 1,
                lastSyncedAt: now.subtract(const Duration(minutes: 2)),
              ),
            ),
            engineStateOverride: SyncEngineState(
              lastSyncedAt: now.subtract(const Duration(minutes: 2)),
              lastError: 'Price changed on server',
            ),
            opsOverride: [
              OutboxOp(
                opId: 'op-1',
                type: OpTypes.saleCreate,
                payload: {
                  'client_receipt_no': '#1042',
                  'lines': [1, 2],
                },
                status: OutboxStatus.pending,
                attempts: 0,
                createdAt: now,
                occurredAt: now.toIso8601String(),
              ),
            ],
            failedCountOverride: 1,
            onSyncNowOverride: () async => syncCalls++,
            onReviewFailed: () => reviewCalls++,
          ),
        ),
      );

      expect(find.text('Sync Center'), findsOneWidget);
      expect(find.text('1 change waiting'), findsOneWidget);
      expect(find.text('1 item needs attention'), findsOneWidget);
      expect(find.text('Sale #1042'), findsOneWidget);

      await tester.tap(find.byKey(const Key('mobile-sync-review')));
      expect(reviewCalls, 1);

      await tester.tap(find.byKey(const Key('mobile-sync-now')));
      await tester.pump();
      expect(syncCalls, 1);
    },
  );

  testWidgets(
    'MobileSubscriptionExpiredPage & MobileNoAccessPage wire refresh, contact, sign out & home',
    (tester) async {
      final openedUris = <Uri>[];
      var signedOut = false;
      var refreshed = 0;
      var wentHome = false;

      final cubit = SubscriptionCubit(
        fetchStatus: () async => SubscriptionStatus(
          status: 'expired',
          planName: 'Standard',
          subscriptionEndsAt: DateTime(2026, 11, 28),
          contact: const SubscriptionContact(
            phone: '+923001234567',
            whatsapp: '+923001234567',
          ),
        ),
      );
      await cubit.load();

      await tester.pumpWidget(
        _harness(
          MobileSubscriptionExpiredPage(
            cubit: cubit,
            shopName: 'Sehat Pharmacy',
            openUrl: (uri) async {
              openedUris.add(uri);
              return true;
            },
            onRefreshOverride: () async {
              refreshed++;
              return false;
            },
            onSignOut: () async => signedOut = true,
          ),
        ),
      );

      expect(find.text('Your subscription has ended'), findsOneWidget);
      expect(find.text('Sehat Pharmacy'), findsOneWidget);

      await tester.tap(find.byKey(const Key('mobile-sub-whatsapp')));
      await tester.tap(find.byKey(const Key('mobile-sub-call')));
      expect(openedUris.length, 2);

      await tester.tap(find.byKey(const Key('mobile-sub-refresh')));
      await tester.pump();
      expect(refreshed, 1);

      await tester.tap(find.byKey(const Key('mobile-sub-signout')));
      expect(signedOut, isTrue);
      await cubit.close();

      await tester.pumpWidget(
        _harness(
          Scaffold(
            body: MobileNoAccessPage(
              sectionName: 'Reports & Dashboard',
              onGoHome: () => wentHome = true,
            ),
          ),
        ),
      );
      expect(find.text('No access'), findsOneWidget);
      expect(find.textContaining('Reports & Dashboard'), findsOneWidget);
      await tester.tap(find.byKey(const Key('mobile-no-access-home')));
      expect(wentHome, isTrue);
    },
  );

  testWidgets(
    'M1-S3 zero RenderFlex overflow stress test across fractional 355..412dp widths and 1.0/1.3x',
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
        final overflows = errors
            .where((e) => e.toString().contains('overflowed'))
            .toList();
        expect(
          overflows,
          isEmpty,
          reason: '$label overflowed at ${w}x$h @ ${scale}x: $overflows',
        );
      }

      for (final w in widths) {
        for (final scale in scales) {
          await check(
            'Banners Shell',
            const M1S3DebugBannersShellPreview(),
            w,
            scale > 1.0 && w <= 360 ? 640 : 800,
            scale,
          );
          await check(
            'Sync Center',
            const M1S3DebugSyncCenterPreview(),
            w,
            scale > 1.0 && w <= 360 ? 640 : 800,
            scale,
          );
          await check(
            'Subscription Expired',
            const M1S3DebugSubscriptionExpiredPreview(),
            w,
            scale > 1.0 && w <= 360 ? 640 : 800,
            scale,
          );
          await check(
            'No Access',
            const Scaffold(
              body: MobileNoAccessPage(sectionName: 'Reports & Dashboard'),
            ),
            w,
            scale > 1.0 && w <= 360 ? 640 : 800,
            scale,
          );
        }
      }
    },
  );
}
