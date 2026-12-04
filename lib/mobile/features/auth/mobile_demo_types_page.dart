import 'dart:async';

import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/app_error_mapper.dart';
import 'package:frantend/features/auth/domain/entities/demo_type_info.dart';
import 'package:frantend/features/auth/domain/repositories/auth_repository.dart';
import 'package:frantend/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:frantend/features/auth/presentation/cubit/demo_types_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:shimmer/shimmer.dart';

/// Full-screen "Choose your business" selector for trying a live demo tenant.
class MobileDemoTypesPage extends StatefulWidget {
  const MobileDemoTypesPage({
    super.key,
    required this.authCubit,
    this.authRepository,
    this.onDemoStarted,
  });

  final AuthCubit authCubit;
  final AuthRepository? authRepository;
  final VoidCallback? onDemoStarted;

  static Future<void> open(
    BuildContext context, {
    required AuthCubit authCubit,
    AuthRepository? authRepository,
    VoidCallback? onDemoStarted,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MobileDemoTypesPage(
          authCubit: authCubit,
          authRepository: authRepository,
          onDemoStarted: onDemoStarted,
        ),
      ),
    );
  }

  @override
  State<MobileDemoTypesPage> createState() => _MobileDemoTypesPageState();
}

class _MobileDemoTypesPageState extends State<MobileDemoTypesPage> {
  late final DemoTypesCubit _cubit = DemoTypesCubit(
    repository: widget.authRepository ?? sl<AuthRepository>(),
    authCubit: widget.authCubit,
  );
  StreamSubscription<List<DemoTypeInfo>>? _coversSub;

  /// Fetches every cover (only two or three are on screen), so scrolling the
  /// list never shows an empty card. Failures are ignored: the card shows
  /// its colour and icon instead.
  void _precacheCovers(List<DemoTypeInfo> items) {
    for (final item in items) {
      final provider = demoCoverProvider(item.coverImageUrl);
      if (provider == null) continue;
      unawaited(precacheImage(provider, context, onError: (_, __) {}));
    }
  }

  @override
  void initState() {
    super.initState();
    _coversSub = _cubit.stream.map((s) => s.types).distinct().listen((types) {
      if (mounted) _precacheCovers(types);
    });
    unawaited(_cubit.load());
  }

  @override
  void dispose() {
    unawaited(_coversSub?.cancel());
    unawaited(_cubit.close());
    super.dispose();
  }

  Future<void> _selectType(DemoTypeInfo item) async {
    final started = await _cubit.start(item);
    if (!started || !mounted) return;
    Navigator.of(context).pop();
    widget.onDemoStarted?.call();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasColor = isDark
        ? Theme.of(context).scaffoldBackgroundColor
        : AppDesignColors.canvas;
    final textPrimary = isDark
        ? Theme.of(context).colorScheme.onSurface
        : AppDesignColors.textPrimary;
    final textSecondary = isDark
        ? Theme.of(context).colorScheme.onSurfaceVariant
        : AppDesignColors.textSecondary;

    return BlocBuilder<DemoTypesCubit, DemoTypesState>(
      bloc: _cubit,
      builder: (context, state) => Stack(
        children: [
          Scaffold(
            backgroundColor: canvasColor,
            body: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _DemoHeader(
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                    onBack: state.starting == null
                        ? () => Navigator.of(context).pop()
                        : null,
                  ),
                  if (state.startError != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppDesignSpacing.screenHorizontal,
                        0,
                        AppDesignSpacing.screenHorizontal,
                        AppDesignSpacing.sm,
                      ),
                      child: _InlineErrorStrip(
                        message: state.startError!,
                        onDismiss: _cubit.dismissError,
                      ),
                    ),
                  Expanded(
                    child: _buildBody(
                      context,
                      state,
                      isDark: isDark,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (state.starting != null)
            _StartingDemoOverlay(item: state.starting!, isDark: isDark),
        ],
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    DemoTypesState state, {
    required bool isDark,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    if (state.loading && state.types.isEmpty) {
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          AppDesignSpacing.screenHorizontal,
          AppDesignSpacing.xs,
          AppDesignSpacing.screenHorizontal,
          AppDesignSpacing.lg,
        ),
        itemCount: 4,
        separatorBuilder: (_, __) =>
            const SizedBox(height: AppDesignSpacing.md12),
        itemBuilder: (_, __) => const _DemoCardSkeleton(),
      );
    }

    if (state.failure != null && state.types.isEmpty) {
      final mapped = AppErrorMapper.map(state.failure);
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppDesignSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(
                  color: AppDesignColors.surfaceWell,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: AppIcon(
                    mapped.isOffline ? AppIcons.offline : AppIcons.error,
                    size: 30,
                    color: AppDesignColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: AppDesignSpacing.md),
              Text(
                mapped.title,
                textAlign: TextAlign.center,
                style: AppDesignTypography.headlineSm.copyWith(
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: AppDesignSpacing.xs),
              Text(
                mapped.message,
                textAlign: TextAlign.center,
                style: AppDesignTypography.bodyMd.copyWith(
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: AppDesignSpacing.md),
              AppButton(
                label: 'Try again',
                leadingIcon: AppIcons.sync,
                onPressed: _cubit.load,
              ),
            ],
          ),
        ),
      );
    }

    final types = state.types;
    if (types.isEmpty) {
      return AppEmptyState(
        illustration: AppIllustrations.emptyCatalog,
        message: 'No demo businesses are available right now.',
        actionLabel: 'Refresh',
        onAction: _cubit.load,
      );
    }

    return RefreshIndicator(
      color: AppDesignColors.primary,
      onRefresh: _cubit.load,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final useGrid = constraints.maxWidth >= 600;
          if (!useGrid) {
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                AppDesignSpacing.screenHorizontal,
                AppDesignSpacing.xs,
                AppDesignSpacing.screenHorizontal,
                AppDesignSpacing.lg,
              ),
              itemCount: types.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: AppDesignSpacing.md12),
              itemBuilder: (context, index) {
                final item = types[index];
                return _DemoTypeCard(
                  item: item,
                  isDark: isDark,
                  onTap: () => unawaited(_selectType(item)),
                );
              },
            );
          }

          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(
              AppDesignSpacing.screenHorizontal,
              AppDesignSpacing.xs,
              AppDesignSpacing.screenHorizontal,
              AppDesignSpacing.lg,
            ),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: AppDesignSpacing.md12,
              mainAxisSpacing: AppDesignSpacing.md12,
              mainAxisExtent: 236,
            ),
            itemCount: types.length,
            itemBuilder: (context, index) {
              final item = types[index];
              return _DemoTypeCard(
                item: item,
                isDark: isDark,
                onTap: () => unawaited(_selectType(item)),
              );
            },
          );
        },
      ),
    );
  }
}

class _DemoHeader extends StatelessWidget {
  const _DemoHeader({
    required this.textPrimary,
    required this.textSecondary,
    this.onBack,
  });

  final Color textPrimary;
  final Color textSecondary;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDesignSpacing.sm,
        AppDesignSpacing.sm,
        AppDesignSpacing.screenHorizontal,
        AppDesignSpacing.md12,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIconCircleButton(
            icon: AppIcons.back,
            semanticLabel: 'Back',
            onPressed: onBack,
          ),
          const SizedBox(width: AppDesignSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Choose your business',
                  style: AppDesignTypography.headlineMd.copyWith(
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Try a ready-made shop with sample items and khata',
                  style: AppDesignTypography.bodySm.copyWith(
                    color: textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DemoTypeCard extends StatefulWidget {
  const _DemoTypeCard({
    required this.item,
    required this.isDark,
    required this.onTap,
  });

  final DemoTypeInfo item;
  final bool isDark;
  final VoidCallback onTap;

  @override
  State<_DemoTypeCard> createState() => _DemoTypeCardState();
}

class _DemoTypeCardState extends State<_DemoTypeCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final swatch = AppDesignColors.initialsSwatchFor(item.type);
    final icon = AppIcons.forDemoKey(item.iconKey);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final cardBg = widget.isDark
        ? Theme.of(context).colorScheme.surface
        : AppDesignColors.surfaceCard;
    final borderColor = widget.isDark
        ? Theme.of(context).colorScheme.outlineVariant
        : AppDesignColors.borderSubtle;
    final textPrimary = widget.isDark
        ? Theme.of(context).colorScheme.onSurface
        : AppDesignColors.textPrimary;
    final textSecondary = widget.isDark
        ? Theme.of(context).colorScheme.onSurfaceVariant
        : AppDesignColors.textSecondary;

    return AnimatedScale(
      scale: _pressed && item.ready ? 0.97 : 1.0,
      duration: reduceMotion ? Duration.zero : AppDesignMotion.fast,
      curve: AppDesignMotion.easeOut,
      child: Opacity(
        opacity: item.ready ? 1.0 : 0.56,
        child: Material(
          color: cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: AppDesignRadii.cardRadius,
            side: BorderSide(color: borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: item.ready ? widget.onTap : null,
            onHighlightChanged: (v) {
              if (mounted) setState(() => _pressed = v);
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 108,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _DemoCoverImage(
                        url: item.coverImageUrl,
                        fallbackBg: swatch.bg,
                        fallbackFg: swatch.fg,
                        icon: icon,
                      ),
                      PositionedDirectional(
                        top: 10,
                        start: 10,
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: cardBg.withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: borderColor),
                          ),
                          child: Center(
                            child: AppIcon(
                              icon,
                              size: 20,
                              color: AppDesignColors.primary,
                              duotoneColor: AppDesignColors.primaryTint,
                            ),
                          ),
                        ),
                      ),
                      if (!item.ready)
                        PositionedDirectional(
                          top: 10,
                          end: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: cardBg.withValues(alpha: 0.94),
                              borderRadius: AppDesignRadii.pillRadius,
                              border: Border.all(color: borderColor),
                            ),
                            child: Text(
                              'Preparing…',
                              style: AppDesignTypography.labelSm.copyWith(
                                color: textSecondary,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppDesignTypography.titleMd.copyWith(
                                color: textPrimary,
                              ),
                            ),
                          ),
                          if (item.ready) ...[
                            const SizedBox(width: 8),
                            const AppIcon(
                              AppIcons.arrowRight,
                              size: 16,
                              color: AppDesignColors.primary,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.tagline,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppDesignTypography.bodySm.copyWith(
                          color: textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${item.itemCount} items · ${item.customerCount} customers',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppDesignTypography.labelMd.copyWith(
                          color: AppDesignColors.primary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DemoCoverImage extends StatelessWidget {
  const _DemoCoverImage({
    required this.url,
    required this.fallbackBg,
    required this.fallbackFg,
    required this.icon,
  });

  final String? url;
  final Color fallbackBg;
  final Color fallbackFg;
  final AppIcons icon;

  @override
  Widget build(BuildContext context) {
    final provider = demoCoverProvider(url);
    Widget fallback() => ColoredBox(
      color: fallbackBg,
      child: Center(
        child: AppIcon(
          icon,
          size: 40,
          color: fallbackFg,
          duotoneColor: Colors.white.withValues(alpha: 0.7),
        ),
      ),
    );

    if (provider == null) return fallback();

    return Image(
      image: provider,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      frameBuilder: (_, child, frame, loadedSync) {
        if (loadedSync || frame != null) return child;
        return Shimmer.fromColors(
          baseColor: AppDesignColors.surfaceWell,
          highlightColor: AppDesignColors.surfaceCard,
          child: const ColoredBox(color: AppDesignColors.surfaceWell),
        );
      },
      errorBuilder: (_, __, ___) => fallback(),
    );
  }
}

class _DemoCardSkeleton extends StatelessWidget {
  const _DemoCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppDesignColors.surfaceCard,
        borderRadius: AppDesignRadii.cardRadius,
        border: Border.all(color: AppDesignColors.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSkeletonBox(height: 108, radius: 0),
          Padding(
            padding: EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSkeletonBox(height: 18, width: 180),
                SizedBox(height: 8),
                AppSkeletonBox(height: 14, width: 240),
                SizedBox(height: 8),
                AppSkeletonBox(height: 14, width: 140),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StartingDemoOverlay extends StatelessWidget {
  const _StartingDemoOverlay({required this.item, required this.isDark});

  final DemoTypeInfo item;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final cardBg = isDark
        ? Theme.of(context).colorScheme.surface
        : AppDesignColors.surfaceCard;
    final textPrimary = isDark
        ? Theme.of(context).colorScheme.onSurface
        : AppDesignColors.textPrimary;
    final textSecondary = isDark
        ? Theme.of(context).colorScheme.onSurfaceVariant
        : AppDesignColors.textSecondary;

    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.45),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppDesignSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Material(
                color: cardBg,
                borderRadius: AppDesignRadii.cardRadius,
                child: Padding(
                  padding: const EdgeInsets.all(AppDesignSpacing.lg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: const BoxDecoration(
                          color: AppDesignColors.primaryTint,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: AppIcon(
                            AppIcons.forDemoKey(item.iconKey),
                            size: 26,
                            color: AppDesignColors.primary,
                            duotoneColor: AppDesignColors.surfaceCard,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppDesignSpacing.md),
                      Text(
                        'Setting up ${item.businessName}…',
                        textAlign: TextAlign.center,
                        style: AppDesignTypography.titleMd.copyWith(
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: AppDesignSpacing.xs),
                      Text(
                        'Preparing sample products and ledger',
                        textAlign: TextAlign.center,
                        style: AppDesignTypography.bodySm.copyWith(
                          color: textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppDesignSpacing.md),
                      const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: AppDesignColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InlineErrorStrip extends StatelessWidget {
  const _InlineErrorStrip({required this.message, required this.onDismiss});

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppDesignColors.udhaarTint,
        borderRadius: AppDesignRadii.inputRadius,
        border: Border.all(
          color: AppDesignColors.udhaar.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        children: [
          const AppIcon(
            AppIcons.error,
            size: 18,
            color: AppDesignColors.udhaar,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: AppDesignTypography.bodySm.copyWith(
                color: AppDesignColors.udhaar,
              ),
            ),
          ),
          IconButton(
            onPressed: onDismiss,
            visualDensity: VisualDensity.compact,
            icon: const AppIcon(
              AppIcons.close,
              size: 16,
              color: AppDesignColors.udhaar,
            ),
          ),
        ],
      ),
    );
  }
}
