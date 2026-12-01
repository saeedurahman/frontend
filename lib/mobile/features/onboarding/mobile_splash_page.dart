import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:frantend/core/brand/app_brand.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Branded cold-start splash view matching `splash_390x844.png`.
///
/// Works both before DI is ready (inside `runPakBootstrap(splashBuilder: ...)`)
/// and as a regular route inside [MaterialApp].
class MobileSplashView extends StatelessWidget {
  const MobileSplashView({
    super.key,
    this.stepNotifier,
    this.statusText,
  });

  final ValueListenable<String>? stepNotifier;
  final String? statusText;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final subtitle =
        l10n?.splashSubtitle ?? 'Smart billing & udhaar khata for your shop';
    final defaultStatus =
        statusText ??
        l10n?.splashCheckingSession ??
        'Checking saved session on this phone...';

    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppDesignSpacing.lg,
              vertical: AppDesignSpacing.xl,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - 64).clamp(0.0, 2000.0),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const SizedBox(height: 16),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          color: AppDesignColors.primaryTint,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: AppDesignColors.primary.withValues(alpha: 0.18),
                          ),
                        ),
                        child: const Center(
                          child: AppIcon(
                            AppIcons.navKhata,
                            size: 40,
                            color: AppDesignColors.primary,
                            duotoneColor: AppDesignColors.surfaceCard,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppDesignSpacing.md),
                      Text(
                        AppBrand.current.appName,
                        textAlign: TextAlign.center,
                        style: AppDesignTypography.headlineLg.copyWith(
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: AppDesignSpacing.xs),
                      Text(
                        subtitle,
                        textAlign: TextAlign.center,
                        style: AppDesignTypography.bodyMd.copyWith(
                          color: AppDesignColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 160,
                        child: ClipRRect(
                          borderRadius: AppDesignRadii.pillRadius,
                          child: const LinearProgressIndicator(
                            minHeight: 4,
                            backgroundColor: AppDesignColors.surfaceWell,
                            color: AppDesignColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppDesignSpacing.md12),
                      if (stepNotifier != null)
                        ValueListenableBuilder<String>(
                          valueListenable: stepNotifier!,
                          builder: (_, step, __) => Text(
                            step.isEmpty ? defaultStatus : step,
                            textAlign: TextAlign.center,
                            style: AppDesignTypography.bodySm,
                          ),
                        )
                      else
                        Text(
                          defaultStatus,
                          textAlign: TextAlign.center,
                          style: AppDesignTypography.bodySm,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Standalone MaterialApp shell used during pre-DI bootstrap before [PakMobileApp]
/// mounts.
class MobileSplashBootstrapShell extends StatelessWidget {
  const MobileSplashBootstrapShell({super.key, required this.stepNotifier});

  final ValueListenable<String> stepNotifier;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion(
      value: AppMobileTheme.lightSystemUi,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppMobileTheme.light,
        home: MobileSplashView(stepNotifier: stepNotifier),
      ),
    );
  }
}
