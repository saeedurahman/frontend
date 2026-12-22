/// Opens the app's local database on the current platform.
///
/// * Desktop / mobile: SQLite file on disk (`open_connection_native.dart`).
/// * Web: SQLite compiled to WebAssembly, stored in the browser
///   (`open_connection_web.dart`).
///
/// `dart.library.js_interop` is true only when compiling for the web, so the
/// native implementation (and its `dart:io` / `dart:ffi` imports) never
/// reaches a web build.
library;

export 'open_connection_native.dart'
    if (dart.library.js_interop) 'open_connection_web.dart';
