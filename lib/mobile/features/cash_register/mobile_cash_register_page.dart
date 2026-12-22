import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/platform/file_share_service.dart';
import 'package:frantend/core/platform/url_launcher_service.dart';
import 'package:frantend/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:frantend/features/branches/presentation/cubit/branch_selector_cubit.dart';
import 'package:frantend/features/cash_register/data/models/register_shift_model.dart';
import 'package:frantend/features/cash_register/domain/repositories/cash_register_repository.dart';
import 'package:frantend/features/cash_register/domain/shift_report.dart';
import 'package:frantend/features/cash_register/domain/shift_text.dart';
import 'package:frantend/features/cash_register/presentation/cubit/shift_history_cubit.dart';
import 'package:frantend/features/khata/domain/shift_guard.dart';
import 'package:frantend/mobile/features/cash_register/mobile_cash_register_cubit.dart';
import 'package:frantend/mobile/features/cash_register/mobile_close_shift_page.dart';
import 'package:frantend/mobile/features/cash_register/mobile_shift_history_page.dart';
import 'package:frantend/mobile/features/cash_register/mobile_shift_sheets.dart';
import 'package:frantend/mobile/features/cash_register/mobile_shift_summary_page.dart';
import 'package:frantend/mobile/features/cash_register/mobile_shift_widgets.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// M6-1 Cash Register & Shifts home.
class MobileCashRegisterPage extends StatefulWidget {
  const MobileCashRegisterPage({
    super.key,
    required this.cubit,
    this.share,
    this.launcher,
    this.historyCubit,
    this.ownsCubit = false,
  });

  final MobileCashRegisterCubit cubit;
  final FileShareService? share;
  final UrlLauncherService? launcher;
  final ShiftHistoryCubit Function()? historyCubit;
  final bool ownsCubit;

  static Future<void> open(
    BuildContext context, {
    required UserAccess access,
    String? shopName,
  }) async {
    final user = await sl<AuthLocalDataSource>().getCachedUser();
    if (user == null || !context.mounted) return;
    final branchId = sl.isRegistered<BranchSelectorCubit>()
        ? sl<BranchSelectorCubit>().state.selectedBranchId ?? user.branchId
        : user.branchId;
    final cubit = MobileCashRegisterCubit(
      repository: sl<CashRegisterRepository>(),
      openFirstShift: sl<ShiftGuard>().openNow,
      user: ShiftUser(
        id: user.id,
        name: user.name,
        access: access,
        branchId: branchId,
        shopName: shopName ?? user.businessName,
      ),
    );
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MobileCashRegisterPage(cubit: cubit, ownsCubit: true),
      ),
    );
  }

  @override
  State<MobileCashRegisterPage> createState() => _MobileCashRegisterPageState();
}

class _MobileCashRegisterPageState extends State<MobileCashRegisterPage> {
  MobileCashRegisterCubit get _cubit => widget.cubit;

  @override
  void initState() {
    super.initState();
    if (_cubit.hasAccess) unawaited(_cubit.load());
  }

  @override
  void dispose() {
    if (widget.ownsCubit) unawaited(_cubit.close());
    super.dispose();
  }

  Future<void> _openSummary(RegisterShiftModel shift) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MobileShiftSummaryPage(
          load: () => _cubit.report(shift),
          share: widget.share ?? sl<FileShareService>(),
          launcher: widget.launcher ?? sl<UrlLauncherService>(),
        ),
      ),
    );
  }

  Future<void> _closeShift(RegisterShiftModel shift) async {
    final closed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => MobileCloseShiftPage(cubit: _cubit, shift: shift),
      ),
    );
    if (closed != true || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text(ShiftText.closed)),
    );
    await _openSummary(shift);
  }

  Future<void> _openHistory() async {
    final history = widget.historyCubit?.call() ?? sl<ShiftHistoryCubit>();
    unawaited(history.init(
      branchId: _cubit.user.branchId,
      ownShifts: _cubit.canViewAll ? null : _cubit.ownClosedShifts,
    ));
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MobileShiftHistoryPage(
          cubit: history,
          onOpenShift: _openSummary,
        ),
      ),
    );
    await history.close();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MobileCashRegisterCubit, MobileCashRegisterState>(
      bloc: _cubit,
      builder: (context, state) {
        final shift = state.myShift;
        return ShiftScaffold(
          title: ShiftText.title,
          action: _cubit.hasAccess && _cubit.hasHistory
              ? AppIconCircleButton(
                  key: const Key('shift-history'),
                  icon: AppIcons.history,
                  semanticLabel: ShiftText.history,
                  onPressed: _openHistory,
                )
              : null,
          bottom: shift != null && _cubit.canClose(shift)
              ? AppButton(
                  key: const Key('close-shift'),
                  label: ShiftText.closeShift,
                  expand: true,
                  onPressed: () => _closeShift(shift),
                )
              : null,
          body: _body(state),
        );
      },
    );
  }

  Widget _body(MobileCashRegisterState state) {
    const padding = EdgeInsets.all(AppDesignSpacing.screenHorizontal);
    if (!_cubit.hasAccess) {
      return const SingleChildScrollView(
        padding: padding,
        child: AppEmptyState(
          illustration: AppIllustrations.noAccess,
          message: ShiftText.noAccess,
        ),
      );
    }
    if (state.loading && state.myShift == null) {
      return const Padding(
        padding: padding,
        child: Column(
          children: [
            AppSkeletonBox(width: double.infinity, height: 140),
            SizedBox(height: AppDesignSpacing.md12),
            AppSkeletonBox(width: double.infinity, height: 200),
          ],
        ),
      );
    }
    if (state.error != null) {
      return SingleChildScrollView(
        padding: padding,
        child: AppErrorState(
          message: state.error!,
          retryLabel: 'Retry',
          onRetry: _cubit.load,
        ),
      );
    }
    final shift = state.myShift;
    return RefreshIndicator(
      color: AppDesignColors.primary,
      onRefresh: _cubit.load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: padding,
        children: [
          for (final note in state.refused) ShiftNotice(note),
          if (shift == null) ...[
            AppEmptyState(
              illustration: AppIllustrations.emptyLedger,
              message: _cubit.canOpen
                  ? ShiftText.noShift
                  : ShiftText.noShiftNoPermission,
              actionLabel: _cubit.canOpen ? ShiftText.openShift : null,
              onAction: _cubit.canOpen
                  ? () => MobileOpenShiftSheet.show(context, _cubit)
                  : null,
            ),
            const SizedBox(height: AppDesignSpacing.md12),
          ] else
            ..._myShift(state, shift),
          if (state.otherShifts.isNotEmpty) ...[
            Text(ShiftText.otherShifts, style: AppDesignTypography.titleMd),
            const SizedBox(height: AppDesignSpacing.sm),
            for (final other in state.otherShifts)
              ShiftListTile(
                shift: other,
                registerName: _cubit.registerName(other),
                onTap: () => _openOther(other),
              ),
          ],
        ],
      ),
    );
  }

  /// Another person's drawer: look, or close it with `shifts.manage`.
  Future<void> _openOther(RegisterShiftModel shift) async {
    if (!_cubit.canClose(shift)) return _openSummary(shift);
    final close = await showAppBottomSheet<bool>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _cubit.openedByName(shift),
              style: AppDesignTypography.headlineSm,
            ),
            const SizedBox(height: AppDesignSpacing.md12),
            AppButton(
              label: 'View summary',
              expand: true,
              onPressed: () => Navigator.of(ctx).pop(false),
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            AppButton(
              label: ShiftText.closeShift,
              variant: AppButtonVariant.secondary,
              expand: true,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      ),
    );
    if (close == null || !mounted) return;
    await (close ? _closeShift(shift) : _openSummary(shift));
  }

  List<Widget> _myShift(
    MobileCashRegisterState state,
    RegisterShiftModel shift,
  ) {
    final summary = state.summary;
    final report = summary == null
        ? null
        : ShiftReport(
            shift: shift,
            summary: summary,
            openedByName: _cubit.openedByName(shift),
          );
    final where = _cubit.registerName(shift);
    final secondary = AppDesignTypography.bodySm.copyWith(
      color: AppDesignColors.textSecondary,
    );
    return [
      if (state.notSynced) const ShiftNotice(ShiftText.notSynced),
      if (state.summaryError != null && summary == null)
        ShiftNotice(state.summaryError!),
      if (report != null)
        ShiftCard(
          children: [
            ShiftBigNumber(
              label: ShiftText.expectedInDrawer,
              amount: report.expected,
            ),
            const SizedBox(height: AppDesignSpacing.xs),
            if (where != null) Text(where, style: AppDesignTypography.labelLg),
            Text('Opened ${report.openedLine}', style: secondary),
          ],
        ),
      if (_cubit.canMoveCash) ...[
        Row(
          children: [
            Expanded(
              child: AppButton(
                key: const Key('cash-in'),
                label: ShiftText.cashIn,
                leadingIcon: AppIcons.cashIn,
                variant: AppButtonVariant.secondary,
                expand: true,
                onPressed: () => MobileCashMovementSheet.show(
                  context,
                  _cubit,
                  cashIn: true,
                ),
              ),
            ),
            const SizedBox(width: AppDesignSpacing.sm),
            Expanded(
              child: AppButton(
                key: const Key('cash-out'),
                label: ShiftText.cashOut,
                leadingIcon: AppIcons.cashOut,
                variant: AppButtonVariant.secondary,
                expand: true,
                onPressed: () => MobileCashMovementSheet.show(
                  context,
                  _cubit,
                  cashIn: false,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppDesignSpacing.md12),
      ],
      if (report != null) ...[
        ShiftCard(
          title: 'Cash drawer',
          children: [
            for (final r in report.drawer)
              ShiftMoneyRow(label: r.label, value: r.money, strong: r.strong),
          ],
        ),
        ShiftMovementsCard(movements: report.summary.cashMovements),
      ],
    ];
  }
}
