import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';
import 'package:flutter/foundation.dart';

/// Browser storage engines, best first. Anything below [opfsLocks] can lose
/// data (IndexedDB without locks) or does not persist at all (in memory).
bool _isDurable(WasmStorageImplementation impl) =>
    impl == WasmStorageImplementation.opfsShared ||
    impl == WasmStorageImplementation.opfsLocks ||
    impl == WasmStorageImplementation.sharedIndexedDb;

/// What the browser gave us; read by the UI to explain demo-mode limits.
WasmStorageImplementation? webStorageImplementation;

/// True when data written in this browser survives a page reload.
bool get webStorageIsDurable =>
    webStorageImplementation != null && _isDurable(webStorageImplementation!);

/// Opens the local database in the browser.
///
/// `sqlite3.wasm` and `drift_worker.js` live in `web/` (see
/// `tool/web_worker/drift_worker.dart` for how the worker is rebuilt). They are
/// resolved against the page's `<base href>`, so the app also works when it is
/// hosted below a sub-path.
QueryExecutor openAppConnection() {
  return DatabaseConnection.delayed(
    Future(() async {
      final result = await WasmDatabase.open(
        databaseName: 'pak_pos_local',
        sqlite3Uri: Uri.parse('sqlite3.wasm'),
        driftWorkerUri: Uri.parse('drift_worker.js'),
      );
      webStorageImplementation = result.chosenImplementation;
      if (!_isDurable(result.chosenImplementation)) {
        debugPrint(
          '[db] browser storage is '
          '${result.chosenImplementation.name} '
          '(missing: ${result.missingFeatures.map((e) => e.name).join(", ")})',
        );
      }
      return result.resolvedExecutor;
    }),
  );
}
