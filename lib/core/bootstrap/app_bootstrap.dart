import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:frantend/core/brand/app_brand.dart';
import 'package:frantend/core/connectivity/connectivity_probe.dart';
import 'package:frantend/core/constants/api_constants.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/network/insecure_http_overrides.dart';
import 'package:frantend/core/offline/local_catalog.dart';
import 'package:frantend/core/platform/app_window_service.dart';
import 'package:frantend/core/router/route_guards.dart';
import 'package:frantend/core/security/idle_lock_service.dart';
import 'package:frantend/core/security/startup_guard.dart';
import 'package:frantend/core/session/access_cubit.dart';
import 'package:frantend/core/tax/tax_settings_store.dart';
import 'package:frantend/core/utils/crash_log.dart';
import 'package:frantend/core/utils/currency_label_store.dart';
import 'package:frantend/core/utils/logger.dart';
import 'package:frantend/features/auth/domain/repositories/auth_repository.dart';
import 'package:frantend/features/branches/presentation/cubit/branch_selector_cubit.dart';
import 'package:frantend/features/notifications/presentation/cubit/notifications_cubit.dart';
import 'package:frantend/features/restaurant/domain/usecases/load_business_session_usecase.dart';
import 'package:frantend/features/subscription/presentation/cubit/subscription_cubit.dart';
import 'package:frantend/core/sync/sync_timings.dart';

typedef PakSplashBuilder = Widget Function(
  BuildContext context,
  ValueListenable<String> stepNotifier,
);

/// Shared startup bootstrap used by both the desktop (`main.dart`) and
/// mobile (`main_mobile.dart`) entry points.
Future<void> runPakBootstrap({
  required Widget Function() appBuilder,
  AppBrand? defaultBrand,
  Future<void> Function()? onBeforeRunApp,
  PakSplashBuilder? splashBuilder,
  bool deferNetworkRefresh = false,
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  if (defaultBrand != null &&
      const String.fromEnvironment('APP_BRAND').isEmpty) {
    AppBrand.use(defaultBrand);
  }
  await onBeforeRunApp?.call();
  _configureDiagnostics();
  configureHttpOverrides();

  runApp(
    _Bootstrap(
      appBuilder: appBuilder,
      splashBuilder: splashBuilder,
      deferNetworkRefresh: deferNetworkRefresh,
    ),
  );
}

void _configureDiagnostics() {
  final original = debugPrint;
  debugPrint = (String? message, {int? wrapWidth}) {
    if (kReleaseMode || message == null) return;
    original(AppLogger.redact(message), wrapWidth: wrapWidth);
  };

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    CrashLog.write('flutter', details.exception, details.stack);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    CrashLog.write('platform', error, stack);
    return true;
  };
}

String? _crashLogPath;
final ValueNotifier<String> _startupStep = ValueNotifier('Starting...');

Future<void> _startup({required bool deferNetworkRefresh}) async {
  Future<void> step(String name, Future<void> Function() body) async {
    _startupStep.value = name;
    debugPrint('[startup] $name');
    SyncTimings.mark('startup: $name');
    await body();
  }

  Future<void> refreshSessionInBackground() async {
    try {
      await sl<AuthRepository>().getCurrentUser().timeout(
        const Duration(seconds: 8),
      );
    } catch (e) {
      debugPrint('[startup] current user refresh skipped: $e');
    }
    try {
      await sl<LoadBusinessSessionUseCase>()().timeout(
        const Duration(seconds: 8),
      );
    } catch (e) {
      debugPrint('[startup] business session refresh skipped: $e');
    }
    await sl<AuthGuard>().refreshSessionContext();
    try {
      await sl<SubscriptionCubit>().load().timeout(
        const Duration(seconds: 8),
      );
      await sl<AccessCubit>()
          .refresh(force: true)
          .timeout(const Duration(seconds: 8));
    } catch (e) {
      debugPrint('[startup] subscription/access check skipped: $e');
    }
  }

  await step(
    'Checking configuration',
    () async => StartupGuard.validate(
      isRelease: kReleaseMode,
      apiBaseUrl: ApiConstants.baseUrl,
      allowInsecureSsl: InsecureHttpOverrides.insecureFlag,
    ),
  );
  await step('Configuring dependencies', configureDependencies);
  await step('Checking auth', () => sl<AuthGuard>().checkAuth());
  if (sl<AuthGuard>().isAuthenticated) {
    if (deferNetworkRefresh) {
      unawaited(refreshSessionInBackground());
    } else {
      await step('Loading current user', () async {
        try {
          await sl<AuthRepository>().getCurrentUser().timeout(
            const Duration(seconds: 8),
          );
        } catch (e) {
          debugPrint('[startup] current user refresh skipped: $e');
        }
      });
      await step('Loading business session', () async {
        try {
          await sl<LoadBusinessSessionUseCase>()().timeout(
            const Duration(seconds: 8),
          );
        } catch (e) {
          debugPrint('[startup] business session refresh skipped: $e');
        }
      });
      await step(
        'Refreshing session context',
        () => sl<AuthGuard>().refreshSessionContext(),
      );
      await step('Checking subscription', () async {
        try {
          await sl<SubscriptionCubit>().load().timeout(
            const Duration(seconds: 8),
          );
          await sl<AccessCubit>()
              .refresh(force: true)
              .timeout(const Duration(seconds: 8));
        } catch (e) {
          debugPrint('[startup] subscription/access check skipped: $e');
        }
      });
    }
    if (deferNetworkRefresh) {
      // A server read (and an alert check): the bell fills in when it
      // answers, the app does not wait for it.
      unawaited(
        sl<NotificationsCubit>().startSession().catchError((Object e) {
          debugPrint('[startup] notifications skipped: $e');
        }),
      );
    } else {
      await step(
        'Starting notifications',
        () => sl<NotificationsCubit>().startSession(),
      );
    }
    await step(
      'Starting branch selector',
      () => sl<BranchSelectorCubit>().startSession(),
    );
  }
  await step('Loading tax settings', () async {
    await sl<TaxSettingsStore>().start();
  });
  await step('Loading currency label', () async {
    final label = sl<CurrencyLabelStore>();
    await label.start();
    label.follow(
      online: sl<ConnectivityProbe>()
          .status
          .where((s) => s == ReachabilityStatus.online),
      localChanges: sl<LocalCatalog>().changes,
    );
    sl<AuthGuard>().addListener(() => unawaited(label.start()));
  });
  await step('Starting reachability probe', () async {
    sl<ConnectivityProbe>().start();
    await sl<AppWindowService>().setTitle();
  });
  await step('Starting idle lock', () async => sl<IdleLockService>().start());

  SyncTimings.mark('startup: done');
  AppLogger.info('${AppBrand.current.appName} started');
}

class _Bootstrap extends StatefulWidget {
  const _Bootstrap({
    required this.appBuilder,
    this.splashBuilder,
    this.deferNetworkRefresh = false,
  });

  final Widget Function() appBuilder;
  final PakSplashBuilder? splashBuilder;
  final bool deferNetworkRefresh;

  @override
  State<_Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<_Bootstrap> {
  late final Future<void> _ready = _guardedStartup();
  Future<void> _guardedStartup() async {
    try {
      await _startup(deferNetworkRefresh: widget.deferNetworkRefresh);
    } catch (e, st) {
      final file = await CrashLog.write('startup:${_startupStep.value}', e, st);
      _crashLogPath = file?.path;
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _ready,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            !snapshot.hasError) {
          return widget.appBuilder();
        }
        if (!snapshot.hasError && widget.splashBuilder != null) {
          return widget.splashBuilder!(context, _startupStep);
        }
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: const Color(0xFFF6F7F5),
            body: Center(
              child: snapshot.hasError
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: _StartupError(
                        error: snapshot.error!,
                        stackTrace: snapshot.stackTrace,
                        step: _startupStep.value,
                        logPath: _crashLogPath,
                      ),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        ValueListenableBuilder<String>(
                          valueListenable: _startupStep,
                          builder: (_, step, __) => Text(step),
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
}

class _StartupError extends StatelessWidget {
  const _StartupError({
    required this.error,
    required this.stackTrace,
    required this.step,
    required this.logPath,
  });

  final Object error;
  final StackTrace? stackTrace;
  final String step;
  final String? logPath;

  @override
  Widget build(BuildContext context) {
    final error = this.error;
    if (error is StartupConfigError) {
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SelectableText('Cannot start the app\n\n${error.message}'),
      );
    }
    if (kReleaseMode) {
      final where = logPath == null ? '.' : ' and share this file:\n$logPath';
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SelectableText(
          'Something went wrong while starting the app.\n\n'
          'Please close and reopen it. If the problem continues, contact '
          'support$where',
        ),
      );
    }
    return SelectableText(
      'Startup failed at "$step":\n\n$error\n\n$stackTrace',
    );
  }
}
