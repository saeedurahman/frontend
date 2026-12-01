import 'package:flutter/services.dart';
import 'package:frantend/core/bootstrap/app_bootstrap.dart';
import 'package:frantend/core/brand/app_brand.dart';
import 'package:frantend/core/design/app_mobile_theme.dart';
import 'package:frantend/mobile/features/onboarding/mobile_splash_page.dart';
import 'package:frantend/mobile/mobile_app.dart';

/// Mobile entry point (`flutter run -t lib/main_mobile.dart --dart-define=APP_BRAND=pakkhata`).
Future<void> main() async {
  await runPakBootstrap(
    defaultBrand: AppBrand.pakKhata,
    deferNetworkRefresh: true,
    splashBuilder: (_, step) => MobileSplashBootstrapShell(stepNotifier: step),
    onBeforeRunApp: () async {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      SystemChrome.setSystemUIOverlayStyle(AppMobileTheme.lightSystemUi);
    },
    appBuilder: () => const PakMobileApp(),
  );
}
