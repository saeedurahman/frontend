import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/mobile/shell/mobile_access_map.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// The one switch for More-menu sections that are not built and tested on a
/// phone yet (Phase M6 onward in docs/MOBILE_APP.md Part B). A section in
/// this set opens [MobileComingSoonPage]; removing it from the set brings
/// back its own screen (the code behind it is kept).
abstract final class MobileComingSoon {
  static const Set<MobileMoreAction> actions = {
    MobileMoreAction.cashRegister, // M6: cash register and shifts
    MobileMoreAction.expenses, // M6: expenses
    MobileMoreAction.reports, // M6: reports hub
    MobileMoreAction.staff, // M6: staff and roles
    MobileMoreAction.printerSettings, // M6 settings + M7 printing
    MobileMoreAction.helpSupport, // M6: help and about
  };

  static bool gates(MobileMoreAction action) => actions.contains(action);

  static Future<void> open(
    BuildContext context, {
    required String title,
    required AppIcons icon,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MobileComingSoonPage(title: title, icon: icon),
      ),
    );
  }
}

/// "Coming soon" for a section that is not ready on this phone: the
/// section's own icon on the shared illustration, one line, and Back.
class MobileComingSoonPage extends StatelessWidget {
  const MobileComingSoonPage({
    super.key,
    required this.title,
    required this.icon,
  });

  final String title;
  final AppIcons icon;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('mobile-coming-soon'),
      backgroundColor: AppDesignColors.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppDesignSpacing.sm,
                AppDesignSpacing.sm,
                AppDesignSpacing.screenHorizontal,
                AppDesignSpacing.sm,
              ),
              child: Row(
                children: [
                  AppIconCircleButton(
                    key: const Key('mobile-coming-soon-back'),
                    icon: AppIcons.back,
                    semanticLabel: 'Back',
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: AppDesignSpacing.sm),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppDesignTypography.headlineSm,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppDesignSpacing.xl),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 96,
                          height: 96,
                          child: Stack(
                            children: [
                              const AppEmptyIllustration(
                                AppIllustrations.comingSoon,
                                width: 96,
                                height: 96,
                              ),
                              PositionedDirectional(
                                start: 0,
                                top: 0,
                                child: Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: AppDesignColors.surfaceCard,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppDesignColors.borderSubtle,
                                    ),
                                  ),
                                  child: Center(
                                    child: AppIcon(
                                      icon,
                                      size: 18,
                                      color: AppDesignColors.primary,
                                      duotoneColor: AppDesignColors.primaryTint,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppDesignSpacing.md),
                        Text(
                          'Coming soon',
                          textAlign: TextAlign.center,
                          style: AppDesignTypography.headlineLg,
                        ),
                        const SizedBox(height: AppDesignSpacing.sm),
                        Text(
                          '$title will be ready on your phone in an update.',
                          key: const Key('mobile-coming-soon-line'),
                          textAlign: TextAlign.center,
                          style: AppDesignTypography.bodyMd.copyWith(
                            color: AppDesignColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
