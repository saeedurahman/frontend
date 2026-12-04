import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:frantend/core/brand/app_brand.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/localization/locale_cubit.dart';
import 'package:frantend/core/router/route_guards.dart';
import 'package:frantend/core/security/idle_lock_service.dart';
import 'package:frantend/core/session/access_cubit.dart';
import 'package:frantend/core/storage/preferences_storage.dart';
import 'package:frantend/features/branches/presentation/cubit/branch_selector_cubit.dart';
import 'package:frantend/features/notifications/presentation/cubit/notifications_cubit.dart';
import 'package:frantend/features/restaurant/domain/usecases/load_business_session_usecase.dart';
import 'package:frantend/features/subscription/presentation/cubit/subscription_cubit.dart';
import 'package:frantend/mobile/features/access/mobile_subscription_expired_page.dart';
import 'package:frantend/mobile/features/auth/mobile_login_page.dart';
import 'package:frantend/mobile/features/lock/mobile_idle_lock_host.dart';
import 'package:frantend/mobile/features/onboarding/mobile_onboarding_page.dart';
import 'package:frantend/mobile/features/products/mobile_products_bench_page.dart';
import 'package:frantend/mobile/features/sales/mobile_sales_bench_page.dart';
import 'package:frantend/mobile/gallery/m0_gallery_screen.dart';
import 'package:frantend/mobile/gallery/m0_home_preview_screen.dart';
import 'package:frantend/mobile/gallery/m0_icon_sheet_screen.dart';
import 'package:frantend/mobile/shell/mobile_shell_page.dart';

/// Root widget for the Pak Khata Android-first mobile application.
class PakMobileApp extends StatelessWidget {
  const PakMobileApp({super.key, this.home});

  final Widget? home;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppMobileTheme.lightSystemUi,
      child: BlocProvider(
        create: (_) => sl<LocaleCubit>()..load(),
        child: BlocBuilder<LocaleCubit, Locale>(
          builder: (context, locale) {
            return MaterialApp(
              title: AppBrand.current.appName,
              debugShowCheckedModeBanner: false,
              theme: AppMobileTheme.light,
              darkTheme: AppMobileTheme.dark,
              locale: locale,
              supportedLocales: LocaleCubit.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: home ?? const _PakMobileFlowRoot(),
            );
          },
        ),
      ),
    );
  }
}

class _PakMobileFlowRoot extends StatefulWidget {
  const _PakMobileFlowRoot();

  @override
  State<_PakMobileFlowRoot> createState() => _PakMobileFlowRootState();
}

class _PakMobileFlowRootState extends State<_PakMobileFlowRoot> {
  late final AuthGuard _authGuard = sl<AuthGuard>();
  late final PreferencesStorage _prefs = sl<PreferencesStorage>();
  late final IdleLockService _idleLock = sl<IdleLockService>();
  late bool _onboardingSeen = _prefs.getMobileOnboardingSeen();

  Future<void> _onSignedIn() async {
    await _authGuard.refreshSessionContext();
    if (sl.isRegistered<NotificationsCubit>()) {
      unawaited(sl<NotificationsCubit>().startSession());
    }
    if (sl.isRegistered<BranchSelectorCubit>()) {
      unawaited(sl<BranchSelectorCubit>().startSession());
    }
    if (sl.isRegistered<LoadBusinessSessionUseCase>()) {
      unawaited(
        sl<LoadBusinessSessionUseCase>()()
            .then<void>((_) {}, onError: (_) {}),
      );
    }
    if (sl.isRegistered<SubscriptionCubit>()) {
      unawaited(
        sl<SubscriptionCubit>()
            .load()
            .then<void>((_) {}, onError: (_) {}),
      );
    }
    if (sl.isRegistered<AccessCubit>()) {
      unawaited(
        sl<AccessCubit>()
            .refresh(force: true)
            .then<void>((_) {}, onError: (_) {}),
      );
    }
  }

  static const bool _allowDebugGallery =
      kDebugMode || (!kReleaseMode && bool.fromEnvironment('PROFILE_BENCH'));

  void _openDebugGallery() {
    if (!_allowDebugGallery) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => M0GalleryScreen(
          onOpenHomePreview: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const M0HomePreviewScreen(),
            ),
          ),
          onOpenIconSheet: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const M0IconSheetScreen(),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!kReleaseMode && const bool.fromEnvironment('SALES_BENCH')) {
      return const MobileSalesBenchPage();
    }
    if (!kReleaseMode && const bool.fromEnvironment('PRODUCTS_BENCH')) {
      return const MobileProductsBenchPage();
    }
    return AnimatedBuilder(
      animation: _authGuard,
      builder: (context, _) {
        if (!_authGuard.isAuthenticated) {
          if (!_onboardingSeen) {
            return MobileOnboardingPage(
              preferences: _prefs,
              onFinished: () => setState(() => _onboardingSeen = true),
            );
          }
          return MobileLoginPage(
            onAuthenticated: (_) => unawaited(_onSignedIn()),
            onOpenDebugGallery: _allowDebugGallery ? _openDebugGallery : null,
          );
        }

        final subscriptionCubit = sl.isRegistered<SubscriptionCubit>()
            ? sl<SubscriptionCubit>()
            : null;

        Widget buildAuthedContent() {
          return MobileIdleLockHost(
            service: _idleLock,
            child: MobileShellPage(
              idleLockService: _idleLock,
              preferencesStorage: _prefs,
              onOpenDebugGallery: _allowDebugGallery ? _openDebugGallery : null,
            ),
          );
        }

        if (subscriptionCubit == null) {
          return buildAuthedContent();
        }
        return BlocBuilder<SubscriptionCubit, SubscriptionState>(
          bloc: subscriptionCubit,
          builder: (context, subState) {
            if (subState.isBlocked) {
              return MobileSubscriptionExpiredPage(
                cubit: subscriptionCubit,
                shopName: AppBrand.current.shortName,
              );
            }
            return buildAuthedContent();
          },
        );
      },
    );
  }
}
