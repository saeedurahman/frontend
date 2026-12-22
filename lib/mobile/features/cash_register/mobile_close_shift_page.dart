import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/features/cash_register/data/models/register_shift_model.dart';
import 'package:frantend/features/cash_register/domain/shift_math.dart';
import 'package:frantend/features/cash_register/domain/shift_report.dart';
import 'package:frantend/features/cash_register/domain/shift_text.dart';
import 'package:frantend/mobile/features/cash_register/mobile_cash_register_cubit.dart';
import 'package:frantend/mobile/features/cash_register/mobile_shift_widgets.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Count the drawer and close the shift. Pops `true` once it is closed.
class MobileCloseShiftPage extends StatefulWidget {
  const MobileCloseShiftPage({
    super.key,
    required this.cubit,
    required this.shift,
  });

  final MobileCashRegisterCubit cubit;
  final RegisterShiftModel shift;

  @override
  State<MobileCloseShiftPage> createState() => _MobileCloseShiftPageState();
}

class _MobileCloseShiftPageState extends State<MobileCloseShiftPage> {
  final _counted = TextEditingController();
  final _note = TextEditingController();
  ShiftReport? _report;
  String? _loadError;
  String? _fieldError;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _counted.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    final result = await widget.cubit.report(widget.shift);
    if (!mounted) return;
    setState(() => result.fold(
          (failure) => _loadError = failure.message,
          (report) => _report = report,
        ));
  }

  Future<void> _close() async {
    final report = _report;
    if (report == null || _busy) return;
    final counted = ShiftAmountField.read(_counted);
    if (counted == null) {
      setState(() => _fieldError = ShiftText.countRequired);
      return;
    }
    final difference = ShiftMath.difference(counted, report.expected);
    if (ShiftMath.kindOf(difference) != ShiftDifference.exact) {
      final sure = await showAppConfirmDialog(
        context: context,
        title: ShiftReport.differenceText(difference),
        message: 'The count does not match the expected cash. Close anyway?',
        confirmLabel: ShiftText.closeShift,
        cancelLabel: 'Count again',
        destructive: ShiftMath.kindOf(difference) == ShiftDifference.short,
      );
      if (sure != true || !mounted) return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.cubit.closeShift(
      widget.shift,
      counted: counted,
      notes: _note.text,
    );
    if (!mounted) return;
    result.fold(
      (failure) => setState(() {
        _busy = false;
        _error = failure.message;
      }),
      (_) => Navigator.of(context).pop(true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final counted = ShiftAmountField.read(_counted);
    final difference = report == null || counted == null
        ? null
        : ShiftMath.difference(counted, report.expected);
    return ShiftScaffold(
      title: ShiftText.closeShift,
      bottom: report == null
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_error != null) ...[
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: AppDesignTypography.bodySm.copyWith(
                      color: AppDesignColors.udhaar,
                    ),
                  ),
                  const SizedBox(height: AppDesignSpacing.sm),
                ],
                AppButton(
                  key: const Key('close-shift-submit'),
                  label: ShiftText.closeShift,
                  expand: true,
                  loading: _busy,
                  onPressed: _close,
                ),
              ],
            ),
      body: report == null
          ? Padding(
              padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
              child: _loadError == null
                  ? const AppSkeletonBox(width: double.infinity, height: 180)
                  : AppErrorState(
                      message: _loadError!,
                      retryLabel: 'Retry',
                      onRetry: _load,
                    ),
            )
          : ListView(
              padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
              children: [
                if (report.notSynced) const ShiftNotice(ShiftText.notSynced),
                ShiftCard(
                  children: [
                    ShiftBigNumber(
                      label: ShiftText.expectedInDrawer,
                      amount: report.expected,
                    ),
                  ],
                ),
                ShiftAmountField(
                  key: const Key('close-shift-counted'),
                  label: ShiftText.countedCash,
                  help: ShiftText.countedHelp,
                  errorText: _fieldError,
                  controller: _counted,
                  onChanged: (_) => setState(() => _fieldError = null),
                ),
                const SizedBox(height: AppDesignSpacing.md12),
                if (difference != null) ...[
                  ShiftDifferenceBadge(difference: difference),
                  const SizedBox(height: AppDesignSpacing.md12),
                ],
                AppTextField(
                  label: difference != null &&
                          ShiftMath.kindOf(difference) != ShiftDifference.exact
                      ? ShiftText.noteWhy
                      : ShiftText.note,
                  controller: _note,
                ),
                const SizedBox(height: AppDesignSpacing.md),
                ShiftCard(
                  title: 'Cash drawer',
                  children: [
                    for (final r in report.drawer)
                      ShiftMoneyRow(
                        label: r.label,
                        value: r.money,
                        strong: r.strong,
                      ),
                  ],
                ),
              ],
            ),
    );
  }
}
