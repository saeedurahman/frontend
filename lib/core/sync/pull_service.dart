import 'package:frantend/core/sync/sync_config.dart';
import 'package:frantend/core/sync/sync_models.dart';
import 'package:frantend/core/sync/sync_store.dart';
import 'package:frantend/core/sync/sync_timings.dart';

/// What the signed-in user may do, as delivered by the pulled `user` + `role`
/// rows (README: users carry `role_ids`/`branch_ids`, roles carry
/// `permission_keys`).
class PulledAccess {
  const PulledAccess({
    required this.permissionKeys,
    required this.branchIds,
    required this.permissionsVersion,
  });

  final List<String> permissionKeys;
  final List<String> branchIds;
  final String permissionsVersion;
}

class SnapshotProgress {
  const SnapshotProgress({this.pages = 0, this.rows = 0, this.done = false});
  final int pages;
  final int rows;
  final bool done;
}

class PullOutcome {
  int pages = 0;
  int changes = 0;
  bool snapshotRan = false;
  bool unreachable = false;
  bool restricted = false;
  Duration? retryAfter;
  bool deviceRevoked = false;
  String? message;

  /// Entities touched, to decide what to refresh.
  final Set<String> touched = {};
}

/// Snapshot + delta pull. The cursor is committed in the same transaction as
/// the page it belongs to, so a crash can only ever re-deliver a page (upserts
/// are idempotent), never skip one.
class PullService {
  PullService({
    required SyncStore store,
    required SyncApi api,
    SyncConfig config = const SyncConfig(),
    this.currentUserId,
    this.onAccess,
    this.onProgress,
  })  : _store = store,
        _api = api,
        _config = config;

  final SyncStore _store;
  final SyncApi _api;
  final SyncConfig _config;

  /// Id of the signed-in user (to find their row among the pulled users).
  final Future<String?> Function()? currentUserId;

  /// Called when the user's permissions / branch scope may have changed.
  final void Function(PulledAccess access)? onAccess;
  final void Function(SnapshotProgress progress)? onProgress;

  static const _inProgress = 'snapshot_in_progress';

  /// [onWork] is called when there is something to receive: a download of the
  /// whole copy, or a page that carries changes.
  Future<PullOutcome> pullAll({
    bool forceSnapshot = false,
    void Function()? onWork,
  }) async {
    final outcome = PullOutcome();
    try {
      // Sales the server accepted before this pull started: the balances this
      // pull delivers contain them.
      final awaitingStock = await _store.stockUnconfirmedSales();
      final awaitingPayments = await _store.unconfirmedPaymentOps();
      if (forceSnapshot) await _beginSnapshot();
      if (!await _store.hasSnapshot || await _snapshotInProgress()) {
        onWork?.call();
        await _snapshot(outcome);
      }
      var resyncs = 0;
      while (true) {
        final cursor = await _store.meta(SyncStore.cursorKey);
        final PullPage page;
        try {
          page = await _api.pull(since: cursor, limit: _config.pageLimit);
          await _store.noteServerTime(page.serverTime);
        } on InvalidCursorException {
          if (resyncs++ >= 1) rethrow;
          onWork?.call();
          await _beginSnapshot();
          await _snapshot(outcome);
          continue;
        }

        if (page.fullResyncRequired) {
          if (resyncs++ >= 1) {
            throw const SyncServerException('Server keeps asking for a full resync');
          }
          onWork?.call();
          await _beginSnapshot();
          await _snapshot(outcome);
          continue;
        }

        if (page.changes.isNotEmpty) onWork?.call();
        final applyWatch = SyncTimings.enabled ? (Stopwatch()..start()) : null;
        await _store.transaction(() async {
          await _store.applyChanges(page.changes);
          await _store.rememberNumbering(
            shortCode: page.deviceShortCode,
            prefix: page.numberPrefix,
          );
          if (page.nextCursor != null) {
            await _store.setMeta(SyncStore.cursorKey, page.nextCursor);
          }
          // Same commit as the last page: the stock shown never counts a
          // sale twice (pulled balance + still subtracted) or not at all.
          if (!page.hasMore && !page.restricted) {
            await _store.confirmStockFor(awaitingStock);
            await _store.confirmPaymentsFor(awaitingPayments);
          }
        });
        if (applyWatch != null) {
          SyncTimings.mark(
            'pull page: ${page.changes.length} rows applied in '
            '${applyWatch.elapsedMilliseconds}ms '
            '[${SyncTimings.countByEntity(page.changes.map((c) => c.entity))}]',
          );
        }
        outcome.pages++;
        outcome.changes += page.changes.length;
        outcome.touched.addAll(page.changes.map((c) => c.entity));
        outcome.restricted = page.restricted;
        await _store.setMeta('restricted', page.restricted ? '1' : '0');
        await _refreshAccess(page.permissionsVersion, outcome.touched);

        if (!page.hasMore) break;
        // "More to come" from the same place in the feed would never end.
        if (page.nextCursor == null || page.nextCursor == cursor) {
          throw const SyncServerException('The server keeps sending the same changes');
        }
      }
      await _store.setMeta(SyncStore.lastPullAtKey, _store.now().toUtc().toIso8601String());
    } on DeviceRevokedException catch (e) {
      outcome.deviceRevoked = true;
      outcome.message = e.message;
    } on RateLimitedException catch (e) {
      outcome.retryAfter = e.retryAfter;
      outcome.unreachable = true;
    } on SyncApiException catch (e) {
      outcome.unreachable = true;
      outcome.message = e.message;
    }
    return outcome;
  }

  Future<bool> _snapshotInProgress() async => (await _store.meta(_inProgress)) == '1';

  Future<void> _beginSnapshot() => _store.transaction(() async {
        await _store.clearSyncedData();
        await _store.setMeta(SyncStore.snapshotCompleteKey, '0');
        await _store.setMeta(SyncStore.cursorKey, null);
        await _store.setMeta(SyncStore.snapshotTokenKey, null);
        await _store.setMeta(SyncStore.snapshotCursorKey, null);
        await _store.setMeta(SyncStore.snapshotEntitiesKey, null);
        await _store.setMeta(SyncStore.snapshotReachedKey, null);
        await _store.setMeta(_inProgress, '1');
      });

  Future<void> _snapshot(PullOutcome outcome) async {
    outcome.snapshotRan = true;
    if (!await _snapshotInProgress()) await _beginSnapshot();

    var pages = 0;
    var rows = 0;
    var restarted = false;
    onProgress?.call(const SnapshotProgress());
    while (true) {
      final token = await _store.meta(SyncStore.snapshotTokenKey);
      final SnapshotPage page;
      try {
        page = await _api.snapshot(pageToken: token, limit: _config.pageLimit);
        await _store.noteServerTime(page.serverTime);
      } on InvalidCursorException {
        // The saved place no longer counts (the permissions changed halfway,
        // for example): start the download again, once.
        if (token == null || restarted) rethrow;
        restarted = true;
        await _beginSnapshot();
        pages = 0;
        rows = 0;
        continue;
      }
      final applyWatch = SyncTimings.enabled ? (Stopwatch()..start()) : null;
      await _store.transaction(() async {
        await _store.applyChanges(page.changes);
        await _store.rememberNumbering(
          shortCode: page.deviceShortCode,
          prefix: page.numberPrefix,
        );
        await _store.setMeta(SyncStore.snapshotTokenKey, page.nextPageToken);
        await _store.setMeta(SyncStore.snapshotCursorKey, page.cursor);
        await _store.noteSnapshotProgress(page.entities, page.changes);
        if (!page.hasMore) {
          // The cursor is only adopted once every page is in.
          await _store.setMeta(SyncStore.cursorKey, page.cursor);
          await _store.setMeta(SyncStore.snapshotCompleteKey, '1');
          await _store.setMeta(_inProgress, '0');
          await _store.setMeta(SyncStore.snapshotTokenKey, null);
        }
      });
      if (applyWatch != null) {
        SyncTimings.mark(
          'snapshot page ${pages + 1}: ${page.changes.length} rows applied in '
          '${applyWatch.elapsedMilliseconds}ms '
          '[${SyncTimings.countByEntity(page.changes.map((c) => c.entity))}]'
          '${page.hasMore ? '' : ' (snapshot complete)'}',
        );
      }
      pages++;
      rows += page.changes.length;
      outcome.changes += page.changes.length;
      outcome.touched.addAll(page.changes.map((c) => c.entity));
      onProgress?.call(SnapshotProgress(pages: pages, rows: rows, done: !page.hasMore));
      if (!page.hasMore) {
        await _refreshAccess(page.permissionsVersion, outcome.touched, force: true);
        break;
      }
    }
  }

  static const _accessEntities = {'user', 'role', 'branch', 'settings'};

  Future<void> _refreshAccess(
    String version,
    Set<String> touched, {
    bool force = false,
  }) async {
    final previous = await _store.meta(SyncStore.permissionsFingerprintKey);
    final changed = version.isNotEmpty && version != previous;
    if (!force && !changed && !touched.any(_accessEntities.contains)) return;
    if (changed) {
      await _store.setMeta(SyncStore.permissionsFingerprintKey, version);
    }
    final access = await resolveAccess(version.isEmpty ? (previous ?? '') : version);
    if (access != null) {
      if (access.branchIds.isNotEmpty) {
        await _store.purgeRevokedBranches(access.branchIds);
      }
      onAccess?.call(access);
    }
  }

  /// Permission keys = union of the pulled roles of the signed-in user.
  Future<PulledAccess?> resolveAccess(String version) async {
    final userId = await currentUserId?.call();
    if (userId == null) return null;
    final user = await _store.entity('user', userId);
    if (user == null) return null;
    final roleIds = [for (final r in (user['role_ids'] as List? ?? const [])) '$r'];
    final keys = <String>{};
    for (final id in roleIds) {
      final role = await _store.entity('role', id);
      for (final k in (role?['permission_keys'] as List? ?? const [])) {
        keys.add('$k');
      }
    }
    return PulledAccess(
      permissionKeys: keys.toList()..sort(),
      branchIds: [for (final b in (user['branch_ids'] as List? ?? const [])) '$b'],
      permissionsVersion: version,
    );
  }
}
