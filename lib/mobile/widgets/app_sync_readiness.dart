import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/sync/sync_engine.dart';
import 'package:frantend/mobile/widgets/app_buttons.dart';
import 'package:frantend/mobile/widgets/app_feedback.dart';

/// Builds with the sync engine's state, so a screen can tell "nothing here
/// yet, still downloading" from "really empty". Without an engine (tests,
/// previews) everything counts as ready.
class SyncReadinessBuilder extends StatelessWidget {
  const SyncReadinessBuilder({super.key, required this.builder, this.engine});

  final Widget Function(BuildContext context, SyncEngineState state) builder;
  final SyncEngine? engine;

  @override
  Widget build(BuildContext context) {
    final e = engine ??
        (sl.isRegistered<SyncEngine>() ? sl<SyncEngine>() : null);
    if (e == null) return builder(context, const SyncEngineState());
    return StreamBuilder<SyncEngineState>(
      stream: e.states,
      initialData: e.state,
      builder: (context, snapshot) => builder(context, snapshot.data ?? e.state),
    );
  }
}

/// Shown instead of an empty list while the first download is still bringing
/// this screen's data: a calm heading over skeleton rows. When the download
/// is stuck (no connection) it says so and offers to try again.
class AppPreparingShop extends StatelessWidget {
  const AppPreparingShop({
    super.key,
    required this.state,
    this.title = 'Preparing your shop…',
    this.message = 'Downloading your products, prices and stock. '
        'This happens once; after that everything opens instantly.',
    this.skeleton = const AppListSkeleton(),
    this.onRetry,
  });

  final SyncEngineState state;
  final String title;
  final String message;
  final Widget skeleton;
  final VoidCallback? onRetry;

  /// Stuck: nothing is downloading and the last attempt failed.
  bool get stuck => !state.syncing && state.lastError != null;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('preparing-shop'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppDesignSpacing.md),
          decoration: BoxDecoration(
            color: stuck ? AppDesignColors.warningTint : AppDesignColors.primaryTint,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: stuck
                    ? const Icon(
                        Icons.cloud_off_rounded,
                        size: 22,
                        color: AppDesignColors.warningText,
                      )
                    : const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: AppDesignColors.primary,
                        ),
                      ),
              ),
              const SizedBox(width: AppDesignSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      stuck ? "Can't download your shop yet" : title,
                      style: AppDesignTypography.titleMd,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      stuck
                          ? 'Connect to the internet once so your products, '
                              'prices and customers can be downloaded.'
                          : message,
                      style: AppDesignTypography.bodyMd.copyWith(
                        color: AppDesignColors.textSecondary,
                      ),
                    ),
                    if (stuck && onRetry != null) ...[
                      const SizedBox(height: AppDesignSpacing.sm),
                      AppButton(
                        label: 'Try again',
                        variant: AppButtonVariant.secondary,
                        onPressed: onRetry,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppDesignSpacing.md),
        skeleton,
      ],
    );
  }
}

/// Placeholder rows for a list that is still loading (parties, sales).
class AppListSkeleton extends StatelessWidget {
  const AppListSkeleton({super.key, this.rows = 5});

  final int rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < rows; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: AppDesignSpacing.sm),
            child: Container(
              padding: const EdgeInsets.all(AppDesignSpacing.md),
              decoration: BoxDecoration(
                color: AppDesignColors.surfaceCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppDesignColors.borderSubtle),
              ),
              child: Row(
                children: [
                  const AppSkeletonBox(width: 44, height: 44, radius: 22),
                  const SizedBox(width: AppDesignSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FractionallySizedBox(
                          widthFactor: i.isEven ? 0.7 : 0.55,
                          child: const AppSkeletonBox(height: 14),
                        ),
                        const SizedBox(height: 8),
                        const FractionallySizedBox(
                          widthFactor: 0.4,
                          child: AppSkeletonBox(height: 12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppDesignSpacing.md),
                  const AppSkeletonBox(width: 64, height: 16),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
