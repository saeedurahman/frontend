/// Where list screens read from.
///
/// Off (desktop): management screens ask the server first and fall back to
/// the device copy when it cannot be reached.
///
/// On (mobile, set by `main_mobile.dart`): screens read the device copy that
/// the sync engine keeps current, so no screen waits on the network and a
/// second open is instant. The server is only asked for what the device
/// never receives (sales older than the history window, sale lines of sales
/// made elsewhere).
abstract final class LocalFirstReads {
  static bool enabled = false;

  /// Days of sales the sync feed keeps on the device (backend
  /// `SYNC_HISTORY_DAYS`, default 30). A sales list reaching further back is
  /// answered by the server.
  static const historyDays = 30;

  /// True when a sales list starting at [dateFrom] is fully on the device.
  static bool coversSalesFrom(DateTime? dateFrom, {DateTime? now}) {
    if (dateFrom == null) return false;
    final today = now ?? DateTime.now();
    // One day of margin: the window is counted on the server's clock.
    final oldest = today.subtract(const Duration(days: historyDays - 1));
    return !dateFrom.isBefore(DateTime(oldest.year, oldest.month, oldest.day));
  }
}
