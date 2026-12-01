import 'package:flutter/material.dart';

/// Motion tokens and OS reduce-motion helpers (200-300ms ease-out).
abstract final class AppDesignMotion {
  static const Duration fast = Duration(milliseconds: 200);
  static const Duration normal = Duration(milliseconds: 240);
  static const Duration sheet = Duration(milliseconds: 280);
  static const Duration countUp = Duration(milliseconds: 300);

  static const Curve easeOut = Curves.easeOutCubic;
  static const Curve spring = Curves.easeOutBack;

  static const double pressScale = 0.97;

  static bool reduceMotionOf(BuildContext context) {
    final mq = MediaQuery.maybeOf(context);
    return mq?.disableAnimations ?? false;
  }

  static Duration durationOf(
    BuildContext context, [
    Duration standard = normal,
  ]) {
    return reduceMotionOf(context) ? Duration.zero : standard;
  }

  /// Staggered entry delay capped so long lists remain crisp.
  static Duration staggerDelay(BuildContext context, int index) {
    if (reduceMotionOf(context)) return Duration.zero;
    final clamped = index.clamp(0, 8);
    return Duration(milliseconds: clamped * 28);
  }
}
