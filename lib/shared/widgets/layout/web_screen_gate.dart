import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:frantend/core/brand/app_brand.dart';
import 'package:frantend/core/constants/app_colors.dart';

/// Browser only: the desktop POS needs a laptop-sized window. On a phone-sized
/// one (a client opening the demo link on their mobile) a polite screen asks
/// them to use a computer, instead of a shrunken, unreadable app.
///
/// The app stays mounted underneath, so widening the window (or tapping
/// "Continue anyway") brings back exactly where they were. On desktop and
/// mobile builds this widget returns [child] untouched.
class WebScreenGate extends StatefulWidget {
  const WebScreenGate({
    super.key,
    required this.child,
    this.minWidth = 900,
    @visibleForTesting this.enabled = kIsWeb,
  });

  final Widget child;

  /// Narrower windows (in logical pixels) see the notice.
  final double minWidth;
  final bool enabled;

  @override
  State<WebScreenGate> createState() => _WebScreenGateState();
}

class _WebScreenGateState extends State<WebScreenGate> {
  bool _dismissed = false;
  bool _copied = false;

  Future<void> _copyLink() async {
    await Clipboard.setData(ClipboardData(text: Uri.base.toString()));
    if (!mounted) return;
    setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    final narrow = MediaQuery.sizeOf(context).width < widget.minWidth;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (narrow && !_dismissed)
          Positioned.fill(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: _Notice(
                brand: AppBrand.current.appName,
                copied: _copied,
                onCopy: _copyLink,
                onContinue: () => setState(() => _dismissed = true),
              ),
            ),
          ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.brand,
    required this.copied,
    required this.onCopy,
    required this.onContinue,
  });

  final String brand;
  final bool copied;
  final VoidCallback onCopy;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: const ValueKey('web-screen-gate'),
      color: const Color(0xFF0B2E1B),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(
                      Icons.star_rounded,
                      color: Colors.white,
                      size: 44,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    brand,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Icon(
                    Icons.laptop_mac_rounded,
                    color: Color(0xFF5BD68B),
                    size: 40,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Best viewed on a laptop or computer',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'This live demo is the full desktop point of sale. '
                    'Please open this link on a computer to see everything '
                    'at its best.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xB8FFFFFF),
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: onCopy,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      icon: Icon(
                        copied ? Icons.check_rounded : Icons.link_rounded,
                      ),
                      label: Text(copied ? 'Link copied' : 'Copy link'),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: onContinue,
                    child: const Text(
                      'Continue anyway',
                      style: TextStyle(color: Color(0xB8FFFFFF)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
