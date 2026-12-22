import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:flutter/material.dart';
import 'package:frantend/core/data_changes/data_change_bus.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/platform/file_share_service.dart';
import 'package:frantend/core/platform/url_launcher_service.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/cash_register/domain/shift_report.dart';
import 'package:frantend/features/cash_register/domain/shift_report_pdf.dart';
import 'package:frantend/features/cash_register/domain/shift_text.dart';
import 'package:frantend/mobile/features/cash_register/mobile_shift_widgets.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

typedef ShiftReportLoader = Future<Either<Failure, ShiftReport>> Function();

/// The closing summary of one shift: on screen, as a PDF and as a message.
class MobileShiftSummaryPage extends StatefulWidget {
  const MobileShiftSummaryPage({
    super.key,
    required this.load,
    required this.share,
    required this.launcher,
    this.dataChanges,
  });

  final ShiftReportLoader load;
  final DataChangeBus? dataChanges;
  final FileShareService share;
  final UrlLauncherService launcher;

  @override
  State<MobileShiftSummaryPage> createState() => _MobileShiftSummaryPageState();
}

class _MobileShiftSummaryPageState extends State<MobileShiftSummaryPage> {
  ShiftReport? _report;
  String? _error;
  bool _sharing = false;
  StreamSubscription<DataChange>? _changes;
  int _read = 0;

  @override
  void initState() {
    super.initState();
    // A shift closed offline reaches the server while this is on screen: read
    // again, so the "not synced" notice leaves and the figures are current.
    _changes = (widget.dataChanges ?? DataChangeBus.instance)
        .changes
        .where((c) => c.topics.contains(DataTopic.shifts))
        .listen((_) => _load());
    _load();
  }

  @override
  void dispose() {
    unawaited(_changes?.cancel());
    super.dispose();
  }

  Future<void> _load() async {
    final read = ++_read;
    setState(() => _error = null);
    final result = await widget.load();
    // A newer read has been started: its answer wins.
    if (!mounted || read != _read) return;
    setState(() => result.fold(
          (failure) => _error = failure.message,
          (report) => _report = report,
        ));
  }

  Future<void> _share(Future<void> Function(ShiftReport report) send) async {
    final report = _report;
    if (report == null || _sharing) return;
    setState(() => _sharing = true);
    try {
      await send(report);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(ShiftText.shareFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _sendPdf(ShiftReport report) async {
    final bytes = await ShiftReportPdf.render(report);
    await widget.share.share(report.fileName, bytes);
  }

  /// Opens WhatsApp's own chat picker with the summary written out; any other
  /// app when WhatsApp cannot be opened.
  Future<void> _sendText(ShiftReport report) async {
    var opened = false;
    try {
      opened = await widget.launcher.launch(
        Uri.parse(
          'https://wa.me/?text=${Uri.encodeComponent(report.plainText)}',
        ),
      );
    } catch (_) {
      // No app for the link: the share sheet below.
    }
    if (!opened) await widget.share.shareText(report.plainText);
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    return ShiftScaffold(
      title: report?.title ?? 'Shift summary',
      bottom: report == null
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppButton(
                  key: const Key('shift-share-pdf'),
                  label: ShiftText.sharePdf,
                  leadingIcon: AppIcons.share,
                  expand: true,
                  loading: _sharing,
                  onPressed: () => _share(_sendPdf),
                ),
                const SizedBox(height: AppDesignSpacing.xs),
                AppButton(
                  key: const Key('shift-share-text'),
                  label: ShiftText.shareText,
                  leadingIcon: AppIcons.whatsapp,
                  variant: AppButtonVariant.ghost,
                  expand: true,
                  onPressed: () => _share(_sendText),
                ),
              ],
            ),
      body: report == null
          ? Padding(
              padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
              child: _error == null
                  ? const Column(
                      children: [
                        AppSkeletonBox(width: double.infinity, height: 140),
                        SizedBox(height: AppDesignSpacing.md12),
                        AppSkeletonBox(width: double.infinity, height: 220),
                      ],
                    )
                  : AppErrorState(
                      message: _error!,
                      retryLabel: 'Retry',
                      onRetry: _load,
                    ),
            )
          : _SummaryBody(report: report),
    );
  }
}

class _SummaryBody extends StatelessWidget {
  const _SummaryBody({required this.report});

  final ShiftReport report;

  @override
  Widget build(BuildContext context) {
    final difference = report.difference;
    final secondary = AppDesignTypography.bodySm.copyWith(
      color: AppDesignColors.textSecondary,
    );
    return ListView(
      padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
      children: [
        if (report.notSynced) const ShiftNotice(ShiftText.notSynced),
        for (final note in report.refused) ShiftNotice(note),
        ShiftCard(
          children: [
            ShiftBigNumber(
              label: report.counted == null
                  ? ShiftText.expectedInDrawer
                  : ShiftText.countedCash,
              amount: report.counted ?? report.expected,
            ),
            if (difference != null) ...[
              const SizedBox(height: AppDesignSpacing.xs),
              Text(
                'Expected ${formatPKR(report.expected)}',
                style: secondary.tnum,
              ),
              const SizedBox(height: AppDesignSpacing.md12),
              ShiftDifferenceBadge(difference: difference),
            ],
            const SizedBox(height: AppDesignSpacing.md12),
            if (report.registerName != null)
              Text(report.registerName!, style: AppDesignTypography.labelLg),
            Text('Opened ${report.openedLine}', style: secondary),
            if (report.closedLine != null)
              Text('Closed ${report.closedLine}', style: secondary),
          ],
        ),
        ShiftCard(
          title: 'Sales by payment method',
          children: [
            for (final r in report.sales)
              ShiftMoneyRow(label: r.label, value: r.money, strong: r.strong),
          ],
        ),
        ShiftCard(
          title: 'Returns, expenses and credit',
          children: [
            for (final r in report.outgoing)
              ShiftMoneyRow(label: r.label, value: r.money),
          ],
        ),
        ShiftCard(
          title: 'Cash drawer',
          children: [
            for (final r in report.drawer)
              ShiftMoneyRow(label: r.label, value: r.money, strong: r.strong),
          ],
        ),
        ShiftMovementsCard(movements: report.summary.cashMovements),
        if ((report.shift.notes ?? '').trim().isNotEmpty)
          ShiftCard(
            title: 'Note',
            children: [
              Text(report.shift.notes!, style: AppDesignTypography.bodyMd),
            ],
          ),
      ],
    );
  }
}
