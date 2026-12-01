import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/session/session_services.dart';
import 'package:frantend/features/subscription/presentation/contact_launcher.dart';
import 'package:frantend/features/subscription/presentation/cubit/subscription_cubit.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:intl/intl.dart';

/// Full-screen subscription block screen styled for mobile Pak Khata.
/// Reads live [SubscriptionCubit] (or optional overrides for preview/tests).
class MobileSubscriptionExpiredPage extends StatefulWidget {
  const MobileSubscriptionExpiredPage({
    super.key,
    this.cubit,
    this.shopName = '',
    this.openUrl = defaultUrlOpener,
    this.onSignOut,
    this.onRefreshOverride,
  });

  final SubscriptionCubit? cubit;
  final String shopName;
  final UrlOpener openUrl;
  final Future<void> Function()? onSignOut;
  final Future<bool> Function()? onRefreshOverride;

  @override
  State<MobileSubscriptionExpiredPage> createState() =>
      _MobileSubscriptionExpiredPageState();
}

class _MobileSubscriptionExpiredPageState
    extends State<MobileSubscriptionExpiredPage> {
  bool _checking = false;

  SubscriptionCubit? get _cubit =>
      widget.cubit ??
      (sl.isRegistered<SubscriptionCubit>() ? sl<SubscriptionCubit>() : null);

  String _headlineFor(SubscriptionState state, AppLocalizations? l10n) {
    switch (state.block?.code ?? state.status?.status) {
      case SubscriptionFailure.codeSuspended:
      case 'suspended':
        return l10n?.subscriptionSuspendedTitle ?? 'Your account is suspended';
      case SubscriptionFailure.codeCancelled:
      case 'cancelled':
      case 'canceled':
        return l10n?.subscriptionCancelledTitle ??
            'Your subscription was cancelled';
      default:
        return l10n?.subscriptionEndedTitle ?? 'Your subscription has ended';
    }
  }

  Future<void> _open(Uri? uri) async {
    if (uri == null) return;
    var opened = false;
    try {
      opened = await widget.openUrl(uri);
    } catch (_) {}
    if (!opened && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Could not open this link.')),
        );
    }
  }

  Future<void> _refresh(SubscriptionCubit? cubit) async {
    if (_checking) return;
    setState(() => _checking = true);
    var usable = false;
    if (widget.onRefreshOverride != null) {
      usable = await widget.onRefreshOverride!();
    } else if (cubit != null) {
      usable = await cubit.load();
    }
    if (!mounted) return;
    setState(() => _checking = false);
    if (!usable) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'We cannot see your payment yet. Please try again in a few '
              'minutes, or contact support.',
            ),
          ),
        );
    }
  }

  Future<void> _signOut() async {
    if (widget.onSignOut != null) {
      await widget.onSignOut!();
      return;
    }
    await SessionServices.logout();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cubit = _cubit;
    if (cubit == null) {
      return _buildBody(context, const SubscriptionState(), l10n, null);
    }
    return BlocBuilder<SubscriptionCubit, SubscriptionState>(
      bloc: cubit,
      builder: (context, state) => _buildBody(context, state, l10n, cubit),
    );
  }

  Widget _buildBody(
    BuildContext context,
    SubscriptionState state,
    AppLocalizations? l10n,
    SubscriptionCubit? cubit,
  ) {
    final contact = state.contact;
    final call = ContactLinks.call(contact);
    final whatsapp = ContactLinks.whatsapp(contact);
    final expiredAt = state.expiredAt;
    final formattedDate = expiredAt != null
        ? DateFormat('d MMM yyyy').format(expiredAt.toLocal())
        : null;
    final hasContact = call != null || whatsapp != null;

    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDesignSpacing.sm,
                  vertical: AppDesignSpacing.xs,
                ),
                child: AppButton(
                  key: const Key('mobile-sub-signout'),
                  label: l10n?.moreSignOut ?? 'Sign out',
                  variant: AppButtonVariant.ghost,
                  onPressed: () => unawaited(_signOut()),
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDesignSpacing.screenHorizontal,
                    vertical: AppDesignSpacing.md,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const AppEmptyIllustration(
                        AppIllustrations.subscriptionEnded,
                        width: 76,
                        height: 76,
                      ),
                      const SizedBox(height: AppDesignSpacing.md),
                      Text(
                        _headlineFor(state, l10n),
                        textAlign: TextAlign.center,
                        style: AppDesignTypography.headlineLg,
                      ),
                      const SizedBox(height: AppDesignSpacing.sm),
                      Text(
                        l10n?.subscriptionSafeHint ??
                            'Your shop records stay completely safe on our '
                                'servers. Renew your plan to keep billing '
                                'and syncing.',
                        textAlign: TextAlign.center,
                        style: AppDesignTypography.bodyMd.copyWith(
                          color: AppDesignColors.textSecondary,
                        ),
                      ),
                      if (widget.shopName.isNotEmpty ||
                          formattedDate != null) ...[
                        const SizedBox(height: AppDesignSpacing.lg),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AppDesignSpacing.md),
                          decoration: BoxDecoration(
                            color: AppDesignColors.surfaceCard,
                            borderRadius: AppDesignRadii.cardRadius,
                            border: Border.all(
                              color: AppDesignColors.borderSubtle,
                            ),
                          ),
                          child: Column(
                            children: [
                              if (widget.shopName.isNotEmpty)
                                _DetailRow(
                                  label: 'Shop',
                                  value: widget.shopName,
                                  valueColor: AppDesignColors.textPrimary,
                                ),
                              if (widget.shopName.isNotEmpty &&
                                  formattedDate != null)
                                const SizedBox(height: AppDesignSpacing.sm),
                              if (formattedDate != null)
                                _DetailRow(
                                  label: 'Plan ended',
                                  value: formattedDate,
                                  valueColor: AppDesignColors.udhaar,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppDesignSpacing.screenHorizontal,
                AppDesignSpacing.sm,
                AppDesignSpacing.screenHorizontal,
                AppDesignSpacing.md,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppButton(
                    key: const Key('mobile-sub-refresh'),
                    label: l10n?.subscriptionRefreshPaid ??
                        'I have paid, refresh',
                    variant: AppButtonVariant.primary,
                    expand: true,
                    loading: _checking,
                    onPressed: _checking ? null : () => _refresh(cubit),
                  ),
                  if (hasContact) ...[
                    const SizedBox(height: AppDesignSpacing.sm),
                    Row(
                      children: [
                        if (whatsapp != null)
                          Expanded(
                            child: AppButton(
                              key: const Key('mobile-sub-whatsapp'),
                              label:
                                  l10n?.subscriptionWhatsApp ?? 'WhatsApp',
                              leadingIcon: AppIcons.whatsapp,
                              variant: AppButtonVariant.secondary,
                              onPressed: () => unawaited(_open(whatsapp)),
                            ),
                          ),
                        if (whatsapp != null && call != null)
                          const SizedBox(width: AppDesignSpacing.sm),
                        if (call != null)
                          Expanded(
                            child: AppButton(
                              key: const Key('mobile-sub-call'),
                              label:
                                  l10n?.subscriptionCallSupport ?? 'Call support',
                              leadingIcon: AppIcons.phone,
                              variant: AppButtonVariant.secondary,
                              onPressed: () => unawaited(_open(call)),
                            ),
                          ),
                      ],
                    ),
                  ] else ...[
                    const SizedBox(height: AppDesignSpacing.sm),
                    Text(
                      'Please contact the support team to renew.',
                      textAlign: TextAlign.center,
                      style: AppDesignTypography.bodySm.copyWith(
                        color: AppDesignColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppDesignTypography.bodyMd.copyWith(
              color: AppDesignColors.textSecondary,
            ),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppDesignTypography.labelLg
                .copyWith(color: valueColor)
                .tnum,
          ),
        ),
      ],
    );
  }
}
