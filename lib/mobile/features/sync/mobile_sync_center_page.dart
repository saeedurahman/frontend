import 'dart:async';

import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/app_error_mapper.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/sync/outbox_op.dart';
import 'package:frantend/core/sync/sync_engine.dart';
import 'package:frantend/core/sync/sync_status.dart';
import 'package:frantend/core/sync/sync_store.dart';
import 'package:frantend/features/sync/domain/op_describer.dart';
import 'package:frantend/features/sync/presentation/pages/failed_items_page.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Mobile Sync Center: live online/offline summary, last synced timestamp,
/// failed-item attention card, queued outbox changes via [OpDescriber], and
/// bottom docked "Sync now" primary action.
class MobileSyncCenterPage extends StatefulWidget {
  const MobileSyncCenterPage({
    super.key,
    this.store,
    this.engine,
    this.syncStatusSource,
    this.opsOverride,
    this.failedCountOverride,
    this.engineStateOverride,
    this.onSyncNowOverride,
    this.onReviewFailed,
  });

  final SyncStore? store;
  final SyncEngine? engine;
  final SyncStatusSource? syncStatusSource;
  final List<OutboxOp>? opsOverride;
  final int? failedCountOverride;
  final SyncEngineState? engineStateOverride;
  final Future<void> Function()? onSyncNowOverride;
  final VoidCallback? onReviewFailed;

  @override
  State<MobileSyncCenterPage> createState() => _MobileSyncCenterPageState();
}

class _MobileSyncCenterPageState extends State<MobileSyncCenterPage> {
  late final SyncStore? _store =
      widget.store ?? (sl.isRegistered<SyncStore>() ? sl<SyncStore>() : null);
  late final SyncEngine? _engine =
      widget.engine ??
      (sl.isRegistered<SyncEngine>() ? sl<SyncEngine>() : null);
  late final SyncStatusSource _syncSource =
      widget.syncStatusSource ??
      (sl.isRegistered<SyncStatusSource>()
          ? sl<SyncStatusSource>()
          : const StubSyncStatusSource());

  StreamSubscription<void>? _storeSub;
  StreamSubscription<SyncEngineState>? _engineSub;
  List<OutboxOp> _pendingOps = const [];
  int _failedCount = 0;
  bool _manualSyncing = false;

  @override
  void initState() {
    super.initState();
    if (widget.opsOverride != null) {
      _pendingOps = widget.opsOverride!;
    }
    if (widget.failedCountOverride != null) {
      _failedCount = widget.failedCountOverride!;
    }
    if (_store != null && widget.opsOverride == null) {
      _storeSub = _store.changes.listen((_) => unawaited(_loadStore()));
      unawaited(_loadStore());
    }
    if (_engine != null && widget.engineStateOverride == null) {
      _engineSub = _engine.states.listen((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    unawaited(_storeSub?.cancel());
    unawaited(_engineSub?.cancel());
    super.dispose();
  }

  Future<void> _loadStore() async {
    final store = _store;
    if (store == null) return;
    final pending = await store.ops(
      statuses: [OutboxStatus.pending, OutboxStatus.sending],
    );
    final counts = await store.counts();
    if (!mounted) return;
    setState(() {
      _pendingOps = pending;
      _failedCount = counts.failed;
    });
  }

  Future<void> _runSyncNow() async {
    if (_manualSyncing) return;
    setState(() => _manualSyncing = true);
    try {
      if (widget.onSyncNowOverride != null) {
        await widget.onSyncNowOverride!();
      } else if (_engine != null) {
        await _engine.syncNow(manual: true);
      }
      await _loadStore();
    } finally {
      if (mounted) setState(() => _manualSyncing = false);
    }
  }

  void _openFailedReview() {
    if (widget.onReviewFailed != null) {
      widget.onReviewFailed!();
      return;
    }
    if (_store != null && _engine != null) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            backgroundColor: AppDesignColors.canvas,
            appBar: AppBar(title: const Text('Items needing attention')),
            body: FailedItemsPage(store: _store, engine: _engine),
          ),
        ),
      );
    }
  }

  static String _ago(DateTime? t) {
    if (t == null) return 'never';
    final d = DateTime.now().difference(t);
    if (d.inSeconds < 60) return 'just now';
    if (d.inMinutes < 60) return '${d.inMinutes} min ago';
    if (d.inHours < 24) return '${d.inHours} h ago';
    return '${d.inDays} d ago';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return StreamBuilder<SyncStatus>(
      initialData: _syncSource.current,
      stream: _syncSource.changes,
      builder: (context, syncSnap) {
        final syncStatus = syncSnap.data ?? _syncSource.current;
        final engineState =
            widget.engineStateOverride ??
            _engine?.state ??
            const SyncEngineState();

        final pendingCount = _pendingOps.isNotEmpty
            ? _pendingOps.length
            : syncStatus.pending;
        final failedCount = _failedCount > 0 ? _failedCount : syncStatus.failed;
        final isSyncing =
            _manualSyncing || engineState.syncing || syncStatus.isSyncing;
        final lastSynced = engineState.lastSyncedAt ?? syncStatus.lastSyncedAt;

        final topBadgeLabel = !syncStatus.isOnline
            ? (l10n?.offlineMode ?? 'Offline')
            : isSyncing
            ? (l10n?.syncing ?? 'Syncing…')
            : (l10n?.onlineLabel ?? 'Online');
        final topBadgeTone = !syncStatus.isOnline
            ? AppStatusTone.warning
            : isSyncing
            ? AppStatusTone.info
            : AppStatusTone.positive;

        final summaryTitle = isSyncing
            ? (l10n?.syncing ?? 'Syncing…')
            : pendingCount > 0
            ? (pendingCount == 1
                  ? '1 change waiting'
                  : '$pendingCount changes waiting')
            : !syncStatus.isOnline
            ? (l10n?.offlineMode ?? 'Offline')
            : (l10n?.allSynced ?? 'All synced');

        final summaryPillLabel = isSyncing
            ? (l10n?.syncing ?? 'Syncing…')
            : pendingCount > 0
            ? '$pendingCount pending'
            : failedCount > 0
            ? '$failedCount failed'
            : (l10n?.allSynced ?? 'All synced');

        final summaryPillTone = isSyncing
            ? AppStatusTone.info
            : pendingCount > 0
            ? AppStatusTone.warning
            : failedCount > 0
            ? AppStatusTone.danger
            : AppStatusTone.positive;

        final errorText = engineState.lastError != null
            ? AppErrorMapper.map(SyncFailure(engineState.lastError!)).message
            : null;

        return Scaffold(
          backgroundColor: AppDesignColors.canvas,
          body: SafeArea(
            child: Column(
              children: [
                Container(
                  color: AppDesignColors.surfaceCard,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDesignSpacing.sm,
                    vertical: AppDesignSpacing.xs,
                  ),
                  child: Row(
                    children: [
                      AppIconCircleButton(
                        icon: AppIcons.back,
                        semanticLabel: 'Back',
                        backgroundColor: Colors.transparent,
                        borderColor: null,
                        iconColor: AppDesignColors.textPrimary,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          l10n?.syncCenterTitle ?? 'Sync Center',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppDesignTypography.headlineSm,
                        ),
                      ),
                      AppStatusPill(
                        label: topBadgeLabel,
                        tone: topBadgeTone,
                      ),
                      const SizedBox(width: AppDesignSpacing.sm),
                    ],
                  ),
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: AppDesignColors.borderSubtle,
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(
                      AppDesignSpacing.screenHorizontal,
                    ),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(AppDesignSpacing.md),
                        decoration: BoxDecoration(
                          color: AppDesignColors.surfaceCard,
                          borderRadius: AppDesignRadii.cardRadius,
                          border: Border.all(
                            color: AppDesignColors.borderSubtle,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppDesignColors.primaryTint,
                                borderRadius: AppDesignRadii.inputRadius,
                              ),
                              child: const Center(
                                child: AppIcon(
                                  AppIcons.sync,
                                  size: 22,
                                  color: AppDesignColors.primary,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppDesignSpacing.md12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    summaryTitle,
                                    style: AppDesignTypography.labelLg.tnum,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Last synced ${_ago(lastSynced)}',
                                    key: const Key('mobile-sync-last'),
                                    style: AppDesignTypography.bodySm.copyWith(
                                      color: AppDesignColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppDesignSpacing.sm),
                            AppStatusPill(
                              label: summaryPillLabel,
                              tone: summaryPillTone,
                            ),
                          ],
                        ),
                      ),
                      if (failedCount > 0 || errorText != null) ...[
                        const SizedBox(height: AppDesignSpacing.md12),
                        Container(
                          key: const Key('mobile-sync-attention-card'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppDesignSpacing.md,
                            vertical: AppDesignSpacing.md12,
                          ),
                          decoration: BoxDecoration(
                            color: AppDesignColors.udhaarTint,
                            borderRadius: AppDesignRadii.cardRadius,
                            border: Border.all(
                              color: AppDesignColors.udhaar.withValues(
                                alpha: 0.28,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              const AppIcon(
                                AppIcons.error,
                                size: 20,
                                color: AppDesignColors.udhaar,
                              ),
                              const SizedBox(width: AppDesignSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      failedCount == 1
                                          ? '1 item needs attention'
                                          : failedCount > 1
                                          ? '$failedCount items need attention'
                                          : 'Sync attention needed',
                                      style: AppDesignTypography.labelMd
                                          .copyWith(
                                            color: AppDesignColors.udhaar,
                                          )
                                          .tnum,
                                    ),
                                    if (errorText != null) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        errorText,
                                        style: AppDesignTypography.bodySm
                                            .copyWith(
                                              color: AppDesignColors.udhaar,
                                            ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (failedCount > 0)
                                TextButton(
                                  key: const Key('mobile-sync-review'),
                                  onPressed: _openFailedReview,
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppDesignColors.udhaar,
                                    minimumSize: const Size(48, 40),
                                  ),
                                  child: Text(
                                    l10n?.reviewAction ?? 'Review',
                                    style: AppDesignTypography.labelMd.copyWith(
                                      color: AppDesignColors.udhaar,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: AppDesignSpacing.md),
                      Text(
                        l10n?.waitingToUploadHeader ?? 'WAITING TO UPLOAD',
                        style: AppDesignTypography.labelSm.copyWith(
                          color: AppDesignColors.textSecondary,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: AppDesignSpacing.sm),
                      if (_pendingOps.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(AppDesignSpacing.md),
                          decoration: BoxDecoration(
                            color: AppDesignColors.surfaceCard,
                            borderRadius: AppDesignRadii.cardRadius,
                            border: Border.all(
                              color: AppDesignColors.borderSubtle,
                            ),
                          ),
                          child: Row(
                            children: [
                              const AppIcon(
                                AppIcons.verified,
                                size: 20,
                                color: AppDesignColors.jama,
                              ),
                              const SizedBox(width: AppDesignSpacing.md12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n?.syncAllCaughtUpTitle ??
                                          'Everything is synced',
                                      style: AppDesignTypography.labelMd,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      l10n?.syncAllCaughtUpSubtitle ??
                                          'All local sales and khata records match the server.',
                                      style: AppDesignTypography.bodySm
                                          .copyWith(
                                            color:
                                                AppDesignColors.textSecondary,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        for (final op in _pendingOps) ...[
                          _PendingOpCard(op: op),
                          const SizedBox(height: AppDesignSpacing.sm),
                        ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppDesignSpacing.screenHorizontal,
                    AppDesignSpacing.sm,
                    AppDesignSpacing.screenHorizontal,
                    AppDesignSpacing.md,
                  ),
                  child: AppButton(
                    key: const Key('mobile-sync-now'),
                    label: l10n?.syncNowAction ?? 'Sync now',
                    leadingIcon: AppIcons.sync,
                    variant: AppButtonVariant.primary,
                    expand: true,
                    loading: isSyncing,
                    onPressed: (isSyncing || !syncStatus.isOnline)
                        ? null
                        : _runSyncNow,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PendingOpCard extends StatelessWidget {
  const _PendingOpCard({required this.op});

  final OutboxOp op;

  @override
  Widget build(BuildContext context) {
    final desc = OpDescriber.describe(op);
    final status = OpDescriber.statusLabel(op);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDesignSpacing.md,
        vertical: AppDesignSpacing.md12,
      ),
      decoration: BoxDecoration(
        color: AppDesignColors.surfaceCard,
        borderRadius: AppDesignRadii.cardRadius,
        border: Border.all(color: AppDesignColors.borderSubtle),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  desc.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppDesignTypography.labelMd.tnum,
                ),
                const SizedBox(height: 2),
                Text(
                  desc.subtitle.isEmpty ? status : '${desc.subtitle} · $status',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppDesignTypography.bodySm
                      .copyWith(color: AppDesignColors.textSecondary)
                      .tnum,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
