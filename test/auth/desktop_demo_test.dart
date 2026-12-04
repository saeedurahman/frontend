import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/router/route_access_policy.dart';
import 'package:frantend/core/router/route_guards.dart';
import 'package:frantend/core/router/route_names.dart';
import 'package:frantend/core/storage/secure_storage.dart';
import 'package:frantend/features/auth/domain/entities/user.dart';
import 'package:frantend/features/auth/presentation/pages/demo_types_page.dart';
import 'package:frantend/shared/widgets/layout/demo_banner.dart';

import '../helpers/demo_fakes.dart';

Future<void> _desktop(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(home: page));
}

void main() {
  late FakeDemoAuthRepository repo;
  late AuthGuard guard;

  setUp(() {
    repo = FakeDemoAuthRepository()..typesResult = Right(sampleDemoTypes());
    guard = AuthGuard(SecureStorage(MemKeyStore()));
  });

  testWidgets('shows every demo business in a multi-column grid',
      (tester) async {
    final auth = makeDemoAuthCubit(repo, guard);
    addTearDown(auth.close);
    await _desktop(tester, DemoTypesPage(authCubit: auth, authRepository: repo));
    await tester.pumpAndSettle();

    expect(find.text('Choose your business'), findsOneWidget);
    final pharmacy = find.byKey(const Key('desktop-demo-pharmacy'));
    final mart = find.byKey(const Key('desktop-demo-mart_grocery'));
    expect(pharmacy, findsOneWidget);
    expect(mart, findsOneWidget);
    // A wide window lays the cards side by side, not in one column.
    expect(tester.getTopLeft(pharmacy).dy, tester.getTopLeft(mart).dy);
    expect(find.text('20 items · 5 customers'), findsNWidgets(3));
    expect(find.text('Preparing…'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hovering a ready card shows "Open demo" and a click cursor',
      (tester) async {
    final auth = makeDemoAuthCubit(repo, guard);
    addTearDown(auth.close);
    await _desktop(tester, DemoTypesPage(authCubit: auth, authRepository: repo));
    await tester.pumpAndSettle();

    double openOpacity(String type) => tester
        .widget<AnimatedOpacity>(
          find.descendant(
            of: find.byKey(Key('desktop-demo-$type')),
            matching: find.byType(AnimatedOpacity),
          ),
        )
        .opacity;

    MouseCursor cursorOf(String type) => tester
        .widget<MouseRegion>(
          find
              .descendant(
                of: find.byKey(Key('desktop-demo-$type')),
                matching: find.byType(MouseRegion),
              )
              .first,
        )
        .cursor;

    expect(openOpacity('pharmacy'), 0);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(
      tester.getCenter(find.byKey(const Key('desktop-demo-pharmacy'))),
    );
    await tester.pumpAndSettle();

    expect(openOpacity('pharmacy'), 1);
    expect(openOpacity('mart_grocery'), 0);
    expect(cursorOf('pharmacy'), SystemMouseCursors.click);

    // A card still being prepared is not offered: no hover, no click cursor.
    await mouse.moveTo(
      tester.getCenter(find.byKey(const Key('desktop-demo-bakery_sweets'))),
    );
    await tester.pumpAndSettle();
    expect(openOpacity('pharmacy'), 0);
    expect(cursorOf('bakery_sweets'), SystemMouseCursors.basic);
  });

  testWidgets('clicking a card signs in to that demo, once', (tester) async {
    final calls = <String>[];
    final gate = Completer<Either<Failure, User>>();
    repo.onStartDemo = (type) {
      calls.add(type);
      return gate.future;
    };
    var started = 0;
    final auth = makeDemoAuthCubit(repo, guard);
    addTearDown(auth.close);
    await _desktop(
      tester,
      DemoTypesPage(
        authCubit: auth,
        authRepository: repo,
        onDemoStarted: () async => started++,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('desktop-demo-pharmacy')));
    await tester.pump();
    expect(find.byKey(const Key('desktop-demo-starting')), findsOneWidget);
    expect(find.text('Setting up Sehat Pharmacy…'), findsOneWidget);
    // Not-ready cards and a second click do nothing.
    await tester.tap(
      find.byKey(const Key('desktop-demo-mart_grocery')),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(calls, ['pharmacy']);

    gate.complete(
      const Right(
        User(
          id: 'u-demo',
          email: 'demo@example.com',
          name: 'Demo Owner',
          role: 'owner',
          businessSlug: 'demo-pharmacy',
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(started, 1);
    expect(guard.isDemo, isTrue);
  });

  testWidgets('a failed sign-in shows why and lets the user pick again',
      (tester) async {
    repo.onStartDemo = (_) async => const Left(
          NetworkFailure(
            "Can't reach the server. Check the connection and try again.",
          ),
        );
    var started = 0;
    final auth = makeDemoAuthCubit(repo, guard);
    addTearDown(auth.close);
    await _desktop(
      tester,
      DemoTypesPage(
        authCubit: auth,
        authRepository: repo,
        onDemoStarted: () async => started++,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('desktop-demo-pharmacy')));
    await tester.pumpAndSettle();
    expect(started, 0);
    expect(find.byKey(const Key('desktop-demo-starting')), findsNothing);
    expect(find.textContaining("Can't reach the server"), findsOneWidget);
    expect(guard.isDemo, isFalse);
  });

  testWidgets('a failed list load offers Try again', (tester) async {
    repo.typesResult = const Left(
      NetworkFailure(
        "Can't reach the server. Check the connection and try again.",
      ),
    );
    final auth = makeDemoAuthCubit(repo, guard);
    addTearDown(auth.close);
    await _desktop(tester, DemoTypesPage(authCubit: auth, authRepository: repo));
    await tester.pumpAndSettle();

    expect(find.text("Can't load the demo businesses"), findsOneWidget);
    repo.typesResult = Right(sampleDemoTypes());
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('desktop-demo-pharmacy')), findsOneWidget);
  });

  testWidgets('the demo strip shows only in a demo and Exit demo exits',
      (tester) async {
    var exits = 0;
    final exiting = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DemoBanner(
            guard: guard,
            onExit: () {
              exits++;
              return exiting.future;
            },
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('demo-banner')), findsNothing);

    guard.setDemo(true);
    await tester.pump();
    expect(find.text('Demo mode, data resets daily'), findsOneWidget);

    await tester.tap(find.byKey(const Key('demo-banner-exit')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('demo-banner-exit')));
    await tester.pump();
    expect(exits, 1);

    exiting.complete();
    guard.setDemo(false);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('demo-banner')), findsNothing);
  });

  test('/login/demo is public, and skipped once signed in', () {
    String? redirect(String location, {required bool signedIn}) =>
        RouteAccessPolicy.redirect(
          location: location,
          isAuthenticated: signedIn,
          isSubscriptionBlocked: false,
          access: const UserAccess(role: 'owner'),
          isKitchenOnly: false,
          homeRoute: RouteNames.dashboard,
        );

    expect(RouteNames.demo, '/login/demo');
    expect(redirect(RouteNames.demo, signedIn: false), isNull);
    expect(redirect(RouteNames.demo, signedIn: true), RouteNames.dashboard);
  });
}
