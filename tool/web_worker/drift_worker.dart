// Source of web/drift_worker.js (the worker that hosts the browser database).
// Rebuild after every drift upgrade, from the project root:
//   dart compile js -O4 tool/web_worker/drift_worker.dart -o web/drift_worker.js
// then delete the generated web/drift_worker.js.deps and .map files.
import 'package:drift/wasm.dart';

void main() => WasmDatabase.workerMainForOpen(
  // Same pragma the native (desktop/mobile) connection sets, so cascades and
  // constraints behave identically on every platform.
  setupAllDatabases: (db) => db.execute('PRAGMA foreign_keys=ON;'),
);
