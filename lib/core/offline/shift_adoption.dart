import 'package:frantend/core/sync/sync_store.dart';

/// Asks the server for the user's open shift (`GET /shifts/my-active`) and
/// copies it onto the device; null when there is none or the server cannot
/// be asked right now. See `OnlineExtras.adoptActiveShift`.
typedef ServerActiveShift = Future<Map<String, Object?>?> Function();

/// Before a shift is opened on the device: the user's shift that is already
/// open, which the sale carries on in instead of a second one. The device's
/// own and pulled shifts come first (works offline), then what the server
/// reports now, so a shift opened on another device or seeded by the demo is
/// adopted rather than refused later at sync time ("You already have an
/// open shift").
Future<Map<String, Object?>?> existingOpenShift(
  SyncStore store,
  String userId,
  ServerActiveShift? server,
) async => await store.openShiftFor(userId) ?? await server?.call();
