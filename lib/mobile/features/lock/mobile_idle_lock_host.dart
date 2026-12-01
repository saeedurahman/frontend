import 'dart:async';

import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/security/idle_lock_service.dart';
import 'package:frantend/core/security/pin_security_service.dart';
import 'package:frantend/core/session/session_services.dart';
import 'package:frantend/core/storage/secure_storage.dart';
import 'package:frantend/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:frantend/features/auth/data/datasources/pin_device_cache.dart';
import 'package:frantend/features/auth/domain/offline/offline_credential_verifier.dart';
import 'package:frantend/features/auth/domain/repositories/auth_repository.dart';
import 'package:frantend/features/auth/presentation/widgets/pin_keypad.dart';
import 'package:frantend/mobile/features/auth/mobile_pin_pad.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:frantend/shared/widgets/layout/sign_out_flow.dart'
    show pendingWorkMessage;

/// Mobile idle-lock boundary that keeps underlying routes & cart state mounted
/// while blocking pointer and focus interaction under [MobileIdleLockScreen].
class MobileIdleLockHost extends StatelessWidget {
  const MobileIdleLockHost({
    super.key,
    required this.service,
    required this.child,
    this.lockScreenBuilder,
  });

  final IdleLockService service;
  final Widget child;
  final WidgetBuilder? lockScreenBuilder;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => service.recordActivity(),
      onPointerMove: (_) => service.recordActivity(),
      onPointerSignal: (_) => service.recordActivity(),
      child: ValueListenableBuilder<bool>(
        valueListenable: service.locked,
        builder: (context, isLocked, _) {
          return Stack(
            fit: StackFit.expand,
            children: [
              ExcludeFocus(
                excluding: isLocked,
                child: IgnorePointer(ignoring: isLocked, child: child),
              ),
              if (isLocked)
                Positioned.fill(
                  child: lockScreenBuilder?.call(context) ??
                      MobileIdleLockScreen(service: service),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Mobile idle lock overlay matching `idle_lock_390x844.png`.
/// Unlocks via real [AuthRepository.pinLogin] or password + offline verifier.
class MobileIdleLockScreen extends StatefulWidget {
  const MobileIdleLockScreen({
    super.key,
    required this.service,
    this.authRepository,
    this.authLocalDataSource,
    this.pinDeviceCache,
    this.pinSecurityService,
    this.offlineVerifier,
    this.secureStorage,
    this.onSignOut,
    this.initialUserName,
    this.initialShopLabel,
    this.preservedSummary,
  });

  final IdleLockService service;
  final AuthRepository? authRepository;
  final AuthLocalDataSource? authLocalDataSource;
  final PinDeviceCache? pinDeviceCache;
  final PinSecurityService? pinSecurityService;
  final OfflineCredentialVerifier? offlineVerifier;
  final SecureStorage? secureStorage;
  final Future<void> Function()? onSignOut;
  final String? initialUserName;
  final String? initialShopLabel;
  final String? preservedSummary;

  @override
  State<MobileIdleLockScreen> createState() => _MobileIdleLockScreenState();
}

class _MobileIdleLockScreenState extends State<MobileIdleLockScreen> {
  String _pin = '';
  String? _error;
  bool _busy = false;
  late String _userName = widget.initialUserName ?? '';
  String _userPhone = '';
  String _userId = '';
  late String _slug = widget.initialShopLabel ?? '';
  bool _hasPin = true;
  bool _usePassword = false;
  bool _obscurePassword = true;
  final TextEditingController _passwordController = TextEditingController();
  int _cooldown = 0;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    unawaited(_loadUser());
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _loadUser() async {
    final localDs = widget.authLocalDataSource ??
        (sl.isRegistered<AuthLocalDataSource>() ? sl<AuthLocalDataSource>() : null);
    final storage = widget.secureStorage ??
        (sl.isRegistered<SecureStorage>() ? sl<SecureStorage>() : null);
    final cacheService = widget.pinDeviceCache ??
        (sl.isRegistered<PinDeviceCache>() ? sl<PinDeviceCache>() : null);
    final pinSec = widget.pinSecurityService ??
        (sl.isRegistered<PinSecurityService>() ? sl<PinSecurityService>() : null);

    final user = await localDs?.getCachedUser();
    final userId = user?.id ?? await storage?.getUserId();
    final cache = await cacheService?.read();
    final slug = cache?.businessSlug.trim() ?? user?.businessSlug ?? _slug;

    var hasPin = true;
    if (userId != null && userId.isNotEmpty && pinSec != null) {
      hasPin = await pinSec.hasPin(userId: userId, slug: slug);
    }

    if (mounted) {
      setState(() {
        if (user?.name.isNotEmpty == true) _userName = user!.name;
        _userPhone = user?.phone ?? '';
        _userId = userId ?? '';
        _slug = slug;
        _hasPin = hasPin;
        if (!hasPin) _usePassword = true;
      });
    }
  }

  void _onDigit(String digit) {
    if (_busy || _cooldown > 0 || _pin.length >= kMaxPinLength) return;
    setState(() {
      _pin += digit;
      _error = null;
    });
    if (_pin.length == kMaxPinLength) {
      unawaited(_submitPin());
    }
  }

  void _onBackspace() {
    if (_busy || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _submitPin() async {
    if (!isValidPin(_pin) || _busy || _cooldown > 0) return;
    setState(() => _busy = true);

    final storage = widget.secureStorage ??
        (sl.isRegistered<SecureStorage>() ? sl<SecureStorage>() : null);
    final cacheService = widget.pinDeviceCache ??
        (sl.isRegistered<PinDeviceCache>() ? sl<PinDeviceCache>() : null);
    final authRepo = widget.authRepository ??
        (sl.isRegistered<AuthRepository>() ? sl<AuthRepository>() : null);

    final userId = _userId.isNotEmpty ? _userId : await storage?.getUserId();
    final slug = _slug.isNotEmpty
        ? _slug
        : (await cacheService?.read())?.businessSlug.trim() ?? '';
    if (userId == null || slug.isEmpty || authRepo == null) {
      _fail('PIN unlock is not available. Sign out and sign in again.');
      return;
    }

    final result = await authRepo.pinLogin(
      businessSlug: slug,
      userId: userId,
      pinCode: _pin,
    );
    if (!mounted) return;
    result.fold(
      (failure) {
        if (failure is RateLimitFailure) {
          _startCooldown(failure.retryAfterSeconds);
        }
        _fail(failure.message);
      },
      (_) => widget.service.unlock(),
    );
  }

  Future<void> _submitPassword() async {
    final password = _passwordController.text;
    if (password.isEmpty || _busy || _cooldown > 0) return;
    setState(() => _busy = true);

    final authRepo = widget.authRepository ??
        (sl.isRegistered<AuthRepository>() ? sl<AuthRepository>() : null);
    final verifier = widget.offlineVerifier ??
        (sl.isRegistered<OfflineCredentialVerifier>()
            ? sl<OfflineCredentialVerifier>()
            : null);

    var verified = false;
    String? errorMessage;

    if (authRepo != null) {
      try {
        final phone = _userPhone.isNotEmpty ? _userPhone : _userName;
        final result = await authRepo.login(
          phone: phone,
          password: password,
          businessSlug: _slug.isNotEmpty ? _slug : null,
        );
        result.fold(
          (failure) {
            if (failure is NetworkFailure) {
              // Fall back to offline verifier below.
            } else if (failure is RateLimitFailure) {
              _startCooldown(failure.retryAfterSeconds);
              errorMessage = failure.message;
            } else {
              errorMessage = failure.message;
            }
          },
          (_) => verified = true,
        );
      } catch (_) {}
    }

    if (!verified && errorMessage == null && verifier != null) {
      var offlineResult = await verifier.verify(
        kind: OfflineCredentialKind.password,
        identity: _userPhone,
        secret: password,
        tenantKey: _slug.isNotEmpty ? _slug : null,
      );
      if (offlineResult is OfflineNotEnrolled && _userId.isNotEmpty) {
        offlineResult = await verifier.verify(
          kind: OfflineCredentialKind.password,
          identity: _userId,
          secret: password,
          tenantKey: _slug.isNotEmpty ? _slug : null,
        );
      }

      if (offlineResult is OfflineVerified) {
        verified = true;
      } else if (offlineResult is OfflineWrongSecret) {
        errorMessage =
            'Incorrect password. ${offlineResult.attemptsLeft} attempts remaining.';
      } else if (offlineResult is OfflineLockedOut) {
        errorMessage = 'Account locked due to too many failed attempts.';
      } else if (offlineResult is OfflineNotEnrolled) {
        errorMessage = 'Offline password verification is not available.';
      }
    }

    if (!mounted) return;
    if (verified) {
      widget.service.unlock();
    } else {
      _fail(errorMessage ?? 'Invalid password');
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _pin = '';
      _error = message;
    });
  }

  void _startCooldown(int seconds) {
    _cooldownTimer?.cancel();
    setState(() => _cooldown = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() => _cooldown = _cooldown > 0 ? _cooldown - 1 : 0);
      if (_cooldown <= 0) timer.cancel();
    });
  }

  Future<void> _signOut() async {
    if (widget.onSignOut != null) {
      await widget.onSignOut!();
      return;
    }
    final blocked = await SessionServices.logout();
    if (blocked != null && mounted) {
      setState(() => _error = pendingWorkMessage(blocked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final subtitleWho = [
      if (_userName.isNotEmpty) _userName,
      if (_slug.isNotEmpty) _slug,
    ].join(' · ');

    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppDesignSpacing.screenHorizontal,
              AppDesignSpacing.md,
              AppDesignSpacing.screenHorizontal,
              AppDesignSpacing.lg,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - 40).clamp(0.0, 2000.0),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    children: [
                      if (widget.preservedSummary != null)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: AppDesignColors.primaryTint,
                            borderRadius: AppDesignRadii.inputRadius,
                            border: Border.all(
                              color: AppDesignColors.primary
                                  .withValues(alpha: 0.2),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const AppIcon(
                                AppIcons.cart,
                                size: 16,
                                color: AppDesignColors.primary,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  widget.preservedSummary!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppDesignTypography.labelMd
                                      .copyWith(color: AppDesignColors.primary)
                                      .tnum,
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: AppDesignSpacing.md),
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          color: AppDesignColors.surfaceCard,
                          borderRadius: BorderRadius.circular(18),
                          border:
                              Border.all(color: AppDesignColors.borderSubtle),
                        ),
                        child: const Center(
                          child: AppIcon(
                            AppIcons.lock,
                            size: 28,
                            color: AppDesignColors.primary,
                            duotoneColor: AppDesignColors.primaryTint,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppDesignSpacing.md12),
                      Text(
                        l10n?.screenLockedTitle ?? 'Screen locked',
                        style: AppDesignTypography.headlineMd,
                      ),
                      if (subtitleWho.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitleWho,
                          textAlign: TextAlign.center,
                          style: AppDesignTypography.bodySm,
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        _usePassword
                            ? (l10n?.enterPasswordToContinue ??
                                'Enter your password to continue')
                            : (l10n?.enterPinToContinue ??
                                'Enter your PIN to continue'),
                        textAlign: TextAlign.center,
                        style: AppDesignTypography.bodySm,
                      ),
                      if (!_usePassword) ...[
                        const SizedBox(height: AppDesignSpacing.md),
                        MobilePinDots(
                          length: _pin.length,
                          maxLength: kMaxPinLength,
                          hasError: _error != null,
                        ),
                      ],
                      if (_cooldown > 0 || _error != null) ...[
                        const SizedBox(height: AppDesignSpacing.md12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AppDesignSpacing.sm),
                          decoration: BoxDecoration(
                            color: _cooldown > 0
                                ? AppDesignColors.warningTint
                                : AppDesignColors.udhaarTint,
                            borderRadius: AppDesignRadii.inputRadius,
                          ),
                          child: Text(
                            _cooldown > 0
                                ? (l10n?.tryAgainInSeconds(_cooldown) ??
                                    'Try again in ${_cooldown}s')
                                : _error!,
                            textAlign: TextAlign.center,
                            style: AppDesignTypography.bodySm.copyWith(
                              color: _cooldown > 0
                                  ? AppDesignColors.warningText
                                  : AppDesignColors.udhaar,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppDesignSpacing.md),
                  if (_usePassword)
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppTextField(
                            controller: _passwordController,
                            label: l10n?.passwordLabel ?? 'Password',
                            hint: '••••••••',
                            prefixIcon: AppIcons.lock,
                            obscureText: _obscurePassword,
                            suffix: IconButton(
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              icon: AppIcon(
                                _obscurePassword
                                    ? AppIcons.eye
                                    : AppIcons.eyeOff,
                                size: 20,
                                color: AppDesignColors.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppDesignSpacing.md12),
                          AppButton(
                            label: l10n?.signInButton ?? 'Unlock',
                            expand: true,
                            loading: _busy,
                            onPressed: _cooldown > 0
                                ? null
                                : () => unawaited(_submitPassword()),
                          ),
                          if (_hasPin) ...[
                            const SizedBox(height: AppDesignSpacing.xs),
                            AppButton(
                              label: l10n?.unlockWithPin ?? 'Use PIN instead',
                              variant: AppButtonVariant.ghost,
                              expand: true,
                              onPressed: _busy
                                  ? null
                                  : () => setState(() {
                                        _usePassword = false;
                                        _error = null;
                                      }),
                            ),
                          ],
                        ],
                      ),
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        MobileNumericPinPad(
                          enabled: !_busy && _cooldown == 0,
                          clearLabel: l10n?.clearLabel ?? 'Clear',
                          onDigit: _onDigit,
                          onBackspace: _onBackspace,
                          onClear: () => setState(() => _pin = ''),
                        ),
                        const SizedBox(height: AppDesignSpacing.sm),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: AppButton(
                                label: l10n?.unlockWithPassword ??
                                    'Use password instead',
                                variant: AppButtonVariant.ghost,
                                onPressed: _busy
                                    ? null
                                    : () => setState(() {
                                          _usePassword = true;
                                          _error = null;
                                        }),
                              ),
                            ),
                            Expanded(
                              child: AppButton(
                                label: l10n?.switchUserOrSignOut ??
                                    'Switch user / sign out',
                                variant: AppButtonVariant.ghost,
                                onPressed: _busy ? null : _signOut,
                              ),
                            ),
                          ],
                        ),
                      ],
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
