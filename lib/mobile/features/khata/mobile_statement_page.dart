import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/platform/file_saver_service.dart';
import 'package:frantend/core/platform/file_share_service.dart';
import 'package:frantend/core/platform/printer_service.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/khata/data/khata_repository.dart';
import 'package:frantend/features/khata/data/models/khata_p1_models.dart';
import 'package:frantend/features/khata/domain/khata_format.dart';
import 'package:frantend/features/khata/domain/party_type.dart';
import 'package:frantend/features/khata/domain/statement_period.dart';
import 'package:frantend/features/khata/domain/text/khata_ui_text.dart';
import 'package:frantend/features/khata/domain/text/statement_text.dart';
import 'package:frantend/features/khata/presentation/cubit/khata_message_cubit.dart';
import 'package:frantend/features/khata/presentation/cubit/khata_statement_cubit.dart';
import 'package:frantend/mobile/features/khata/mobile_reminder_sheet.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// M3-S3 Mobile Statement Page backed by [KhataStatementCubit]:
/// period chips, Summary | Detailed toggle, paper-style preview,
/// Share PDF (share sheet), Save PDF, WhatsApp text, WhatsApp with link,
/// Copy link, 413 handling, and offline cached fallback.
class MobileStatementPage extends StatefulWidget {
  const MobileStatementPage({
    super.key,
    required this.partyType,
    required this.partyId,
    required this.partyName,
    this.partyPhone,
    this.branchId,
    this.cubit,
  });

  final PartyType partyType;
  final String partyId;
  final String partyName;
  final String? partyPhone;
  final String? branchId;
  final KhataStatementCubit? cubit;

  static Future<void> open(
    BuildContext context, {
    required PartyType partyType,
    required String partyId,
    required String partyName,
    String? partyPhone,
    String? branchId,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MobileStatementPage(
          partyType: partyType,
          partyId: partyId,
          partyName: partyName,
          partyPhone: partyPhone,
          branchId: branchId,
        ),
      ),
    );
  }

  @override
  State<MobileStatementPage> createState() => _MobileStatementPageState();
}

class _MobileStatementPageState extends State<MobileStatementPage> {
  late final KhataStatementCubit _cubit;
  late final bool _ownsCubit;

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit =
        widget.cubit ??
        KhataStatementCubit(
          repository: sl<KhataRepository>(),
          files: sl<FileSaverService>(),
          printer: sl<PrinterService>(),
          share: sl<FileShareService>(),
          partyType: widget.partyType,
          partyId: widget.partyId,
          branchId: widget.branchId,
        );
    if (_cubit.state.loading && _cubit.state.data == null) {
      unawaited(_cubit.load());
    }
  }

  @override
  void dispose() {
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  Future<void> _pickCustomDates(StatementViewState state) async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: state.customFrom != null && state.customTo != null
          ? DateTimeRange(start: state.customFrom!, end: state.customTo!)
          : null,
    );
    if (range != null && mounted) {
      await _cubit.setPeriod(
        StatementPeriod.custom,
        from: range.start,
        to: range.end,
      );
    }
  }

  Future<void> _runAction(Future<StatementNotice?> Function() fn) async {
    final notice = await fn();
    if (!mounted || notice == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(notice.message)));
  }

  void _openWhatsApp({required bool withLink}) {
    final range = _cubit.range;
    MobileReminderSheet.show(
      context,
      request: MessageRequest(
        partyType: widget.partyType,
        partyId: widget.partyId,
        name: widget.partyName,
        phone: widget.partyPhone,
        kind: MessageKind.statement,
        branchId: widget.branchId,
        from: range.from,
        to: range.to,
        detail: _cubit.state.detail,
        knownDue: _cubit.state.data?.value.closingDue,
        withLink: withLink,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      body: SafeArea(
        child: BlocBuilder<KhataStatementCubit, StatementViewState>(
          bloc: _cubit,
          builder: (context, state) {
            final stmt = state.data?.value;
            final offline = state.data?.offline ?? false;

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppDesignSpacing.xs,
                    AppDesignSpacing.xs,
                    AppDesignSpacing.sm,
                    AppDesignSpacing.xs,
                  ),
                  child: Row(
                    children: [
                      AppIconCircleButton(
                        icon: AppIcons.back,
                        semanticLabel: StatementText.back,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: AppDesignSpacing.xs),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              StatementText.title,
                              style: AppDesignTypography.headlineSm,
                            ),
                            Text(
                              widget.partyName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppDesignTypography.bodySm,
                            ),
                          ],
                        ),
                      ),
                      if (offline && state.data?.asOf != null)
                        AppStatusPill(
                          label: KhataUiText.asOf(
                            KhataFormat.asOf(state.data!.asOf!),
                          ),
                          tone: AppStatusTone.warning,
                        ),
                    ],
                  ),
                ),
                AppHorizontalFade(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDesignSpacing.screenHorizontal,
                    ),
                    child: Row(
                      children: [
                        for (final p in StatementPeriod.values) ...[
                          AppCategoryChip(
                            label: StatementText.period(p),
                            selected: state.period == p,
                            onTap: () {
                              if (p == StatementPeriod.custom) {
                                _pickCustomDates(state);
                              } else {
                                _cubit.setPeriod(p);
                              }
                            },
                          ),
                          const SizedBox(width: AppDesignSpacing.xs),
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppDesignSpacing.screenHorizontal,
                    AppDesignSpacing.sm,
                    AppDesignSpacing.screenHorizontal,
                    AppDesignSpacing.sm,
                  ),
                  child: AppSegmentedTabs<StatementDetail>(
                    selected: state.detail,
                    onChanged: _cubit.setDetail,
                    items: const [
                      AppSegmentedTabItem(
                        value: StatementDetail.summary,
                        label: StatementText.summary,
                        icon: AppIcons.posList,
                      ),
                      AppSegmentedTabItem(
                        value: StatementDetail.detailed,
                        label: 'Detailed',
                        icon: AppIcons.allProducts,
                      ),
                    ],
                  ),
                ),
                Expanded(child: _buildBody(context, state, stmt)),
                if (stmt != null) _buildActionsBar(context, state),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    StatementViewState state,
    Statement? stmt,
  ) {
    if (state.loading && stmt == null) {
      return ListView(
        padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
        children: const [
          AppSkeletonBox(width: double.infinity, height: 180),
          SizedBox(height: AppDesignSpacing.sm),
          AppSkeletonBox(width: double.infinity, height: 260),
        ],
      );
    }

    if (state.failure != null && stmt == null) {
      final f = state.failure!;
      final isTooLong =
          f.code == 'statement_too_long' ||
          f.code == '413' ||
          f.message.toLowerCase().contains('too long');
      if (isTooLong) {
        return Padding(
          padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
          child: AppEmptyState(
            illustration: AppIllustrations.emptyLedger,
            message:
                '${StatementText.tooLongTitle}. ${StatementText.tooLongMessage}',
            actionLabel: StatementText.showThisMonth,
            onAction: _cubit.showThisMonthSummary,
          ),
        );
      }
      if (f is NetworkFailure) {
        return Padding(
          padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
          child: AppEmptyState(
            illustration: AppIllustrations.emptyLedger,
            message: StatementText.offlineMessage,
            actionLabel: StatementText.retry,
            onAction: _cubit.load,
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
        child: AppErrorState(
          message: f.message,
          onRetry: _cubit.load,
        ),
      );
    }

    if (stmt == null) return const SizedBox.shrink();

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppDesignSpacing.screenHorizontal,
        0,
        AppDesignSpacing.screenHorizontal,
        AppDesignSpacing.md,
      ),
      children: [
        if (state.data?.offline == true) ...[
          AppCard(
            backgroundColor: AppDesignColors.warningTint,
            borderColor: AppDesignColors.warning,
            padding: const EdgeInsets.all(AppDesignSpacing.md12),
            child: Text(
              StatementText.offlineCopy(stmt.periodLabel),
              style: AppDesignTypography.bodySm,
            ),
          ),
          const SizedBox(height: AppDesignSpacing.sm),
        ],
        _StatementPaperCard(stmt: stmt),
      ],
    );
  }

  Widget _buildActionsBar(BuildContext context, StatementViewState state) {
    final busy = state.busy;
    return Container(
      decoration: const BoxDecoration(
        color: AppDesignColors.surfaceCard,
        border: Border(top: BorderSide(color: AppDesignColors.borderSubtle)),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppDesignSpacing.screenHorizontal,
        AppDesignSpacing.sm,
        AppDesignSpacing.screenHorizontal,
        AppDesignSpacing.sm,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: StatementText.sharePdf,
                  leadingIcon: AppIcons.share,
                  loading: busy == StatementAction.share,
                  onPressed: busy != null
                      ? null
                      : () => _runAction(_cubit.sharePdf),
                ),
              ),
              const SizedBox(width: AppDesignSpacing.xs),
              Expanded(
                child: AppButton(
                  label: StatementText.savePdf,
                  variant: AppButtonVariant.secondary,
                  loading: busy == StatementAction.save,
                  onPressed: busy != null
                      ? null
                      : () => _runAction(_cubit.savePdf),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppDesignSpacing.xs),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'WhatsApp',
                  leadingIcon: AppIcons.whatsapp,
                  height: 40,
                  variant: AppButtonVariant.ghost,
                  onPressed: () => _openWhatsApp(withLink: false),
                ),
              ),
              Expanded(
                child: AppButton(
                  label: 'WA + Link',
                  leadingIcon: AppIcons.whatsapp,
                  height: 40,
                  variant: AppButtonVariant.ghost,
                  onPressed: () => _openWhatsApp(withLink: true),
                ),
              ),
              Expanded(
                child: AppButton(
                  label: StatementText.copyLink,
                  height: 40,
                  variant: AppButtonVariant.ghost,
                  loading: busy == StatementAction.copyLink,
                  onPressed: busy != null
                      ? null
                      : () => _runAction(_cubit.copyLink),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatementPaperCard extends StatelessWidget {
  const _StatementPaperCard({required this.stmt});

  final Statement stmt;

  @override
  Widget build(BuildContext context) {
    final closingSign = stmt.closingDue > Decimal.zero
        ? 1
        : stmt.closingDue < Decimal.zero
        ? -1
        : 0;

    return AppCard(
      padding: const EdgeInsets.all(AppDesignSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            stmt.businessName.isNotEmpty
                ? stmt.businessName
                : StatementText.paperTitle,
            style: AppDesignTypography.headlineSm,
          ),
          Text(
            '${StatementText.paperTitle} · ${stmt.periodLabel}',
            style: AppDesignTypography.bodySm,
          ),
          const SizedBox(height: AppDesignSpacing.xs),
          Text(
            stmt.partyName,
            style: AppDesignTypography.labelLg,
          ),
          if (stmt.partyPhone != null && stmt.partyPhone!.isNotEmpty)
            Text(stmt.partyPhone!, style: AppDesignTypography.bodySm.tnum),
          const Divider(height: 20, color: AppDesignColors.borderSubtle),
          _SummaryRow(
            label: StatementText.opening,
            value: formatPKR(stmt.openingDue.abs(), hideZeroDecimals: false),
          ),
          _SummaryRow(
            label: StatementText.charges,
            value: formatPKR(stmt.charges, hideZeroDecimals: false),
          ),
          _SummaryRow(
            label: StatementText.payments,
            value: formatPKR(stmt.payments, hideZeroDecimals: false),
          ),
          const Divider(height: 16, color: AppDesignColors.borderSubtle),
          _SummaryRow(
            label: StatementText.closingLabel(stmt.partyType, closingSign),
            value: formatPKR(stmt.closingDue.abs(), hideZeroDecimals: false),
            bold: true,
          ),
          if (stmt.rows.isNotEmpty) ...[
            const Divider(height: 20, color: AppDesignColors.borderSubtle),
            for (final r in stmt.rows) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            r.documentNumber != null &&
                                    r.documentNumber!.isNotEmpty
                                ? '${r.typeLabel} · ${r.documentNumber}'
                                : r.typeLabel,
                            style: AppDesignTypography.labelMd.copyWith(
                              decoration: r.reversed
                                  ? TextDecoration.lineThrough
                                  : TextDecoration.none,
                            ),
                          ),
                        ),
                        Text(
                          r.debit > Decimal.zero
                              ? formatPKR(r.debit, hideZeroDecimals: true)
                              : formatPKR(r.credit, hideZeroDecimals: true),
                          style: AppDesignTypography.labelMd.tnum,
                        ),
                      ],
                    ),
                    if (r.date != null)
                      Text(
                        KhataFormat.day(r.date!),
                        style: AppDesignTypography.bodySm.tnum,
                      ),
                    if (r.items.isNotEmpty)
                      for (final item in r.items)
                        Padding(
                          padding: const EdgeInsets.only(left: 12, top: 2),
                          child: Text(
                            '${item.name} × ${item.qty} = ${formatPKR(item.lineTotal, hideZeroDecimals: true)}',
                            style: AppDesignTypography.bodySm.tnum,
                          ),
                        ),
                  ],
                ),
              ),
            ],
          ],
          if (stmt.paymentInstructions.isNotEmpty) ...[
            const Divider(height: 20, color: AppDesignColors.borderSubtle),
            Text('How to pay', style: AppDesignTypography.labelMd),
            const SizedBox(height: 4),
            for (final p in stmt.paymentInstructions)
              Text(p.line, style: AppDesignTypography.bodySm),
          ],
          if (stmt.showPoweredBy) ...[
            const SizedBox(height: AppDesignSpacing.sm),
            Text(
              'Powered by Pak Khata',
              textAlign: TextAlign.center,
              style: AppDesignTypography.bodySm,
            ),
          ],
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.bold = false,
  });

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = bold
        ? AppDesignTypography.labelLg
        : AppDesignTypography.bodyMd;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text(value, style: style.tnum),
        ],
      ),
    );
  }
}
