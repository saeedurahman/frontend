import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/sync/sync_status.dart';
import 'package:frantend/mobile/shell/mobile_access_map.dart';
import 'package:frantend/mobile/shell/mobile_coming_soon.dart';
import 'package:frantend/mobile/shell/mobile_more_page.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

Widget _app(Widget home, {double width = 390, double scale = 1.0}) =>
    MediaQuery(
      data: MediaQueryData(
        size: Size(width, 844),
        textScaler: TextScaler.linear(scale),
      ),
      child: MaterialApp(
        theme: AppMobileTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    );

void main() {
  test('the gated sections are exactly the M6+ ones not built yet', () {
    expect(MobileComingSoon.actions, {
      MobileMoreAction.cashRegister,
      MobileMoreAction.expenses,
      MobileMoreAction.reports,
      MobileMoreAction.staff,
      MobileMoreAction.printerSettings,
      MobileMoreAction.helpSupport,
    });
    for (final built in [
      MobileMoreAction.products,
      MobileMoreAction.inventory,
      MobileMoreAction.purchases,
      MobileMoreAction.suppliers,
      MobileMoreAction.subscription,
      MobileMoreAction.syncCenter,
    ]) {
      expect(MobileComingSoon.gates(built), isFalse, reason: built.name);
    }
  });

  testWidgets('More marks every gated row "Soon" and no other', (tester) async {
    String? opened;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: MobileMorePage(
            userName: 'Owner',
            roleLabel: 'Owner',
            access: const UserAccess(role: 'owner'),
            syncStatus: const SyncStatus(isOnline: true),
            onActionTap: (a) => opened = a.name,
            onLockScreen: () {},
            onSignOut: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final action in MobileMoreAction.values) {
      final soon = find.byKey(Key('more-soon-${action.name}'));
      if (MobileComingSoon.gates(action)) {
        await tester.scrollUntilVisible(soon, 200);
        expect(soon, findsOneWidget, reason: action.name);
      } else {
        expect(soon, findsNothing, reason: action.name);
      }
    }
    await tester.tap(find.text('Expenses'));
    expect(opened, 'expenses');
  });

  for (final width in [355.0, 360.0, 390.0, 412.0]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('Coming soon fits $width dp at ${scale}x and Back returns',
          (tester) async {
        await tester.pumpWidget(
          _app(
            Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => MobileComingSoon.open(
                      context,
                      title: 'Cash Register & Shifts',
                      icon: AppIcons.payCash,
                    ),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
            width: width,
            scale: scale,
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('mobile-coming-soon')), findsOneWidget);
        expect(find.text('Coming soon'), findsOneWidget);
        expect(
          find.text(
            'Cash Register & Shifts will be ready on your phone in an update.',
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const Key('mobile-coming-soon-back')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('mobile-coming-soon')), findsNothing);
      });
    }
  }
}
