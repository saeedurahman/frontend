/// Native Windows "ding" for scan feedback. The `dart:ffi` implementation is
/// only compiled where `dart:ffi` exists; the web gets a no-op stub.
library;

export 'windows_beep_stub.dart'
    if (dart.library.ffi) 'windows_beep_ffi.dart';
