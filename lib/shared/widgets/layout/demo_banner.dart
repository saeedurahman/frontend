import 'package:flutter/material.dart';
import 'package:frantend/core/constants/app_colors.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/router/route_guards.dart';
import 'package:frantend/core/session/session_services.dart';

/// The desktop strip shown for the whole of a demo session: what it is, and
/// Exit demo. Exiting ends the session and wipes the demo business's local
/// data; the router then shows the login page (it follows [AuthGuard]).
class DemoBanner extends StatefulWidget {
  const DemoBanner({super.key, this.guard, this.onExit});

  final AuthGuard? guard;

  /// Replaces [SessionServices.exitDemo] (tests).
  final Future<void> Function()? onExit;

  @override
  State<DemoBanner> createState() => _DemoBannerState();
}

class _DemoBannerState extends State<DemoBanner> {
  bool _exiting = false;

  Future<void> _exit() async {
    if (_exiting) return;
    setState(() => _exiting = true);
    try {
      await (widget.onExit ?? SessionServices.exitDemo)();
    } finally {
      if (mounted) setState(() => _exiting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final guard = widget.guard ?? sl<AuthGuard>();
    return ListenableBuilder(
      listenable: guard,
      builder: (context, _) => guard.isDemo
          ? DemoBannerView(exiting: _exiting, onExit: _exit)
          : const SizedBox.shrink(),
    );
  }
}

class DemoBannerView extends StatelessWidget {
  const DemoBannerView({
    super.key,
    required this.exiting,
    required this.onExit,
  });

  final bool exiting;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('demo-banner'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: AppColors.primary.withValues(alpha: 0.10),
      child: Row(
        children: [
          const Icon(Icons.science_outlined, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Demo mode, data resets daily',
              style: TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton.icon(
            key: const Key('demo-banner-exit'),
            onPressed: exiting ? null : onExit,
            icon: exiting
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.logout_rounded, size: 18),
            label: const Text('Exit demo'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primary,
              textStyle: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
