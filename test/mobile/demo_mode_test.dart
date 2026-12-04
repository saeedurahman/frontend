import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/constants/api_constants.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/api_error_parser.dart';
import 'package:frantend/core/error/app_error_mapper.dart';
import 'package:frantend/core/error/error_handler.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/router/route_guards.dart';
import 'package:frantend/core/storage/secure_storage.dart';
import 'package:frantend/core/sync/sync_config.dart';
import 'package:frantend/core/sync/sync_status.dart';
import 'package:frantend/mobile/features/auth/mobile_demo_types_page.dart';
import 'package:frantend/mobile/shell/mobile_banners.dart';
import 'package:frantend/mobile/widgets/app_icon.dart';

import '../helpers/demo_fakes.dart';

void main() {
  test('ApiConstants defaults to localhost in debug and has Railway live URL', () {
    expect(
      ApiConstants.liveBaseUrl,
      'https://sasbackend-production-da228f1a.up.railway.app/api/v1',
    );
    expect(ApiConstants.baseUrl, ApiConstants.debugDefaultBaseUrl);
  });

  test('demo_read_only error is parsed and mapped to friendly copy', () {
    final body = {
      'code': 'demo_read_only',
      'message': 'raw backend msg',
      'detail': 'raw backend msg',
    };
    expect(ApiErrorParser.code(body), 'demo_read_only');

    final failure = const ErrorHandler().mapStatus(403, body);
    expect(failure, isA<PermissionDeniedFailure>());
    expect(failure.code, 'demo_read_only');
    expect(failure.message, 'This is a demo, this action is disabled');

    final mapped = AppErrorMapper.map(failure);
    expect(mapped.title, 'Demo mode');
    expect(mapped.message, 'This is a demo, this action is disabled');

    expect(
      SyncErrorText.explain('demo_read_only'),
      'This is a demo, this action is disabled',
    );
  });

  test('AppIcons.forDemoKey resolves all 8 icon keys', () {
    expect(AppIcons.forDemoKey('pharmacy'), AppIcons.demoPharmacy);
    expect(AppIcons.forDemoKey('mart'), AppIcons.demoMart);
    expect(AppIcons.forDemoKey('bakery'), AppIcons.demoBakery);
    expect(AppIcons.forDemoKey('restaurant'), AppIcons.demoRestaurant);
    expect(AppIcons.forDemoKey('retail'), AppIcons.demoRetail);
    expect(AppIcons.forDemoKey('hardware'), AppIcons.demoHardware);
    expect(AppIcons.forDemoKey('wholesale'), AppIcons.demoWholesale);
    expect(AppIcons.forDemoKey('store'), AppIcons.demoStore);
  });

  testWidgets('MobileDemoTypesPage shows retry state when fetch fails',
      (tester) async {
    final repo = FakeDemoAuthRepository()
      ..typesResult = const Left(
        NetworkFailure(
          "Can't reach the server. Check the connection and try again.",
        ),
      );
    final guard = AuthGuard(SecureStorage(MemKeyStore()));
    final cubit = makeDemoAuthCubit(repo, guard);
    addTearDown(cubit.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppMobileTheme.light,
        home: MobileDemoTypesPage(
          authCubit: cubit,
          authRepository: repo,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No internet connection'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets(
      'MobileDemoTypesPage renders cards without overflow at 355dp..412dp & 1.3x',
      (tester) async {
    final repo = FakeDemoAuthRepository()..typesResult = Right(sampleDemoTypes());
    final guard = AuthGuard(SecureStorage(MemKeyStore()));
    final cubit = makeDemoAuthCubit(repo, guard);
    addTearDown(cubit.close);

    for (final width in [355.0, 360.0, 390.0, 412.0]) {
      for (final scale in [1.0, 1.3]) {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppMobileTheme.light,
            home: MediaQuery(
              data: MediaQueryData(
                size: Size(width, 800),
                textScaler: TextScaler.linear(scale),
              ),
              child: MobileDemoTypesPage(
                authCubit: cubit,
                authRepository: repo,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Choose your business'), findsOneWidget);
        expect(find.text('Pharmacy & Medical Store'), findsOneWidget);
        expect(find.text('20 items · 5 customers'), findsWidgets);
        expect(find.text('Preparing…'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('MobileShellBanners shows demo strip and Exit demo action',
      (tester) async {
    var exited = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppMobileTheme.light,
        home: Scaffold(
          body: MobileShellBanners(
            syncStatus: const SyncStatus(),
            isDemo: true,
            onExitDemo: () => exited = true,
          ),
        ),
      ),
    );

    expect(find.text('Demo mode, data resets daily'), findsOneWidget);
    expect(find.text('Exit demo'), findsOneWidget);
    await tester.tap(find.text('Exit demo'));
    expect(exited, isTrue);
  });
}
