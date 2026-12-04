import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/mobile/widgets/app_icon.dart';
import 'package:frantend/core/constants/app_colors.dart';
import 'package:frantend/core/constants/app_text_styles.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/user_error_message.dart';
import 'package:frantend/core/router/route_guards.dart';
import 'package:frantend/core/router/route_names.dart';
import 'package:frantend/features/auth/domain/entities/demo_type_info.dart';
import 'package:frantend/features/auth/domain/repositories/auth_repository.dart';
import 'package:frantend/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:frantend/features/auth/presentation/cubit/demo_types_cubit.dart';
import 'package:frantend/features/branches/presentation/cubit/branch_selector_cubit.dart';
import 'package:frantend/features/notifications/presentation/cubit/notifications_cubit.dart';
import 'package:go_router/go_router.dart';
import 'package:shimmer/shimmer.dart';

/// Desktop "Choose your business": the demo businesses in a wide grid
/// (hover lifts a card and shows "Open demo"). Same list, same sign-in and
/// same cached covers as the phone ([DemoTypesCubit]).
class DemoTypesPage extends StatefulWidget {
  const DemoTypesPage({
    super.key,
    this.authCubit,
    this.authRepository,
    this.onDemoStarted,
  });

  final AuthCubit? authCubit;
  final AuthRepository? authRepository;

  /// Replaces the post-sign-in steps (tests).
  final Future<void> Function()? onDemoStarted;

  @override
  State<DemoTypesPage> createState() => _DemoTypesPageState();
}

class _DemoTypesPageState extends State<DemoTypesPage> {
  late final AuthCubit _authCubit = widget.authCubit ?? sl<AuthCubit>();
  late final DemoTypesCubit _cubit = DemoTypesCubit(
    repository: widget.authRepository ?? sl<AuthRepository>(),
    authCubit: _authCubit,
  );
  StreamSubscription<List<DemoTypeInfo>>? _coversSub;

  @override
  void initState() {
    super.initState();
    _coversSub = _cubit.stream.map((s) => s.types).distinct().listen((types) {
      if (!mounted) return;
      for (final item in types) {
        final provider = demoCoverProvider(item.coverImageUrl);
        if (provider == null) continue;
        unawaited(precacheImage(provider, context, onError: (_, __) {}));
      }
    });
    unawaited(_cubit.load());
  }

  @override
  void dispose() {
    unawaited(_coversSub?.cancel());
    unawaited(_cubit.close());
    if (widget.authCubit == null) unawaited(_authCubit.close());
    super.dispose();
  }

  Future<void> _open(DemoTypeInfo item) async {
    final started = await _cubit.start(item);
    if (!started) return;
    if (widget.onDemoStarted != null) {
      await widget.onDemoStarted!();
      return;
    }
    // The same steps as a password sign-in on the login page.
    unawaited(sl<NotificationsCubit>().startSession());
    unawaited(sl<BranchSelectorCubit>().startSession());
    await sl<AuthGuard>().refreshSessionContext();
    if (mounted) context.go(sl<AuthGuard>().homeRoute);
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RouteNames.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DemoTypesCubit, DemoTypesState>(
      bloc: _cubit,
      builder: (context, state) => Scaffold(
        backgroundColor: AppColors.loginBackground,
        body: Stack(
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(40, 32, 40, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Header(onBack: state.starting == null ? _back : null),
                      if (state.startError != null) ...[
                        const SizedBox(height: 16),
                        _ErrorStrip(
                          message: state.startError!,
                          onDismiss: _cubit.dismissError,
                        ),
                      ],
                      const SizedBox(height: 24),
                      Expanded(child: _body(state)),
                    ],
                  ),
                ),
              ),
            ),
            if (state.starting != null) _StartingOverlay(item: state.starting!),
          ],
        ),
      ),
    );
  }

  Widget _body(DemoTypesState state) {
    if (state.loading && state.types.isEmpty) {
      return _grid(
        itemCount: 8,
        builder: (_) => const _CardSkeleton(),
      );
    }
    if (state.failure != null && state.types.isEmpty) {
      return _Message(
        icon: Icons.cloud_off_rounded,
        title: "Can't load the demo businesses",
        message: UserErrorMessage.from(state.failure!),
        actionLabel: 'Try again',
        onAction: _cubit.load,
      );
    }
    if (state.types.isEmpty) {
      return _Message(
        icon: Icons.storefront_outlined,
        title: 'No demo businesses right now',
        message: 'Please try again in a little while.',
        actionLabel: 'Refresh',
        onAction: _cubit.load,
      );
    }
    return _grid(
      itemCount: state.types.length,
      builder: (i) {
        final item = state.types[i];
        return _DemoCard(
          key: Key('desktop-demo-${item.type}'),
          item: item,
          onOpen: () => unawaited(_open(item)),
        );
      },
    );
  }

  Widget _grid({
    required int itemCount,
    required Widget Function(int index) builder,
  }) {
    return GridView.builder(
      padding: const EdgeInsets.only(bottom: 40),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 360,
        mainAxisExtent: 300,
        crossAxisSpacing: 20,
        mainAxisSpacing: 20,
      ),
      itemCount: itemCount,
      itemBuilder: (_, i) => builder(i),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton.outlined(
          key: const Key('desktop-demo-back'),
          tooltip: 'Back to sign in',
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Choose your business',
                style: AppTextStyles.headlineMedium.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Try a ready-made shop with sample items and khata. '
                'Nothing you do here touches a real business.',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DemoCard extends StatefulWidget {
  const _DemoCard({super.key, required this.item, required this.onOpen});

  final DemoTypeInfo item;
  final VoidCallback onOpen;

  @override
  State<_DemoCard> createState() => _DemoCardState();
}

class _DemoCardState extends State<_DemoCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final active = _hover && item.ready;
    return MouseRegion(
      cursor: item.ready ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedSlide(
        offset: active ? const Offset(0, -0.012) : Offset.zero,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: active ? AppColors.primary : AppColors.border,
              width: active ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: active ? 0.10 : 0.03),
                blurRadius: active ? 24 : 8,
                offset: Offset(0, active ? 10 : 2),
              ),
            ],
          ),
          child: Opacity(
            opacity: item.ready ? 1 : 0.55,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: item.ready ? widget.onOpen : null,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: 150,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            _Cover(item: item),
                            Positioned(
                              top: 12,
                              left: 12,
                              child: _TypeBadge(iconKey: item.iconKey),
                            ),
                            if (!item.ready)
                              const Positioned(
                                top: 12,
                                right: 12,
                                child: _Pill(label: 'Preparing…'),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.titleMedium.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.tagline,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const Spacer(),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${item.itemCount} items · '
                                      '${item.customerCount} customers',
                                      style: AppTextStyles.bodySmall.copyWith(
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (item.ready)
                                    AnimatedOpacity(
                                      opacity: active ? 1 : 0,
                                      duration:
                                          const Duration(milliseconds: 150),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'Open demo',
                                            style: AppTextStyles.bodySmall
                                                .copyWith(
                                              color: AppColors.primary,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          const Icon(
                                            Icons.arrow_forward_rounded,
                                            size: 16,
                                            color: AppColors.primary,
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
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

class _Cover extends StatelessWidget {
  const _Cover({required this.item});

  final DemoTypeInfo item;

  @override
  Widget build(BuildContext context) {
    final provider = demoCoverProvider(item.coverImageUrl);
    final fallback = ColoredBox(
      color: AppColors.primary.withValues(alpha: 0.08),
      child: Center(child: _TypeIcon(iconKey: item.iconKey, size: 44)),
    );
    if (provider == null) return fallback;
    return Image(
      image: provider,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      frameBuilder: (_, child, frame, loadedSync) {
        if (loadedSync || frame != null) return child;
        return Shimmer.fromColors(
          baseColor: const Color(0xFFEDEFF2),
          highlightColor: Colors.white,
          child: const ColoredBox(color: Color(0xFFEDEFF2)),
        );
      },
      errorBuilder: (_, __, ___) => fallback,
    );
  }
}

/// The demo type's own icon: the phone's duotone set, in the brand colour.
class _TypeIcon extends StatelessWidget {
  const _TypeIcon({required this.iconKey, this.size = 20});

  final String iconKey;
  final double size;

  @override
  Widget build(BuildContext context) {
    return AppIcon(
      AppIcons.forDemoKey(iconKey),
      size: size,
      color: AppColors.primary,
      duotoneColor: AppColors.primary.withValues(alpha: 0.14),
    );
  }
}

class _TypeBadge extends StatelessWidget {
  const _TypeBadge({required this.iconKey});

  final String iconKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Center(child: _TypeIcon(iconKey: iconKey)),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        label,
        style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
      ),
    );
  }
}

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: const Color(0xFFEDEFF2),
      highlightColor: Colors.white,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFEDEFF2),
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: AppColors.textSecondary),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyles.titleMedium.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorStrip extends StatelessWidget {
  const _ErrorStrip({required this.message, required this.onDismiss});

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: AppColors.error),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.error),
            ),
          ),
          IconButton(
            tooltip: 'Dismiss',
            onPressed: onDismiss,
            icon: const Icon(Icons.close_rounded, color: AppColors.error),
          ),
        ],
      ),
    );
  }
}

class _StartingOverlay extends StatelessWidget {
  const _StartingOverlay({required this.item});

  final DemoTypeInfo item;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.35),
        child: Center(
          child: Container(
            key: const Key('desktop-demo-starting'),
            width: 380,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _TypeIcon(iconKey: item.iconKey, size: 36),
                const SizedBox(height: 16),
                Text(
                  'Setting up ${item.businessName}…',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Preparing sample products and ledger',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 18),
                const SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
