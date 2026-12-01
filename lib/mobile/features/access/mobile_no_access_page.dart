import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Permission-denied view matching M1 mockups: shield-lock emblem, clear message,
/// and "Go to Home" action.
class MobileNoAccessPage extends StatelessWidget {
  const MobileNoAccessPage({
    super.key,
    this.sectionName,
    this.onGoHome,
  });

  final String? sectionName;
  final VoidCallback? onGoHome;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final description = sectionName != null && sectionName!.trim().isNotEmpty
        ? 'You do not have permission to open ${sectionName!.trim()}. '
            'Ask the business owner if you need it.'
        : (l10n?.noAccessDefaultMessage ??
            'You do not have permission to open this section. '
                'Ask the business owner if you need it.');

    return Container(
      color: AppDesignColors.canvas,
      width: double.infinity,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppDesignSpacing.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppEmptyIllustration(
                  AppIllustrations.noAccess,
                  width: 76,
                  height: 76,
                ),
                const SizedBox(height: AppDesignSpacing.md),
                Text(
                  l10n?.noAccessTitle ?? 'No access',
                  textAlign: TextAlign.center,
                  style: AppDesignTypography.headlineLg,
                ),
                const SizedBox(height: AppDesignSpacing.sm),
                Text(
                  description,
                  textAlign: TextAlign.center,
                  style: AppDesignTypography.bodyMd.copyWith(
                    color: AppDesignColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppDesignSpacing.lg),
                AppButton(
                  key: const Key('mobile-no-access-home'),
                  label: l10n?.goToHomeAction ?? 'Go to Home',
                  variant: AppButtonVariant.primary,
                  expand: true,
                  onPressed: onGoHome ?? () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
