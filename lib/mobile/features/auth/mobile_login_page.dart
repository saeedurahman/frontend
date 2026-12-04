import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/brand/app_brand.dart';
import 'package:frantend/core/connectivity/connectivity_probe.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/user_error_message.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/features/auth/data/datasources/pin_device_cache.dart';
import 'package:frantend/features/auth/domain/entities/user.dart';
import 'package:frantend/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:frantend/features/auth/presentation/cubit/auth_state.dart';
import 'package:frantend/features/auth/presentation/cubit/pin_login_cubit.dart';
import 'package:frantend/features/auth/presentation/cubit/pin_login_state.dart';
import 'package:frantend/features/auth/presentation/widgets/pin_keypad.dart';
import 'package:frantend/mobile/features/auth/mobile_demo_types_page.dart';
import 'package:frantend/mobile/features/auth/mobile_pin_pad.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

enum _LoginMode { password, pin }

/// Production mobile sign-in screen supporting Phone & Password, Quick PIN,
/// offline saved credentials, and classified error/lock/rate-limit states.
class MobileLoginPage extends StatefulWidget {
  const MobileLoginPage({
    super.key,
    required this.onAuthenticated,
    this.authCubit,
    this.pinLoginCubit,
    this.connectivityProbe,
    this.initialOffline,
    this.onOpenDebugGallery,
  });

  final ValueChanged<User> onAuthenticated;
  final AuthCubit? authCubit;
  final PinLoginCubit? pinLoginCubit;
  final ConnectivityProbe? connectivityProbe;
  final bool? initialOffline;
  final VoidCallback? onOpenDebugGallery;

  @override
  State<MobileLoginPage> createState() => _MobileLoginPageState();
}

class _MobileLoginPageState extends State<MobileLoginPage> {
  late final AuthCubit _authCubit = widget.authCubit ?? sl<AuthCubit>();
  late final PinLoginCubit _pinCubit =
      widget.pinLoginCubit ?? sl<PinLoginCubit>();
  late final bool _ownsAuthCubit = widget.authCubit == null;
  late final bool _ownsPinCubit = widget.pinLoginCubit == null;

  StreamSubscription<ReachabilityStatus>? _connectivitySub;
  bool _isOffline = false;
  _LoginMode _mode = _LoginMode.password;
  bool _obscurePassword = true;
  bool _showShopCode = false;
  String _pin = '';

  @override
  void initState() {
    super.initState();
    unawaited(_pinCubit.init());
    final probe = widget.connectivityProbe ??
        (sl.isRegistered<ConnectivityProbe>() ? sl<ConnectivityProbe>() : null);
    _isOffline = widget.initialOffline ??
        (probe != null && probe.current != ReachabilityStatus.online);
    if (widget.initialOffline == null && probe != null) {
      _connectivitySub = probe.status.listen((status) {
        if (!mounted) return;
        setState(() => _isOffline = status != ReachabilityStatus.online);
      });
    }
  }

  @override
  void dispose() {
    unawaited(_connectivitySub?.cancel());
    if (_ownsAuthCubit) unawaited(_authCubit.close());
    if (_ownsPinCubit) unawaited(_pinCubit.close());
    super.dispose();
  }

  void _onDigit(String digit) {
    if (_authCubit.isCoolingDown || _pin.length >= kMaxPinLength) return;
    setState(() => _pin += digit);
    if (_pin.length == kMaxPinLength) {
      _submitPin();
    }
  }

  void _onBackspace() {
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  void _submitPin() {
    if (!isValidPin(_pin) || _authCubit.isCoolingDown) return;
    final pinState = _pinCubit.state;
    if (pinState is! PinLoginReady) return;
    unawaited(
      _authCubit.pinLogin(
        businessSlug: pinState.businessSlug,
        userId: pinState.selectedStaffId,
        pin: _pin,
      ),
    );
  }

  void _showOwnerHelpDialog() {
    final l10n = AppLocalizations.of(context);
    showAppConfirmDialog(
      context: context,
      title: l10n?.accountLockedTitle ?? 'Account locked for safety',
      message:
          'Too many wrong password or PIN tries locked this account. '
          'Ask your shop owner to unlock your user or contact '
          '${AppBrand.current.supportLabel}.',
      confirmLabel: 'OK',
      cancelLabel: l10n?.cancel ?? 'Close',
    );
  }

  void _openStaffSheet(PinLoginReady ready) {
    final l10n = AppLocalizations.of(context);
    showAppBottomSheet<void>(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppDesignSpacing.screenHorizontal,
          AppDesignSpacing.sm,
          AppDesignSpacing.screenHorizontal,
          AppDesignSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n?.selectStaffMember ?? 'Select staff member',
                    style: AppDesignTypography.headlineSm,
                  ),
                ),
                AppIconCircleButton(
                  icon: AppIcons.close,
                  semanticLabel: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            for (final staff in ready.staff) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _StaffOptionTile(
                  staff: staff,
                  businessSlug: ready.businessSlug,
                  selected: staff.id == ready.selectedStaffId,
                  onTap: () {
                    _pinCubit.selectStaff(staff.id);
                    Navigator.of(context).pop();
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      body: SafeArea(
        child: BlocConsumer<AuthCubit, AuthState>(
          bloc: _authCubit,
          listener: (context, state) {
            state.maybeWhen(
              authenticated: (user) => widget.onAuthenticated(user),
              error: (msg) {
                if (msg == AuthCubit.businessSlugRequiredMessage) {
                  setState(() => _showShopCode = true);
                }
                if (_mode == _LoginMode.pin && _pin.isNotEmpty) {
                  setState(() => _pin = '');
                }
              },
              orElse: () {},
            );
          },
          builder: (context, authState) {
            final isLoading = authState is AuthLoading;
            final rawError = authState is AuthError ? authState.message : null;
            final errorText =
                rawError == null ? null : UserErrorMessage.clean(rawError);

            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(
                AppDesignSpacing.screenHorizontal,
                AppDesignSpacing.md,
                AppDesignSpacing.screenHorizontal,
                AppDesignSpacing.lg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _LoginHeader(
                    isOffline: _isOffline,
                    onOpenDebugGallery:
                        !kReleaseMode ? widget.onOpenDebugGallery : null,
                  ),
                  if (_isOffline) ...[
                    const SizedBox(height: AppDesignSpacing.md12),
                    AppOfflineBanner(
                      message:
                          l10n?.offlineSignInBanner ??
                          'Offline · Signing in from saved phone credentials',
                    ),
                  ],
                  const SizedBox(height: AppDesignSpacing.md12),
                  AppSegmentedTabs<_LoginMode>(
                    selected: _mode,
                    onChanged: (next) => setState(() => _mode = next),
                    items: [
                      AppSegmentedTabItem(
                        value: _LoginMode.password,
                        label: l10n?.phoneAndPassword ?? 'Phone & Password',
                        icon: AppIcons.phone,
                      ),
                      AppSegmentedTabItem(
                        value: _LoginMode.pin,
                        label: l10n?.quickPin ?? 'Quick PIN',
                        icon: AppIcons.pinPad,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppDesignSpacing.md12),
                  if (errorText != null) ...[
                    ValueListenableBuilder<int>(
                      valueListenable: _authCubit.cooldownSeconds,
                      builder: (_, cooldown, __) => _AuthErrorBanner(
                        message: errorText,
                        cooldownSeconds: cooldown,
                        onHelpTap: _showOwnerHelpDialog,
                      ),
                    ),
                    const SizedBox(height: AppDesignSpacing.md12),
                  ],
                  if (_mode == _LoginMode.password)
                    _buildPasswordForm(l10n, isLoading)
                  else
                    _buildPinForm(
                      l10n,
                      isLoading,
                      hasPinError: authState is AuthError,
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPasswordForm(AppLocalizations? l10n, bool isLoading) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                controller: _authCubit.phoneController,
                label: l10n?.phoneNumberLabel ?? 'Phone number',
                hint: '0300 4128910',
                prefixIcon: AppIcons.phone,
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: AppDesignSpacing.md12),
              AppTextField(
                controller: _authCubit.passwordController,
                label: l10n?.passwordLabel ?? 'Password',
                hint: '••••••••',
                prefixIcon: AppIcons.lock,
                obscureText: _obscurePassword,
                suffix: IconButton(
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                  icon: AppIcon(
                    _obscurePassword ? AppIcons.eye : AppIcons.eyeOff,
                    size: 20,
                    color: AppDesignColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: AppDesignSpacing.xs),
              InkWell(
                onTap: () => setState(() => _showShopCode = !_showShopCode),
                borderRadius: AppDesignRadii.inputRadius,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      const AppIcon(
                        AppIcons.branch,
                        size: 16,
                        color: AppDesignColors.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _showShopCode
                              ? (l10n?.hideShopCode ?? 'Hide shop code')
                              : (l10n?.addShopCodeOptional ??
                                  'Add shop code (optional)'),
                          style: AppDesignTypography.labelMd.copyWith(
                            color: AppDesignColors.primary,
                          ),
                        ),
                      ),
                      const AppIcon(
                        AppIcons.chevronDown,
                        size: 16,
                        color: AppDesignColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
              if (_showShopCode) ...[
                const SizedBox(height: AppDesignSpacing.xs),
                AppTextField(
                  controller: _authCubit.businessSlugController,
                  label: l10n?.shopCodeLabel ?? 'Shop code',
                  hint: 'sehat-pharmacy',
                  prefixIcon: AppIcons.branch,
                ),
              ],
              const SizedBox(height: AppDesignSpacing.md12),
              ValueListenableBuilder<int>(
                valueListenable: _authCubit.cooldownSeconds,
                builder: (_, cooldown, __) {
                  final waiting = cooldown > 0;
                  return AppButton(
                    label: waiting
                        ? (l10n?.tryAgainInSeconds(cooldown) ??
                            'Try again in ${cooldown}s')
                        : (l10n?.signInButton ?? 'Sign in'),
                    expand: true,
                    loading: isLoading,
                    onPressed:
                        waiting ? null : () => unawaited(_authCubit.login()),
                  );
                },
              ),
              const SizedBox(height: AppDesignSpacing.sm),
              AppButton(
                label: 'Try demo',
                variant: AppButtonVariant.secondary,
                expand: true,
                onPressed: isLoading
                    ? null
                    : () => unawaited(
                          MobileDemoTypesPage.open(
                            context,
                            authCubit: _authCubit,
                          ),
                        ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppDesignSpacing.md),
        Center(
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            children: [
              Text(
                l10n?.switchToPinPrompt ?? 'Signed in before on this phone?',
                style: AppDesignTypography.bodySm,
              ),
              InkWell(
                onTap: () => setState(() => _mode = _LoginMode.pin),
                borderRadius: AppDesignRadii.pillRadius,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  child: Text(
                    l10n?.switchToPinAction ?? 'Switch to PIN',
                    style: AppDesignTypography.labelMd.copyWith(
                      color: AppDesignColors.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          l10n?.worksOfflineHint ?? 'Works offline after your first sign-in',
          textAlign: TextAlign.center,
          style: AppDesignTypography.bodySm,
        ),
      ],
    );
  }

  Widget _buildPinForm(
    AppLocalizations? l10n,
    bool isLoading, {
    required bool hasPinError,
  }) {
    return BlocBuilder<PinLoginCubit, PinLoginState>(
      bloc: _pinCubit,
      builder: (context, pinState) {
        if (pinState is PinLoginLoading || pinState is PinLoginInitial) {
          return const AppCard(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: AppSkeletonBox(height: 52),
            ),
          );
        }
        if (pinState is PinLoginNeedsSetup || pinState is! PinLoginReady) {
          return AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n?.quickPin ?? 'Quick PIN',
                  style: AppDesignTypography.titleMd,
                ),
                const SizedBox(height: AppDesignSpacing.sm),
                Text(
                  l10n?.pinSetupNeeded ??
                      'Sign in with your phone number and password once on this phone before using Quick PIN.',
                  style: AppDesignTypography.bodyMd.copyWith(
                    color: AppDesignColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppDesignSpacing.md),
                AppButton(
                  label: l10n?.phoneAndPassword ?? 'Phone & Password',
                  variant: AppButtonVariant.secondary,
                  expand: true,
                  onPressed: () => setState(() => _mode = _LoginMode.password),
                ),
              ],
            ),
          );
        }

        final selected = pinState.staff.firstWhere(
          (s) => s.id == pinState.selectedStaffId,
          orElse: () => pinState.staff.first,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _StaffOptionTile(
              staff: selected,
              businessSlug: pinState.businessSlug,
              selected: false,
              trailingLabel: l10n?.change ?? 'Change',
              onTap: () => _openStaffSheet(pinState),
            ),
            const SizedBox(height: AppDesignSpacing.md12),
            Text(
              l10n?.enterStaffPin ?? 'Enter 6-digit staff PIN',
              textAlign: TextAlign.center,
              style: AppDesignTypography.labelMd.copyWith(
                color: AppDesignColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppDesignSpacing.md12),
            MobilePinDots(
              length: _pin.length,
              maxLength: kMaxPinLength,
              hasError: hasPinError,
            ),
            const SizedBox(height: AppDesignSpacing.md),
            MobileNumericPinPad(
              clearLabel: l10n?.clearLabel ?? 'Clear',
              onDigit: _onDigit,
              onBackspace: _onBackspace,
              onClear: () => setState(() => _pin = ''),
            ),
            const SizedBox(height: AppDesignSpacing.md12),
            ValueListenableBuilder<int>(
              valueListenable: _authCubit.cooldownSeconds,
              builder: (_, cooldown, __) {
                final waiting = cooldown > 0;
                return AppButton(
                  label: waiting
                      ? (l10n?.tryAgainInSeconds(cooldown) ??
                          'Try again in ${cooldown}s')
                      : (l10n?.signInWithPin ?? 'Sign in with PIN'),
                  expand: true,
                  loading: isLoading,
                  onPressed:
                      (waiting || !isValidPin(_pin)) ? null : _submitPin,
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class _LoginHeader extends StatelessWidget {
  const _LoginHeader({required this.isOffline, this.onOpenDebugGallery});

  final bool isOffline;
  final VoidCallback? onOpenDebugGallery;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppDesignColors.primaryTint,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Center(
            child: AppIcon(
              AppIcons.navKhata,
              size: 22,
              color: AppDesignColors.primary,
              duotoneColor: AppDesignColors.surfaceCard,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                AppBrand.current.appName,
                style: AppDesignTypography.headlineMd,
              ),
              Text(
                l10n?.signInToShop ?? 'Sign in to your shop',
                style: AppDesignTypography.bodySm,
              ),
            ],
          ),
        ),
        if (onOpenDebugGallery != null) ...[
          AppButton(
            label: 'Gallery',
            variant: AppButtonVariant.ghost,
            onPressed: onOpenDebugGallery,
          ),
          const SizedBox(width: 4),
        ],
        AppStatusPill(
          label: isOffline ? 'Offline' : 'Online',
          tone: isOffline ? AppStatusTone.warning : AppStatusTone.positive,
        ),
      ],
    );
  }
}

class _AuthErrorBanner extends StatelessWidget {
  const _AuthErrorBanner({
    required this.message,
    required this.cooldownSeconds,
    required this.onHelpTap,
  });

  final String message;
  final int cooldownSeconds;
  final VoidCallback onHelpTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isRateLimited = cooldownSeconds > 0;
    final lower = message.toLowerCase();
    final isLocked = !isRateLimited &&
        (lower.contains('locked') ||
            lower.contains('too many failed') ||
            lower.contains('blocked'));

    final bg = isRateLimited
        ? AppDesignColors.warningTint
        : AppDesignColors.udhaarTint;
    final fg =
        isRateLimited ? AppDesignColors.warningText : AppDesignColors.udhaar;
    final icon = isRateLimited
        ? AppIcons.promiseClock
        : (isLocked ? AppIcons.lock : AppIcons.error);

    return Container(
      padding: const EdgeInsets.all(AppDesignSpacing.md12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppDesignRadii.inputRadius,
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppIcon(
                icon,
                size: 18,
                color: fg,
                duotoneColor: AppDesignColors.surfaceCard,
              ),
              const SizedBox(width: AppDesignSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isRateLimited)
                      Text(
                        l10n?.tooManyTriesTitle ?? 'Too many sign-in tries',
                        style: AppDesignTypography.labelMd.copyWith(color: fg),
                      )
                    else if (isLocked)
                      Text(
                        l10n?.accountLockedTitle ?? 'Account locked for safety',
                        style: AppDesignTypography.labelMd.copyWith(color: fg),
                      ),
                    Text(
                      isRateLimited
                          ? (l10n?.tryAgainInSeconds(cooldownSeconds) ??
                              'Please wait ${cooldownSeconds}s before trying again.')
                          : message,
                      style: AppDesignTypography.bodySm.copyWith(
                        color: AppDesignColors.textPrimary,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (isLocked) ...[
            const SizedBox(height: AppDesignSpacing.sm),
            AppButton(
              label: l10n?.askOwnerHelp ?? 'Ask Owner / Help',
              variant: AppButtonVariant.secondary,
              expand: true,
              onPressed: onHelpTap,
            ),
          ],
        ],
      ),
    );
  }
}

class _StaffOptionTile extends StatelessWidget {
  const _StaffOptionTile({
    required this.staff,
    required this.businessSlug,
    required this.selected,
    required this.onTap,
    this.trailingLabel,
  });

  final PinStaffEntry staff;
  final String businessSlug;
  final bool selected;
  final VoidCallback onTap;
  final String? trailingLabel;

  String _initials(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length.clamp(0, 2)).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      backgroundColor:
          selected ? AppDesignColors.primaryTint : AppDesignColors.surfaceCard,
      borderColor:
          selected ? AppDesignColors.primary : AppDesignColors.borderSubtle,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: AppDesignColors.primaryTint,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                _initials(staff.fullName),
                style: AppDesignTypography.labelMd.copyWith(
                  color: AppDesignColors.primary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  staff.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppDesignTypography.labelMd,
                ),
                if (businessSlug.isNotEmpty)
                  Text(
                    businessSlug,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppDesignTypography.bodySm,
                  ),
              ],
            ),
          ),
          if (trailingLabel != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppDesignColors.surfaceWell,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(trailingLabel!, style: AppDesignTypography.labelSm),
                  const SizedBox(width: 4),
                  const AppIcon(AppIcons.chevronDown, size: 14),
                ],
              ),
            )
          else if (selected)
            const AppIcon(
              AppIcons.verified,
              size: 18,
              color: AppDesignColors.primary,
              duotoneColor: AppDesignColors.surfaceCard,
            ),
        ],
      ),
    );
  }
}
