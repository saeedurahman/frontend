import 'dart:async';

/// First-sync timeline for on-device measurement.
///
/// Off unless the app is built with `--dart-define=SYNC_TIMINGS=true`; then
/// each mark is printed as one `[FIRSTSYNC]` line (visible in `adb logcat`,
/// also in release builds), with the milliseconds since the first mark.
abstract final class SyncTimings {
  static const enabled = bool.fromEnvironment('SYNC_TIMINGS');

  static Stopwatch? _clock;

  /// Starts the timeline again (a sign-in begins a new first sync).
  static void restart(String event) {
    if (!enabled) return;
    _clock = Stopwatch()..start();
    _print(event);
    _watchEventLoop();
  }

  static Timer? _heartbeat;

  /// For 90 s, reports every time the main isolate was busy for more than
  /// 300 ms (a 200 ms timer that fired late).
  static void _watchEventLoop() {
    _heartbeat?.cancel();
    var last = _clock!.elapsedMilliseconds;
    _heartbeat = Timer.periodic(const Duration(milliseconds: 200), (t) {
      final now = _clock!.elapsedMilliseconds;
      final late = now - last - 200;
      last = now;
      if (late > 300) _print('main isolate blocked ~${late}ms');
      if (now > 90000) t.cancel();
    });
  }

  /// Marks [event] with the first app frames of the current stack.
  static void markCaller(String event) {
    if (!enabled) return;
    final frames = StackTrace.current
        .toString()
        .split('\n')
        .skip(1)
        .where((l) => !l.contains('dart:async') && l.trim().isNotEmpty)
        .take(10)
        .map((l) => l.replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r'\(package:frantend/'), '('))
        .join(' <- ');
    mark('$event <- $frames');
  }

  static void mark(String event) {
    if (!enabled) return;
    _clock ??= Stopwatch()..start();
    _print(event);
  }

  static void _print(String event) {
    // ignore: avoid_print
    print('[FIRSTSYNC] +${_clock!.elapsedMilliseconds}ms $event');
  }

  /// `entity:count` pairs of one page, in arrival order.
  static String countByEntity(Iterable<String> entities) {
    final counts = <String, int>{};
    for (final e in entities) {
      counts[e] = (counts[e] ?? 0) + 1;
    }
    return counts.entries.map((e) => '${e.key}:${e.value}').join(' ');
  }
}
