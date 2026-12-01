import 'package:flutter/services.dart';

/// Platform adapter for tactile feedback on mobile interactions.
abstract class HapticsService {
  Future<void> light();
  Future<void> selection();
  Future<void> medium();
  Future<void> heavy();
}

class SystemHapticsService implements HapticsService {
  const SystemHapticsService();

  @override
  Future<void> light() => HapticFeedback.lightImpact();

  @override
  Future<void> selection() => HapticFeedback.selectionClick();

  @override
  Future<void> medium() => HapticFeedback.mediumImpact();

  @override
  Future<void> heavy() => HapticFeedback.heavyImpact();
}

class NoopHapticsService implements HapticsService {
  const NoopHapticsService();

  @override
  Future<void> light() async {}

  @override
  Future<void> selection() async {}

  @override
  Future<void> medium() async {}

  @override
  Future<void> heavy() async {}
}
