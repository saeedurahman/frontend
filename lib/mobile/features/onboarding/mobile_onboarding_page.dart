import 'dart:async';

import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/storage/preferences_storage.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

class _OnboardingCardData {
  const _OnboardingCardData({
    required this.illustration,
    required this.shortTag,
    required this.previewTitle,
    required this.title,
    required this.body,
  });

  final AppIllustrations illustration;
  final String shortTag;
  final String previewTitle;
  final String title;
  final String body;
}

/// First-run 3-card onboarding matching `onboarding_390x844.png`.
/// Persists completion via [PreferencesStorage.setMobileOnboardingSeen].
class MobileOnboardingPage extends StatefulWidget {
  const MobileOnboardingPage({
    super.key,
    required this.onFinished,
    this.preferences,
  });

  final VoidCallback onFinished;
  final PreferencesStorage? preferences;

  @override
  State<MobileOnboardingPage> createState() => _MobileOnboardingPageState();
}

class _MobileOnboardingPageState extends State<MobileOnboardingPage> {
  final PageController _pageController = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _complete() async {
    final prefs = widget.preferences ??
        (sl.isRegistered<PreferencesStorage>() ? sl<PreferencesStorage>() : null);
    await prefs?.setMobileOnboardingSeen(true);
    if (mounted) widget.onFinished();
  }

  void _goToPage(int target) {
    final duration =
        AppDesignMotion.durationOf(context, AppDesignMotion.normal);
    if (duration == Duration.zero) {
      _pageController.jumpToPage(target);
      return;
    }
    unawaited(
      _pageController.animateToPage(
        target,
        duration: duration,
        curve: AppDesignMotion.easeOut,
      ),
    );
  }

  void _next(int total) {
    if (_index < total - 1) {
      _goToPage(_index + 1);
    } else {
      unawaited(_complete());
    }
  }

  List<_OnboardingCardData> _cards(AppLocalizations? l10n) => [
        _OnboardingCardData(
          illustration: AppIllustrations.onboardingOffline,
          shortTag: 'Card 1 · POS',
          previewTitle: 'Offline Billing & Stock',
          title:
              l10n?.onboardingTitle1 ??
              'Sell & track stock, even without internet',
          body:
              l10n?.onboardingBody1 ??
              'Make bills in seconds from your phone database. Everything syncs automatically when signal returns.',
        ),
        _OnboardingCardData(
          illustration: AppIllustrations.onboardingKhata,
          shortTag: 'Card 2 · Khata',
          previewTitle: 'Simple Udhaar & reminders',
          title:
              l10n?.onboardingTitle2 ?? 'Simple Udhaar Khata & reminders',
          body:
              l10n?.onboardingBody2 ??
              'Track what customers owe and what you owe suppliers, with clear aging and WhatsApp reminders.',
        ),
        _OnboardingCardData(
          illustration: AppIllustrations.onboardingBranch,
          shortTag: 'Card 3 · Control',
          previewTitle: 'Multi-branch & Bluetooth bills',
          title: l10n?.onboardingTitle3 ?? 'Multi-branch & thermal bills',
          body:
              l10n?.onboardingBody3 ??
              'Switch branches cleanly, keep every shift safe with a PIN lock, and print 58mm or 80mm bills.',
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cards = _cards(l10n);
    final isLast = _index == cards.length - 1;
    final stepText =
        l10n?.onboardingStepOf(_index + 1, cards.length) ??
        '${_index + 1} of ${cards.length}';
    final previews = [
      for (var i = 0; i < cards.length; i++)
        if (i != _index) cards[i],
    ];

    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 660;
            return Padding(
              padding: const EdgeInsets.fromLTRB(
                AppDesignSpacing.screenHorizontal,
                AppDesignSpacing.md12,
                AppDesignSpacing.screenHorizontal,
                AppDesignSpacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      AppStatusPill(label: stepText, tone: AppStatusTone.positive),
                      AppButton(
                        label: l10n?.onboardingSkip ?? 'Skip',
                        variant: AppButtonVariant.ghost,
                        onPressed: () => unawaited(_complete()),
                      ),
                    ],
                  ),
                  SizedBox(height: compact ? 8 : 16),
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: cards.length,
                      onPageChanged: (value) => setState(() => _index = value),
                      itemBuilder: (_, i) {
                        final card = cards[i];
                        return Center(
                          child: SingleChildScrollView(
                            child: AppCard(
                              padding: EdgeInsets.symmetric(
                                horizontal: AppDesignSpacing.md,
                                vertical: compact
                                    ? AppDesignSpacing.md
                                    : AppDesignSpacing.lg,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AppEmptyIllustration(
                                    card.illustration,
                                    width: compact ? 132 : 160,
                                    height: compact ? 98 : 120,
                                  ),
                                  SizedBox(height: compact ? 12 : 18),
                                  Text(
                                    card.title,
                                    textAlign: TextAlign.center,
                                    style: AppDesignTypography.headlineMd,
                                  ),
                                  const SizedBox(height: AppDesignSpacing.sm),
                                  Text(
                                    card.body,
                                    textAlign: TextAlign.center,
                                    style: AppDesignTypography.bodyMd.copyWith(
                                      color: AppDesignColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  if (!compact) ...[
                    const SizedBox(height: AppDesignSpacing.md12),
                    Row(
                      children: [
                        for (var i = 0; i < previews.length; i++) ...[
                          if (i > 0) const SizedBox(width: 10),
                          Expanded(
                            child: AppCard(
                              padding: const EdgeInsets.all(12),
                              onTap: () {
                                final targetIndex = cards.indexOf(previews[i]);
                                if (targetIndex >= 0) _goToPage(targetIndex);
                              },
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    previews[i].shortTag,
                                    style: AppDesignTypography.labelSm.copyWith(
                                      color: AppDesignColors.primary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    previews[i].previewTitle,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppDesignTypography.labelMd,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                  const SizedBox(height: AppDesignSpacing.md),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < cards.length; i++) ...[
                        if (i > 0) const SizedBox(width: 7),
                        AnimatedContainer(
                          duration: AppDesignMotion.durationOf(
                            context,
                            AppDesignMotion.fast,
                          ),
                          width: i == _index ? 22 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: i == _index
                                ? AppDesignColors.primary
                                : AppDesignColors.borderSubtle,
                            borderRadius: AppDesignRadii.pillRadius,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppDesignSpacing.md),
                  AppButton(
                    label: isLast
                        ? (l10n?.onboardingGetStarted ?? 'Get started')
                        : (l10n?.onboardingNext ?? 'Next'),
                    trailingIcon: AppIcons.arrowRight,
                    expand: true,
                    onPressed: () => _next(cards.length),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
