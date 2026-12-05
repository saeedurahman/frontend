import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/platform/haptics_service.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/khata/presentation/cubit/paid_now_cubit.dart';
import 'package:frantend/features/khata/presentation/widgets/paid_now_section.dart';
import 'package:frantend/features/quick_add/data/feedback_sound.dart';
import 'package:frantend/features/quick_add/domain/quick_add_flow.dart';
import 'package:frantend/features/quick_add/domain/quick_add_repository.dart';
import 'package:frantend/features/quick_add/domain/quick_add_row.dart';
import 'package:frantend/features/quick_add/presentation/cubit/quick_add_cubit.dart';
import 'package:frantend/features/quick_add/presentation/cubit/quick_add_state.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// M5-S2 Quick Add by Scan: continuous camera scan, GS1/normalisation &
/// `/products/lookup` via shared [QuickAddCubit] (suggestions hook stays null),
/// draft list with qty steppers, cost & sale price, batch & expiry for items
/// that track expiry (same rules and payload as the desktop grid), supplier &
/// Paid now, and Save all with per-line results.
class MobileQuickAddPage extends StatefulWidget {
  const MobileQuickAddPage({
    super.key,
    required this.access,
    this.cubit,
    this.paidNowCubit,
    this.soundService,
    this.hapticsService,
    this.showCamera = true,
  });

  final UserAccess access;
  final QuickAddCubit? cubit;
  final PaidNowCubit? paidNowCubit;
  final FeedbackSoundService? soundService;
  final HapticsService? hapticsService;
  final bool showCamera;

  static Future<void> open(BuildContext context, {required UserAccess access}) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => MobileQuickAddPage(access: access)),
    );
  }

  @override
  State<MobileQuickAddPage> createState() => _MobileQuickAddPageState();
}

class _MobileQuickAddPageState extends State<MobileQuickAddPage> {
  late final QuickAddCubit _cubit = widget.cubit ?? sl<QuickAddCubit>();
  late final PaidNowCubit? _paidNow =
      widget.paidNowCubit ??
      (sl.isRegistered<PaidNowCubit>() ? sl<PaidNowCubit>() : null);
  late final FeedbackSoundService _sound =
      widget.soundService ??
      (sl.isRegistered<FeedbackSoundService>()
          ? sl<FeedbackSoundService>()
          : const NoFeedbackSound());
  late final HapticsService _haptics =
      widget.hapticsService ??
      (sl.isRegistered<HapticsService>()
          ? sl<HapticsService>()
          : const SystemHapticsService());

  final _manualCtrl = TextEditingController();
  bool _cameraExpanded = true;
  String? _lastScan;
  DateTime _lastScanAt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    if (_paidNow != null) {
      if (widget.paidNowCubit == null) {
        unawaited(_paidNow.init());
      }
      _cubit.paidNow = _paidNow;
    }
    if (widget.cubit == null) {
      unawaited(_cubit.start());
    }
  }

  @override
  void dispose() {
    if (identical(_cubit.paidNow, _paidNow)) {
      _cubit.paidNow = null;
    }
    if (widget.paidNowCubit == null) {
      unawaited(_paidNow?.close() ?? Future<void>.value());
    }
    if (widget.cubit == null) {
      unawaited(_cubit.close());
    }
    _manualCtrl.dispose();
    super.dispose();
  }

  void _onCameraDetect(BarcodeCapture capture) {
    final code = capture.barcodes.firstOrNull?.rawValue?.trim();
    if (code == null || code.isEmpty) return;
    final now = DateTime.now();
    if (code == _lastScan &&
        now.difference(_lastScanAt) < const Duration(milliseconds: 1400)) {
      return;
    }
    _lastScan = code;
    _lastScanAt = now;
    unawaited(_cubit.scan(code));
  }

  void _submitManualBarcode() {
    final code = _manualCtrl.text.trim();
    if (code.isEmpty) return;
    _manualCtrl.clear();
    unawaited(_cubit.scan(code));
  }

  Future<void> _pickSupplier(QuickAddState state) async {
    // Same as the expiry picker: no keyboard for the last field afterwards.
    FocusManager.instance.primaryFocus?.unfocus();
    final chosen = await showAppBottomSheet<PickOption>(
      context: context,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          AppDesignSpacing.md,
          AppDesignSpacing.sm,
          AppDesignSpacing.md,
          AppDesignSpacing.md + MediaQuery.viewPaddingOf(ctx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Select supplier', style: AppDesignTypography.headlineSm),
            const SizedBox(height: AppDesignSpacing.sm),
            for (final sup in state.options.suppliers)
              ListTile(
                title: Text(sup.label),
                trailing: state.supplierId == sup.id
                    ? const AppIcon(
                        AppIcons.check,
                        size: 18,
                        color: AppDesignColors.primary,
                      )
                    : null,
                onTap: () => Navigator.of(ctx).pop(sup),
              ),
          ],
        ),
      ),
    );
    if (chosen != null && mounted) {
      _cubit.setSupplier(chosen.id, chosen.label);
    }
  }

  /// Expiry dates are picked, never typed: a date before today is refused by
  /// the same check as the desktop grid, so the picker starts at today.
  Future<void> _pickExpiry(QuickAddRow row) async {
    // Unfocus the field itself (not the page scope): that also clears the
    // page's "last focused" entry, so the keyboard does not come back when
    // the picker closes.
    FocusManager.instance.primaryFocus?.unfocus();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final last = DateTime(today.year + 15, 12, 31);
    var initial = row.expiry ?? DateTime(today.year + 1, today.month + 1, 0);
    if (initial.isBefore(today)) initial = today;
    if (initial.isAfter(last)) initial = last;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: last,
      helpText: 'Expiry date',
      fieldLabelText: 'Expiry date',
    );
    if (picked != null && mounted) _cubit.setExpiry(row.id, picked);
  }

  Future<void> _showSummaryDialog(QuickAddSummary summary) async {
    await showAppBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          AppDesignSpacing.md,
          AppDesignSpacing.sm,
          AppDesignSpacing.md,
          AppDesignSpacing.md + MediaQuery.viewPaddingOf(ctx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(summary.headline, style: AppDesignTypography.headlineSm),
            if (summary.paidNote != null) ...[
              const SizedBox(height: AppDesignSpacing.xs),
              Text(
                summary.paidNote!,
                style: AppDesignTypography.bodyMd.copyWith(
                  color: AppDesignColors.primary,
                ),
              ),
            ],
            const SizedBox(height: AppDesignSpacing.sm),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: summary.lines.length,
                itemBuilder: (_, i) {
                  final line = summary.lines[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        AppIcon(
                          line.ok ? AppIcons.check : AppIcons.warning,
                          size: 16,
                          color: line.ok
                              ? AppDesignColors.jama
                              : AppDesignColors.udhaar,
                        ),
                        const SizedBox(width: AppDesignSpacing.sm),
                        Expanded(
                          child: Text(
                            line.name,
                            style: AppDesignTypography.bodyMd,
                          ),
                        ),
                        Text(
                          line.text,
                          style: AppDesignTypography.labelSm.copyWith(
                            color: line.ok
                                ? AppDesignColors.jama
                                : AppDesignColors.udhaar,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: AppDesignSpacing.md),
            AppButton(
              label: 'Done',
              onPressed: () {
                _cubit.dismissSummary();
                Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canPaidNow = widget.access.can(Perm.suppliersPaymentsCreate);
    final canPurchase = widget.access.can(Perm.purchasesCreate);
    // Read above the Scaffold: its body sees no keyboard inset (the Scaffold
    // already shrinks the body for it).
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      appBar: AppBar(
        backgroundColor: AppDesignColors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const AppIcon(AppIcons.back, size: 22),
        ),
        title: const Text('Quick Add by Scan'),
        actions: [
          if (widget.showCamera)
            IconButton(
              tooltip: _cameraExpanded ? 'Hide camera' : 'Show camera',
              onPressed: () =>
                  setState(() => _cameraExpanded = !_cameraExpanded),
              icon: const AppIcon(AppIcons.posBarcode, size: 20),
            ),
        ],
      ),
      body: MultiBlocListener(
        listeners: [
          BlocListener<QuickAddCubit, QuickAddState>(
            bloc: _cubit,
            listenWhen: (a, b) => a.feedback?.token != b.feedback?.token,
            listener: (context, s) {
              final fb = s.feedback;
              if (fb == null) return;
              switch (fb.tone) {
                case ScanTone.success:
                  _sound.play(FeedbackSound.success);
                  _haptics.light();
                case ScanTone.warning:
                  _sound.play(FeedbackSound.success);
                  _haptics.medium();
                case ScanTone.error:
                  _sound.play(FeedbackSound.error);
                  _haptics.medium();
              }
            },
          ),
          BlocListener<QuickAddCubit, QuickAddState>(
            bloc: _cubit,
            listenWhen: (a, b) => a.summary?.token != b.summary?.token,
            listener: (context, s) {
              if (s.summary != null) {
                unawaited(_showSummaryDialog(s.summary!));
              }
            },
          ),
        ],
        child: BlocBuilder<QuickAddCubit, QuickAddState>(
          bloc: _cubit,
          builder: (context, state) {
            if (state.loading) {
              return const Center(child: CircularProgressIndicator());
            }

            // The camera folds away while the keyboard is up, and the scan
            // header scrolls with the lines: only Save all is pinned, so the
            // field being typed in and Save all stay on screen (360 x 640 too).
            final header = Padding(
              padding: const EdgeInsets.fromLTRB(
                AppDesignSpacing.screenHorizontal,
                AppDesignSpacing.sm,
                AppDesignSpacing.screenHorizontal,
                AppDesignSpacing.xs,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (canPurchase)
                    AppSegmentedTabs<QuickAddMode>(
                      selected: state.mode,
                      onChanged: _cubit.setMode,
                      items: const [
                        AppSegmentedTabItem(
                          value: QuickAddMode.openingStock,
                          label: 'Opening stock',
                          icon: AppIcons.posList,
                        ),
                        AppSegmentedTabItem(
                          value: QuickAddMode.purchase,
                          label: 'Purchase',
                          icon: AppIcons.posPurchase,
                        ),
                      ],
                    ),
                  const SizedBox(height: AppDesignSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _manualCtrl,
                          onSubmitted: (_) => _submitManualBarcode(),
                          decoration: const InputDecoration(
                            labelText: 'Scan or type barcode',
                          ),
                        ),
                      ),
                      const SizedBox(width: AppDesignSpacing.xs),
                      AppButton(label: 'Add', onPressed: _submitManualBarcode),
                    ],
                  ),
                  if (state.feedback != null) ...[
                    const SizedBox(height: AppDesignSpacing.xs),
                    Text(
                      state.feedback!.message,
                      style: AppDesignTypography.labelSm.copyWith(
                        color: switch (state.feedback!.tone) {
                          ScanTone.success => AppDesignColors.jama,
                          ScanTone.warning => AppDesignColors.warning,
                          ScanTone.error => AppDesignColors.udhaar,
                        },
                      ),
                    ),
                  ],
                  if (state.banner != null) ...[
                    const SizedBox(height: AppDesignSpacing.xs),
                    Text(
                      state.banner!,
                      key: const Key('qa-banner'),
                      style: AppDesignTypography.bodySm.copyWith(
                        color: state.online
                            ? AppDesignColors.udhaar
                            : AppDesignColors.warning,
                      ),
                    ),
                  ],
                  if (state.restorable != null && state.rows.isEmpty) ...[
                    const SizedBox(height: AppDesignSpacing.sm),
                    AppButton(
                      label: 'Resume draft (${state.restorable} items)',
                      variant: AppButtonVariant.secondary,
                      onPressed: _cubit.resumeDraft,
                    ),
                  ],
                ],
              ),
            );
            const listPad = EdgeInsets.symmetric(
              horizontal: AppDesignSpacing.screenHorizontal,
            );
            return Column(
              children: [
                if (widget.showCamera && _cameraExpanded && !keyboardOpen)
                  SizedBox(
                    height: 160,
                    width: double.infinity,
                    child: MobileScanner(onDetect: _onCameraDetect),
                  ),
                Expanded(
                  child: CustomScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      SliverToBoxAdapter(child: header),
                      if (state.rows.isEmpty)
                        const SliverFillRemaining(
                          hasScrollBody: false,
                          child: Padding(
                            padding: EdgeInsets.all(
                              AppDesignSpacing.screenHorizontal,
                            ),
                            child: AppEmptyState(
                              illustration: AppIllustrations.emptyCatalog,
                              message:
                                  'Scan a barcode above to start adding stock or new products.',
                            ),
                          ),
                        )
                      else ...[
                        SliverPadding(
                          padding: listPad.copyWith(top: AppDesignSpacing.sm),
                          sliver: SliverList.builder(
                            itemCount: state.rows.length,
                            itemBuilder: (context, index) {
                              final row = state.rows[index];
                              return Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppDesignSpacing.sm,
                                ),
                                child: _QuickAddRowCard(
                                  row: row,
                                  batchRequired: state.settings.requireBatch,
                                  onSetText: (field, val) =>
                                      _cubit.setText(row.id, field, val),
                                  onPickExpiry: () => _pickExpiry(row),
                                  onDelete: () => _cubit.deleteRow(row.id),
                                ),
                              );
                            },
                          ),
                        ),
                        if (state.mode == QuickAddMode.purchase)
                          SliverPadding(
                            padding: listPad,
                            sliver: SliverToBoxAdapter(
                              child: _PurchaseOptionsCard(
                                state: state,
                                paidNow: canPaidNow ? _paidNow : null,
                                total: _cubit.purchaseTotal,
                                onPickSupplier: () => _pickSupplier(state),
                              ),
                            ),
                          ),
                        const SliverToBoxAdapter(
                          child: SizedBox(
                            height: AppDesignSpacing.screenHorizontal,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (state.rows.isNotEmpty)
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.fromLTRB(
                      AppDesignSpacing.screenHorizontal,
                      AppDesignSpacing.sm,
                      AppDesignSpacing.screenHorizontal,
                      AppDesignSpacing.sm +
                          MediaQuery.viewPaddingOf(context).bottom,
                    ),
                    decoration: const BoxDecoration(
                      color: AppDesignColors.surfaceCard,
                      border: Border(
                        top: BorderSide(color: AppDesignColors.borderSubtle),
                      ),
                    ),
                    child: AppButton(
                      label: state.saving
                          ? 'Saving…'
                          : 'Save all (${state.rows.length})',
                      loading: state.saving,
                      onPressed: state.saving ? null : _cubit.save,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PurchaseOptionsCard extends StatelessWidget {
  const _PurchaseOptionsCard({
    required this.state,
    required this.paidNow,
    required this.total,
    required this.onPickSupplier,
  });

  final QuickAddState state;
  final PaidNowCubit? paidNow;
  final Decimal total;
  final VoidCallback onPickSupplier;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppDesignSpacing.md),
      decoration: BoxDecoration(
        color: AppDesignColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppDesignRadii.card),
        border: Border.all(color: AppDesignColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Supplier', style: AppDesignTypography.labelMd),
                    Text(
                      state.supplierName ?? 'Select supplier',
                      style: AppDesignTypography.bodyMd,
                    ),
                  ],
                ),
              ),
              AppButton(
                label: state.supplierName == null ? 'Choose' : 'Change',
                variant: AppButtonVariant.secondary,
                onPressed: onPickSupplier,
              ),
            ],
          ),
          if (paidNow != null) ...[
            const SizedBox(height: AppDesignSpacing.sm),
            BlocProvider<PaidNowCubit>.value(
              value: paidNow!,
              child: PaidNowSection(total: total, enabled: !state.saving),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuickAddRowCard extends StatelessWidget {
  const _QuickAddRowCard({
    required this.row,
    required this.batchRequired,
    required this.onSetText,
    required this.onPickExpiry,
    required this.onDelete,
  });

  final QuickAddRow row;

  /// The business requires a batch number on every stock line
  /// (`QuickAddSettings.requireBatch`).
  final bool batchRequired;
  final void Function(QuickAddField, String) onSetText;
  final VoidCallback onPickExpiry;
  final VoidCallback onDelete;

  /// Same fields as the desktop grid's Batch / Expiry cells, per line: shown
  /// for an item that tracks expiry (and the batch also when the business
  /// requires one), hidden for every other item.
  bool get _showBatch => row.trackExpiry || batchRequired;
  bool get _showExpiry => row.trackExpiry;

  @override
  Widget build(BuildContext context) {
    final (badgeLabel, color, tint) = switch (row.status) {
      RowStatus.known => (
        'Known',
        AppDesignColors.jama,
        AppDesignColors.jamaTint,
      ),
      RowStatus.newReady => (
        'New',
        AppDesignColors.info,
        AppDesignColors.infoTint,
      ),
      RowStatus.needsName => (
        'Needs name',
        AppDesignColors.warning,
        AppDesignColors.warningTint,
      ),
      RowStatus.error => (
        'Error',
        AppDesignColors.udhaar,
        AppDesignColors.udhaarTint,
      ),
    };

    final qtyNum = row.qty.toBigInt().toInt();
    final errorField = row.error?.field;
    String? errorOn(QuickAddField f) =>
        errorField == f ? row.error!.message : null;
    final inlineError =
        errorField == QuickAddField.batch && _showBatch ||
        errorField == QuickAddField.expiry && _showExpiry;

    return Container(
      padding: const EdgeInsets.all(AppDesignSpacing.md12),
      decoration: BoxDecoration(
        color: AppDesignColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppDesignRadii.card),
        border: Border.all(color: AppDesignColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(AppDesignRadii.pill),
                ),
                child: Text(
                  badgeLabel,
                  style: AppDesignTypography.labelSm.copyWith(color: color),
                ),
              ),
              const SizedBox(width: AppDesignSpacing.xs),
              Expanded(
                child: Text(
                  row.barcode,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppDesignTypography.bodySm.tnum,
                ),
              ),
              IconButton(
                tooltip: 'Remove line',
                onPressed: onDelete,
                icon: const AppIcon(
                  AppIcons.trash,
                  size: 18,
                  color: AppDesignColors.udhaar,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppDesignSpacing.xs),
          TextFormField(
            key: ValueKey('qa-name-${row.id}-${row.status.name}'),
            initialValue: row.name,
            onChanged: (v) => onSetText(QuickAddField.name, v),
            decoration: InputDecoration(
              labelText: row.status == RowStatus.needsName
                  ? 'Product name *'
                  : 'Product name',
            ),
          ),
          const SizedBox(height: AppDesignSpacing.sm),
          Row(
            children: [
              AppIconCircleButton(
                icon: AppIcons.minus,
                semanticLabel: 'Decrease qty',
                onPressed: qtyNum > 1
                    ? () => onSetText(QuickAddField.qty, '${qtyNum - 1}')
                    : null,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDesignSpacing.sm,
                ),
                child: Text(
                  '${row.qty}',
                  style: AppDesignTypography.titleMd.tnum,
                ),
              ),
              AppIconCircleButton(
                icon: AppIcons.plus,
                semanticLabel: 'Increase qty',
                onPressed: () => onSetText(QuickAddField.qty, '${qtyNum + 1}'),
              ),
              const SizedBox(width: AppDesignSpacing.sm),
              Expanded(
                child: TextFormField(
                  key: ValueKey('qa-cost-${row.id}'),
                  initialValue: row.cost?.toString() ?? '',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (v) => onSetText(QuickAddField.cost, v),
                  decoration: const InputDecoration(labelText: 'Cost'),
                ),
              ),
              const SizedBox(width: AppDesignSpacing.xs),
              Expanded(
                child: TextFormField(
                  key: ValueKey('qa-sale-${row.id}'),
                  initialValue: row.salePrice?.toString() ?? '',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (v) => onSetText(QuickAddField.salePrice, v),
                  decoration: const InputDecoration(labelText: 'Sale'),
                ),
              ),
            ],
          ),
          if (_showBatch || _showExpiry) ...[
            const SizedBox(height: AppDesignSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_showBatch)
                  Expanded(
                    child: _BatchField(
                      key: ValueKey('qa-batch-${row.id}'),
                      value: row.batchNo,
                      label: batchRequired ? 'Batch no. *' : 'Batch no.',
                      errorText: errorOn(QuickAddField.batch),
                      onChanged: (v) => onSetText(QuickAddField.batch, v),
                    ),
                  ),
                if (_showBatch && _showExpiry)
                  const SizedBox(width: AppDesignSpacing.xs),
                if (_showExpiry)
                  Expanded(
                    child: Semantics(
                      button: true,
                      label: 'Pick expiry date',
                      child: InkWell(
                        key: ValueKey('qa-expiry-${row.id}'),
                        onTap: onPickExpiry,
                        borderRadius: BorderRadius.circular(
                          AppDesignRadii.input,
                        ),
                        child: InputDecorator(
                          isEmpty: row.expiry == null,
                          decoration: InputDecoration(
                            labelText: 'Expiry date *',
                            errorText: errorOn(QuickAddField.expiry),
                            errorMaxLines: 2,
                            suffixIcon: const Padding(
                              padding: EdgeInsetsDirectional.only(
                                end: AppDesignSpacing.sm,
                              ),
                              child: AppIcon(AppIcons.calendar, size: 18),
                            ),
                            suffixIconConstraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 24,
                            ),
                          ),
                          child: Text(
                            row.expiry == null
                                ? ''
                                : DateFormat('dd MMM yy').format(row.expiry!),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppDesignTypography.bodyMd.tnum,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (row.error != null && !inlineError) ...[
            const SizedBox(height: AppDesignSpacing.xs),
            Text(
              row.error!.message,
              style: AppDesignTypography.labelSm.copyWith(
                color: AppDesignColors.udhaar,
              ),
            ),
          ],
          if (row.cost != null) ...[
            const SizedBox(height: AppDesignSpacing.xs),
            Text(
              'Line cost: ${formatPKR(row.cost! * row.qty, hideZeroDecimals: true)}',
              style: AppDesignTypography.bodySm.tnum,
            ),
          ],
        ],
      ),
    );
  }
}

/// The batch number of one line. A later GS1 scan can fill the batch of a line
/// already on screen, so an outside change is shown unless the field is being
/// typed in.
class _BatchField extends StatefulWidget {
  const _BatchField({
    super.key,
    required this.value,
    required this.label,
    required this.errorText,
    required this.onChanged,
  });

  final String value;
  final String label;
  final String? errorText;
  final ValueChanged<String> onChanged;

  @override
  State<_BatchField> createState() => _BatchFieldState();
}

class _BatchFieldState extends State<_BatchField> {
  late final _ctrl = TextEditingController(text: widget.value);
  final _focus = FocusNode();

  @override
  void didUpdateWidget(covariant _BatchField old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && widget.value != _ctrl.text) {
      _ctrl.text = widget.value;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _ctrl,
      focusNode: _focus,
      textCapitalization: TextCapitalization.characters,
      textInputAction: TextInputAction.done,
      onChanged: widget.onChanged,
      decoration: InputDecoration(
        labelText: widget.label,
        errorText: widget.errorText,
        errorMaxLines: 2,
      ),
    );
  }
}
