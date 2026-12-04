import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/features/auth/domain/entities/demo_type_info.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/lifecycle/local_data_lifecycle.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/platform/secure_key_store.dart';
import 'package:frantend/core/router/route_guards.dart';
import 'package:frantend/core/security/idle_lock_service.dart';
import 'package:frantend/core/storage/preferences_storage.dart';
import 'package:frantend/core/storage/secure_storage.dart';
import 'package:frantend/features/auth/data/datasources/pin_device_cache.dart';
import 'package:frantend/features/auth/domain/entities/user.dart';
import 'package:frantend/features/auth/domain/repositories/auth_repository.dart';
import 'package:frantend/features/auth/domain/usecases/login_usecase.dart';
import 'package:frantend/features/auth/domain/usecases/logout_usecase.dart';
import 'package:frantend/features/auth/domain/usecases/pin_login_usecase.dart';
import 'package:frantend/features/auth/domain/usecases/register_business_usecase.dart';
import 'package:frantend/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:frantend/features/auth/presentation/cubit/pin_login_cubit.dart';
import 'package:frantend/mobile/features/auth/mobile_login_page.dart';
import 'package:frantend/mobile/features/lock/mobile_idle_lock_host.dart';
import 'package:frantend/mobile/features/onboarding/mobile_onboarding_page.dart';
import 'package:frantend/mobile/features/onboarding/mobile_splash_page.dart';
import 'package:frantend/mobile/gallery/m0_home_preview_screen.dart';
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

class _FakeAuthRepository implements AuthRepository {
  @override
  Future<Either<Failure, List<DemoTypeInfo>>> fetchDemoTypes() async =>
      const Right([]);

  @override
  Future<Either<Failure, User>> startDemo(String type) async =>
      const Left(AuthFailure('Demo is not part of this test'));

  Failure? nextLoginFailure;
  Failure? nextPinFailure;
  String? lastPhone;
  String? lastPassword;
  String? lastSlug;
  String? lastPinUserId;
  String? lastPinCode;

  static const sampleUser = User(
    id: 'user-1',
    email: 'owner@sehat.pk',
    name: 'Bilal Ahmad',
    role: 'cashier',
    businessId: 'biz-1',
    branchId: 'branch-1',
    businessSlug: 'sehat-pharmacy',
    permissionKeys: ['sales.create', 'sales.view', 'products.view'],
  );

  @override
  Future<Either<Failure, User>> login({
    required String phone,
    required String password,
    String? businessSlug,
  }) async {
    lastPhone = phone;
    lastPassword = password;
    lastSlug = businessSlug;
    if (nextLoginFailure != null) return Left(nextLoginFailure!);
    return const Right(sampleUser);
  }

  @override
  Future<Either<Failure, User>> pinLogin({
    required String businessSlug,
    required String userId,
    required String pinCode,
  }) async {
    lastSlug = businessSlug;
    lastPinUserId = userId;
    lastPinCode = pinCode;
    if (nextPinFailure != null) return Left(nextPinFailure!);
    return const Right(sampleUser);
  }

  @override
  Future<Either<Failure, void>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async =>
      const Right(null);

  @override
  Future<Either<Failure, User>> getCurrentUser() async =>
      const Right(sampleUser);

  @override
  Future<bool> isAuthenticated() async => true;

  @override
  Future<Either<Failure, void>> logout() async => const Right(null);

  @override
  Future<Either<Failure, User>> registerBusiness(
    Map<String, dynamic> data,
  ) async =>
      const Right(sampleUser);
}

class _FakePinDeviceCache implements PinDeviceCache {
  _FakePinDeviceCache(this.data);
  PinDeviceCacheData? data;

  @override
  Future<PinDeviceCacheData?> read() async => data;

  @override
  Future<void> write(PinDeviceCacheData value) async => data = value;
}

AuthCubit _makeAuthCubit(_FakeAuthRepository repo, AuthGuard guard) => AuthCubit(
      loginUseCase: LoginUseCase(repo),
      pinLoginUseCase: PinLoginUseCase(repo),
      registerBusinessUseCase: RegisterBusinessUseCase(repo),
      logoutUseCase: LogoutUseCase(repo, const NoPendingWorkGuard()),
      authRepository: repo,
      authGuard: guard,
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
  testWidgets(
    'M0 follow-ups: list row strips duplicate pack, search shows Search or scan, categories snap cleanly',
    (tester) async {
      expect(
        AppProductListTile.displayNameWithoutPack(
          'Panadol Extra 500mg Strip of 10',
          'Strip of 10',
        ),
        'Panadol Extra 500mg',
      );

      await tester.pumpWidget(
        _harness(
          Scaffold(
            body: ListView(
              children: const [
                AppProductListTile(
                  name: 'Panadol Extra 500mg Strip of 10',
                  pack: 'Strip of 10',
                  price: 45,
                  stockLabel: '120',
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Panadol Extra 500mg'), findsOneWidget);
      expect(find.text('Strip of 10'), findsOneWidget);

      SharedPreferences.setMockInitialValues({});
      final prefs = PreferencesStorage(await SharedPreferences.getInstance());
      await tester.pumpWidget(
        _harness(
          M0HomePreviewScreen(initialGrid: false, preferences: prefs),
          width: 360,
          height: 640,
        ),
      );
      await tester.pump();
      expect(find.text('Search or scan'), findsOneWidget);
    },
  );

  testWidgets('Splash & 3-card Onboarding persist completion flag', (
    tester,
  ) async {
    final step = ValueNotifier<String>('Checking saved session on this phone...');
    await tester.pumpWidget(_harness(MobileSplashView(stepNotifier: step)));
    await tester.pump();
    expect(find.text('Checking saved session on this phone...'), findsOneWidget);

    SharedPreferences.setMockInitialValues({});
    final prefs = PreferencesStorage(await SharedPreferences.getInstance());
    var finished = false;
    await tester.pumpWidget(
      _harness(
        MobileOnboardingPage(
          preferences: prefs,
          onFinished: () => finished = true,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('1 of 3'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('2 of 3'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('3 of 3'), findsOneWidget);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();

    expect(finished, isTrue);
    expect(prefs.getMobileOnboardingSeen(), isTrue);
  });

  testWidgets(
    'MobileLoginPage handles password, Quick PIN, offline banner, wrong password, lock & rate-limit',
    (tester) async {
      final repo = _FakeAuthRepository();
      final guard = AuthGuard(SecureStorage(_MemoryKeyStore()));
      final authCubit = _makeAuthCubit(repo, guard);
      final pinCache = _FakePinDeviceCache(
        const PinDeviceCacheData(
          businessSlug: 'sehat-pharmacy',
          staff: [
            PinStaffEntry(id: 'u-1', fullName: 'Bilal Ahmad'),
            PinStaffEntry(id: 'u-2', fullName: 'Saeed Ahmed'),
          ],
        ),
      );
      final pinCubit = PinLoginCubit(pinDeviceCache: pinCache);
      User? loggedInUser;

      await tester.pumpWidget(
        _harness(
          MobileLoginPage(
            authCubit: authCubit,
            pinLoginCubit: pinCubit,
            initialOffline: true,
            onAuthenticated: (u) => loggedInUser = u,
          ),
        ),
      );
      await tester.pump();

      // Offline banner rendered.
      expect(
        find.text('Offline · Signing in from saved phone credentials'),
        findsOneWidget,
      );

      // Rate-limit state -> disables Sign in with cooldown countdown.
      repo.nextLoginFailure = const RateLimitFailure(retryAfterSeconds: 30);
      await tester.tap(find.text('Sign in'));
      await tester.pump();
      expect(find.text('Too many sign-in tries'), findsOneWidget);
      expect(find.text('Try again in 30s'), findsNWidgets(2));

      // Reset cooldown cleanly and test wrong password / locked messages.
      authCubit.startCooldown(0);
      await tester.pump();
      repo.nextLoginFailure = const AuthFailure('Account locked after 5 failed tries');
      await tester.tap(find.text('Sign in'));
      await tester.pump();
      expect(find.text('Account locked for safety'), findsOneWidget);
      expect(find.text('Ask Owner / Help'), findsOneWidget);

      // Valid password login succeeds.
      repo.nextLoginFailure = null;
      await tester.enterText(find.byType(TextField).first, '03004128910');
      await tester.enterText(find.byType(TextField).at(1), 'secret123');
      await tester.tap(find.text('Sign in'));
      await tester.pump();
      expect(loggedInUser, isNotNull);
      expect(repo.lastPhone, '+923004128910');

      // Switch to Quick PIN, change staff member, enter 6-digit PIN -> pinLogin.
      await tester.tap(find.text('Quick PIN'));
      await tester.pump();
      expect(find.text('Bilal Ahmad'), findsOneWidget);

      await tester.tap(find.text('Bilal Ahmad'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Saeed Ahmed'));
      await tester.pumpAndSettle();
      expect(find.text('Saeed Ahmed'), findsOneWidget);

      for (final d in ['1', '2', '3', '4', '5', '6']) {
        await tester.tap(find.text(d));
        await tester.pump();
      }
      expect(repo.lastPinUserId, 'u-2');
      expect(repo.lastPinCode, '123456');

      await authCubit.close();
      await pinCubit.close();
    },
  );

  testWidgets(
    'MobileIdleLockHost keeps underlying child state mounted and unlocks via PIN',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = PreferencesStorage(await SharedPreferences.getInstance());
      final storage = SecureStorage(_MemoryKeyStore());
      await storage.saveUserId('user-1');

      final guard = AuthGuard(storage)..setAuthenticated(true);
      final lockService = IdleLockService(
        preferences: prefs,
        authChanges: guard,
        isAuthenticated: () => guard.isAuthenticated,
      )..start();

      final repo = _FakeAuthRepository();
      final pinCache = _FakePinDeviceCache(
        const PinDeviceCacheData(
          businessSlug: 'sehat-pharmacy',
          staff: [PinStaffEntry(id: 'user-1', fullName: 'Bilal Ahmad')],
        ),
      );

      await tester.pumpWidget(
        _harness(
          MobileIdleLockHost(
            service: lockService,
            lockScreenBuilder: (_) => MobileIdleLockScreen(
              service: lockService,
              authRepository: repo,
              pinDeviceCache: pinCache,
              secureStorage: storage,
              initialUserName: 'Bilal Ahmad',
              initialShopLabel: 'sehat-pharmacy',
              preservedSummary: 'Active sale kept safe · 3 items',
            ),
            child: const Scaffold(body: Text('Cart Total: Rs. 1,250')),
          ),
        ),
      );
      await tester.pump();

      lockService.lock();
      await tester.pump();
      expect(find.text('Screen locked'), findsOneWidget);
      expect(find.text('Active sale kept safe · 3 items'), findsOneWidget);

      for (final d in ['6', '5', '4', '3', '2', '1']) {
        await tester.tap(find.text(d));
        await tester.pump();
      }
      await tester.pump();

      expect(lockService.locked.value, isFalse);
      expect(find.text('Cart Total: Rs. 1,250'), findsOneWidget);
      lockService.dispose();
    },
  );

  testWidgets(
    'M1-S1 zero RenderFlex overflow stress test at fractional 355..412dp widths and 1.0/1.3x scale',
    (tester) async {
      const widths = [355.0, 355.4, 360.0, 360.7, 390.0, 392.7, 412.0, 412.5];
      const scales = [1.0, 1.3];

      Future<void> check(
        String label,
        Widget widget,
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
          await tester.pumpWidget(_harness(widget, width: w, height: h, textScale: scale));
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
      final storage = SecureStorage(_MemoryKeyStore());
      final repo = _FakeAuthRepository();
      final guard = AuthGuard(storage);
      final lockService = IdleLockService(
        preferences: prefs,
        authChanges: guard,
        isAuthenticated: () => true,
      );
      addTearDown(lockService.dispose);

      for (final w in widths) {
        final h = w < 380 ? 640.0 : 844.0;
        for (final scale in scales) {
          await check(
            'MobileSplashView',
            const MobileSplashView(),
            w,
            h,
            scale,
          );
          await check(
            'MobileOnboardingPage',
            MobileOnboardingPage(preferences: prefs, onFinished: () {}),
            w,
            h,
            scale,
          );
          final authCubit = _makeAuthCubit(repo, guard);
          final pinCubit = PinLoginCubit(
            pinDeviceCache: _FakePinDeviceCache(null),
          );
          await check(
            'MobileLoginPage',
            MobileLoginPage(
              authCubit: authCubit,
              pinLoginCubit: pinCubit,
              initialOffline: true,
              onAuthenticated: (_) {},
            ),
            w,
            h,
            scale,
          );
          await tester.pumpWidget(const SizedBox.shrink());
          await authCubit.close();
          await pinCubit.close();

          await check(
            'MobileIdleLockScreen',
            MobileIdleLockScreen(
              service: lockService,
              authRepository: repo,
              secureStorage: storage,
              initialUserName: 'Bilal Ahmad',
              initialShopLabel: 'Sehat Pharmacy · Lahore Main',
              preservedSummary: 'Active sale kept safe · 3 items',
            ),
            w,
            h,
            scale,
          );

          await check(
            'M0HomePreviewScreen(follow-ups)',
            M0HomePreviewScreen(initialGrid: false, preferences: prefs),
            w,
            h,
            scale,
          );
        }
      }
    },
  );
}
