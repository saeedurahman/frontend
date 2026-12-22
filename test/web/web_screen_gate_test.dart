import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/shared/widgets/layout/web_screen_gate.dart';

Widget _host({required Size size, required bool enabled, Widget? child}) {
  return MediaQuery(
    data: MediaQueryData(size: size),
    child: MaterialApp(
      home: WebScreenGate(
        enabled: enabled,
        child: child ?? const Scaffold(body: Text('the app')),
      ),
    ),
  );
}

void main() {
  const notice = ValueKey('web-screen-gate');

  testWidgets('desktop and mobile builds never see the notice', (t) async {
    await t.pumpWidget(_host(size: const Size(360, 700), enabled: false));
    expect(find.byKey(notice), findsNothing);
    expect(find.text('the app'), findsOneWidget);
  });

  testWidgets('a phone-sized browser window gets the notice', (t) async {
    await t.pumpWidget(_host(size: const Size(390, 844), enabled: true));
    expect(find.byKey(notice), findsOneWidget);
    expect(find.text('Best viewed on a laptop or computer'), findsOneWidget);
  });

  testWidgets('a laptop-sized window goes straight to the app', (t) async {
    await t.pumpWidget(_host(size: const Size(1366, 768), enabled: true));
    expect(find.byKey(notice), findsNothing);
  });

  testWidgets('"Continue anyway" reveals the app that stayed mounted', (t) async {
    await t.pumpWidget(_host(size: const Size(390, 844), enabled: true));
    await t.tap(find.text('Continue anyway'));
    await t.pump();
    expect(find.byKey(notice), findsNothing);
    expect(find.text('the app'), findsOneWidget);
  });
}
