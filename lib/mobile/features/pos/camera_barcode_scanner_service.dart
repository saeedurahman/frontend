import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/platform/barcode_scanner_service.dart';
import 'package:frantend/core/platform/haptics_service.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/pos/presentation/cubit/pos_cubit.dart';
import 'package:frantend/features/pos/presentation/cubit/pos_state.dart';
import 'package:frantend/features/quick_add/data/feedback_sound.dart';
import 'package:frantend/mobile/features/pos/mobile_pos_add_helper.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Camera-backed implementation of [BarcodeScannerService] for Android/iOS.
///
/// Wraps [MobileScannerController] with per-code cooldown throttling so
/// continuous scanning adds repeated scans cleanly without bouncing multiple
/// times within a single frame.
class CameraBarcodeScannerService implements BarcodeScannerService {
  CameraBarcodeScannerService({
    this.cooldown = const Duration(milliseconds: 1400),
    DateTime Function()? clock,
    bool createCameraController = true,
  }) : _clock = clock ?? DateTime.now,
       controller = createCameraController
           ? MobileScannerController(
               detectionSpeed: DetectionSpeed.normal,
               facing: CameraFacing.back,
             )
           : null;

  final Duration cooldown;
  final DateTime Function() _clock;
  final MobileScannerController? controller;

  final StreamController<String> _scansController =
      StreamController<String>.broadcast();

  bool _started = false;
  bool _torchOn = false;
  String? _lastCode;
  DateTime? _lastAt;

  bool get torchEnabled => _torchOn;

  @override
  Stream<String> get scans => _scansController.stream;

  @override
  void start() {
    if (_started) return;
    _started = true;
    unawaited(_startCamera());
  }

  Future<void> _startCamera() async {
    try {
      await controller?.start();
    } catch (_) {
      // Camera unavailable (permissions/simulator): manual fallback stays usable.
    }
  }

  @override
  void stop() {
    if (!_started) return;
    _started = false;
    unawaited(_stopCamera());
  }

  Future<void> _stopCamera() async {
    try {
      await controller?.stop();
    } catch (_) {}
  }

  Future<void> toggleTorch() async {
    try {
      await controller?.toggleTorch();
      _torchOn = !_torchOn;
    } catch (_) {}
  }

  /// Feeds a detected barcode string from [MobileScanner] or tests.
  ///
  /// Returns `true` when accepted (not blank and not within [cooldown] of the
  /// same code).
  bool feedScan(String rawCode) {
    final code = rawCode.trim();
    if (code.isEmpty || _scansController.isClosed) return false;
    final now = _clock();
    if (_lastCode == code &&
        _lastAt != null &&
        now.difference(_lastAt!) < cooldown) {
      return false;
    }
    _lastCode = code;
    _lastAt = now;
    _scansController.add(code);
    return true;
  }

  void dispose() {
    stop();
    try {
      controller?.dispose();
    } catch (_) {}
    if (!_scansController.isClosed) {
      unawaited(_scansController.close());
    }
  }
}

class _ScanStatus {
  const _ScanStatus({
    required this.code,
    required this.found,
    required this.message,
  });

  final String code;
  final bool found;
  final String message;
}

/// Mobile camera barcode scanner bottom sheet supporting continuous scan,
/// audio beep + haptic feedback, unknown-barcode search fallback, and direct
/// test/manual entry.
class MobileCameraScannerSheet extends StatefulWidget {
  const MobileCameraScannerSheet({
    super.key,
    required this.posCubit,
    this.scannerService,
    this.soundService,
    this.hapticsService,
    this.viewfinderBuilder,
    this.onReviewCart,
    this.onSearchCode,
  });

  final PosCubit posCubit;
  final BarcodeScannerService? scannerService;
  final FeedbackSoundService? soundService;
  final HapticsService? hapticsService;
  final WidgetBuilder? viewfinderBuilder;
  final VoidCallback? onReviewCart;
  final ValueChanged<String>? onSearchCode;

  static Future<void> show(
    BuildContext context, {
    required PosCubit posCubit,
    BarcodeScannerService? scannerService,
    FeedbackSoundService? soundService,
    HapticsService? hapticsService,
    WidgetBuilder? viewfinderBuilder,
    VoidCallback? onReviewCart,
    ValueChanged<String>? onSearchCode,
  }) {
    return showAppBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MobileCameraScannerSheet(
        posCubit: posCubit,
        scannerService: scannerService,
        soundService: soundService,
        hapticsService: hapticsService,
        viewfinderBuilder: viewfinderBuilder,
        onReviewCart: onReviewCart,
        onSearchCode: onSearchCode,
      ),
    );
  }

  @override
  State<MobileCameraScannerSheet> createState() =>
      _MobileCameraScannerSheetState();
}

class _MobileCameraScannerSheetState extends State<MobileCameraScannerSheet> {
  late final BarcodeScannerService _scanner;
  late final bool _ownsScanner;
  StreamSubscription<String>? _sub;

  final _manualController = TextEditingController();
  bool _continuous = true;
  bool _torchOn = false;
  bool _processing = false;
  _ScanStatus? _status;

  FeedbackSoundService? get _sound =>
      widget.soundService ??
      (sl.isRegistered<FeedbackSoundService>()
          ? sl<FeedbackSoundService>()
          : null);

  HapticsService? get _haptics =>
      widget.hapticsService ??
      (sl.isRegistered<HapticsService>() ? sl<HapticsService>() : null);

  @override
  void initState() {
    super.initState();
    if (widget.scannerService != null) {
      _scanner = widget.scannerService!;
      _ownsScanner = false;
    } else {
      _scanner = CameraBarcodeScannerService();
      _ownsScanner = true;
    }
    _scanner.start();
    _sub = _scanner.scans.listen((code) => unawaited(_handleCode(code)));
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    _manualController.dispose();
    _scanner.stop();
    if (_ownsScanner && _scanner is CameraBarcodeScannerService) {
      _scanner.dispose();
    }
    super.dispose();
  }

  void _beep(FeedbackSound sound) {
    final s = _sound;
    if (s != null) {
      s.play(sound);
      return;
    }
    if (kIsWeb) return;
    try {
      SystemSound.play(
        sound == FeedbackSound.success
            ? SystemSoundType.click
            : SystemSoundType.alert,
      );
    } catch (_) {}
  }

  Future<void> _handleCode(String rawCode) async {
    final code = rawCode.trim();
    if (code.isEmpty || _processing || !mounted) return;
    _processing = true;
    try {
      final item = await widget.posCubit.getListItemByBarcode(code);
      if (!mounted) return;
      if (item == null) {
        _beep(FeedbackSound.error);
        unawaited(_haptics?.heavy());
        setState(() {
          _status = _ScanStatus(
            code: code,
            found: false,
            message:
                AppLocalizations.of(context)?.barcodeNotFoundMessage(code) ??
                'Unknown barcode: $code',
          );
        });
        return;
      }

      final added = await MobilePosAddHelper.add(
        context,
        widget.posCubit,
        item,
        qty: Decimal.one,
      );
      if (!mounted) return;
      if (added) {
        _beep(FeedbackSound.success);
        unawaited(_haptics?.medium());
        setState(() {
          _status = _ScanStatus(
            code: code,
            found: true,
            message: 'Added · ${item.name}',
          );
        });
        if (!_continuous) {
          Navigator.of(context).pop();
        }
      }
    } finally {
      _processing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final cam = _scanner is CameraBarcodeScannerService ? _scanner : null;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppDesignSpacing.md,
        AppDesignSpacing.md12,
        AppDesignSpacing.md,
        AppDesignSpacing.md + bottomInset,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: AppDesignColors.borderSubtle,
                borderRadius: AppDesignRadii.pillRadius,
              ),
            ),
          ),
          const SizedBox(height: AppDesignSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n?.scanBarcodeTitle ?? 'Scan barcode',
                  style: AppDesignTypography.headlineMd,
                ),
              ),
              if (cam != null)
                AppIconCircleButton(
                  icon: AppIcons.flashlight,
                  semanticLabel: 'Toggle flash',
                  backgroundColor: _torchOn
                      ? AppDesignColors.primaryTint
                      : AppDesignColors.surfaceWell,
                  borderColor: _torchOn
                      ? AppDesignColors.primary
                      : AppDesignColors.borderSubtle,
                  iconColor: _torchOn
                      ? AppDesignColors.primary
                      : AppDesignColors.textPrimary,
                  onPressed: () async {
                    await cam.toggleTorch();
                    if (mounted) {
                      setState(() => _torchOn = cam.torchEnabled);
                    }
                  },
                ),
              const SizedBox(width: AppDesignSpacing.xs),
              AppIconCircleButton(
                icon: AppIcons.close,
                semanticLabel: 'Close scanner',
                backgroundColor: AppDesignColors.surfaceWell,
                borderColor: null,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
          const SizedBox(height: AppDesignSpacing.md12),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 220,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (widget.viewfinderBuilder != null)
                    widget.viewfinderBuilder!(context)
                  else if (cam?.controller != null)
                    MobileScanner(
                      controller: cam!.controller,
                      onDetect: (capture) {
                        for (final barcode in capture.barcodes) {
                          final raw = barcode.rawValue;
                          if (raw != null && cam.feedScan(raw)) {
                            break;
                          }
                        }
                      },
                      errorBuilder: (_, __, ___) => const _CameraUnavailableBox(
                        message: 'Camera preview unavailable on this device.',
                      ),
                    )
                  else
                    const _CameraUnavailableBox(
                      message: 'Align product barcode inside the frame.',
                    ),
                  IgnorePointer(
                    child: Center(
                      child: Container(
                        width: 220,
                        height: 112,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _status == null
                                ? AppDesignColors.mintAccent
                                : (_status!.found
                                    ? AppDesignColors.jama
                                    : AppDesignColors.warning),
                            width: 2.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppDesignSpacing.sm),
          Row(
            children: [
              AppCategoryChip(
                label: 'Continuous scan',
                selected: _continuous,
                onTap: () => setState(() => _continuous = !_continuous),
              ),
              const Spacer(),
              BlocBuilder<PosCubit, PosState>(
                bloc: widget.posCubit,
                builder: (context, state) {
                  if (state.cartItems.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  return TextButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onReviewCart?.call();
                    },
                    child: Text(
                      'Cart · ${state.cartItems.length} (${formatPKR(state.displayGrandTotal, hideZeroDecimals: true)})',
                      style: AppDesignTypography.labelMd.copyWith(
                        color: AppDesignColors.primary,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          if (_status != null) ...[
            const SizedBox(height: AppDesignSpacing.xs),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: _status!.found
                    ? AppDesignColors.primaryTint
                    : AppDesignColors.warningTint,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _status!.found
                      ? AppDesignColors.primary
                      : AppDesignColors.warning,
                ),
              ),
              child: Row(
                children: [
                  AppIcon(
                    _status!.found ? AppIcons.verified : AppIcons.warning,
                    size: 18,
                    color: _status!.found
                        ? AppDesignColors.primary
                        : AppDesignColors.warning,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _status!.message,
                      style: AppDesignTypography.labelMd.copyWith(
                        color: _status!.found
                            ? AppDesignColors.primary
                            : AppDesignColors.textPrimary,
                      ),
                    ),
                  ),
                  if (!_status!.found && widget.onSearchCode != null)
                    TextButton(
                      onPressed: () {
                        final code = _status!.code;
                        Navigator.of(context).pop();
                        widget.onSearchCode!(code);
                      },
                      child: const Text('Search'),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppDesignSpacing.sm),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  hint: 'Enter barcode manually',
                  controller: _manualController,
                  keyboardType: TextInputType.text,
                  onChanged: (_) {},
                ),
              ),
              const SizedBox(width: AppDesignSpacing.sm),
              AppButton(
                label: 'Add',
                height: 48,
                onPressed: () {
                  final text = _manualController.text.trim();
                  if (text.isNotEmpty) {
                    _manualController.clear();
                    unawaited(_handleCode(text));
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CameraUnavailableBox extends StatelessWidget {
  const _CameraUnavailableBox({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppDesignColors.textPrimary.withValues(alpha: 0.92),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppDesignSpacing.md),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: AppDesignTypography.bodySm.copyWith(color: Colors.white),
          ),
        ),
      ),
    );
  }
}
