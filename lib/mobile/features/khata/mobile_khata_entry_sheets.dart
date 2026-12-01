import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/platform/haptics_service.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/core/utils/uuid_utils.dart';
import 'package:frantend/features/khata/data/khata_remote_datasource.dart';
import 'package:frantend/features/khata/data/khata_repository.dart';
import 'package:frantend/features/khata/data/models/khata_p1_models.dart';
import 'package:frantend/features/khata/domain/khata_amount.dart';
import 'package:frantend/features/khata/domain/khata_format.dart';
import 'package:frantend/features/khata/domain/khata_text.dart';
import 'package:frantend/features/khata/domain/manual_entry.dart';
import 'package:frantend/features/khata/domain/party_type.dart';
import 'package:frantend/features/khata/domain/text/entry_text.dart';
import 'package:frantend/features/khata/domain/text/khata_ui_text.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// M3-S2 Promise to Pay bottom sheet using [KhataRepository.addFollowup].
class MobilePromiseSheet extends StatefulWidget {
  const MobilePromiseSheet({
    super.key,
    required this.repository,
    required this.partyType,
    required this.partyId,
    required this.partyName,
    this.branchId,
  });

  final KhataRepository repository;
  final PartyType partyType;
  final String partyId;
  final String partyName;
  final String? branchId;

  static Future<bool> show(
    BuildContext context, {
    required KhataRepository repository,
    required PartyType partyType,
    required String partyId,
    required String partyName,
    String? branchId,
  }) async {
    final res = await showAppBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MobilePromiseSheet(
        repository: repository,
        partyType: partyType,
        partyId: partyId,
        partyName: partyName,
        branchId: branchId,
      ),
    );
    return res ?? false;
  }

  @override
  State<MobilePromiseSheet> createState() => _MobilePromiseSheetState();
}

class _MobilePromiseSheetState extends State<MobilePromiseSheet> {
  late DateTime _date;
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _date = DateTime(now.year, now.month, now.day + 1);
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final amountText = _amountCtrl.text.trim();
    final amount = amountText.isEmpty ? null : KhataAmount.parse(amountText);
    if (amountText.isNotEmpty && amount == null) {
      setState(() {
        _saving = false;
        _error = EntryText.amountInvalid;
      });
      return;
    }

    final res = await widget.repository.addFollowup(
      widget.partyType,
      widget.partyId,
      kind: FollowupKind.promise,
      promiseDate: _date,
      promiseAmount: amount,
      message: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
      branchId: widget.branchId,
    );
    if (!mounted) return;
    await res.fold(
      (f) async => setState(() {
        _saving = false;
        _error = f.message;
      }),
      (_) async {
        if (sl.isRegistered<HapticsService>()) {
          await sl<HapticsService>().light();
        }
        if (mounted) Navigator.of(context).pop(true);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final week = today.add(const Duration(days: 7));
    final month = DateTime(today.year, today.month + 1, today.day);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppDesignSpacing.md,
        AppDesignSpacing.sm,
        AppDesignSpacing.md,
        AppDesignSpacing.md +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        FollowupText.promiseTitle,
                        style: AppDesignTypography.headlineSm,
                      ),
                      Text(widget.partyName, style: AppDesignTypography.bodySm),
                    ],
                  ),
                ),
                AppIconCircleButton(
                  icon: AppIcons.close,
                  semanticLabel: KhataUiText.close,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            Text(
              FollowupText.promiseHelp,
              style: AppDesignTypography.bodySm,
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            Wrap(
              spacing: AppDesignSpacing.xs,
              runSpacing: AppDesignSpacing.xs,
              children: [
                AppCategoryChip(
                  label: FollowupText.tomorrow,
                  selected: _date == tomorrow,
                  onTap: () => setState(() => _date = tomorrow),
                ),
                AppCategoryChip(
                  label: FollowupText.inAWeek,
                  selected: _date == week,
                  onTap: () => setState(() => _date = week),
                ),
                AppCategoryChip(
                  label: FollowupText.inAMonth,
                  selected: _date == month,
                  onTap: () => setState(() => _date = month),
                ),
                AppCategoryChip(
                  label: KhataFormat.fullDay(_date),
                  selected:
                      _date != tomorrow && _date != week && _date != month,
                  onTap: _pickDate,
                ),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.md),
            AppTextField(
              label: FollowupText.amountOptional,
              hint: '0',
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            AppTextField(
              label: FollowupText.noteOptional,
              hint: 'Add a note',
              controller: _noteCtrl,
            ),
            if (_error != null) ...[
              const SizedBox(height: AppDesignSpacing.sm),
              Text(
                _error!,
                style: AppDesignTypography.bodySm.copyWith(
                  color: AppDesignColors.udhaar,
                ),
              ),
            ],
            const SizedBox(height: AppDesignSpacing.md),
            AppButton(
              label: FollowupText.savePromise,
              loading: _saving,
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}

/// M3-S2 Add Note bottom sheet using [KhataRepository.addFollowup].
class MobileAddNoteSheet extends StatefulWidget {
  const MobileAddNoteSheet({
    super.key,
    required this.repository,
    required this.partyType,
    required this.partyId,
    required this.partyName,
    this.branchId,
  });

  final KhataRepository repository;
  final PartyType partyType;
  final String partyId;
  final String partyName;
  final String? branchId;

  static Future<bool> show(
    BuildContext context, {
    required KhataRepository repository,
    required PartyType partyType,
    required String partyId,
    required String partyName,
    String? branchId,
  }) async {
    final res = await showAppBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MobileAddNoteSheet(
        repository: repository,
        partyType: partyType,
        partyId: partyId,
        partyName: partyName,
        branchId: branchId,
      ),
    );
    return res ?? false;
  }

  @override
  State<MobileAddNoteSheet> createState() => _MobileAddNoteSheetState();
}

class _MobileAddNoteSheetState extends State<MobileAddNoteSheet> {
  final _noteCtrl = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final note = _noteCtrl.text.trim();
    if (note.isEmpty) {
      setState(() => _error = EntryText.noteRequired);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final res = await widget.repository.addFollowup(
      widget.partyType,
      widget.partyId,
      kind: FollowupKind.note,
      message: note,
      branchId: widget.branchId,
    );
    if (!mounted) return;
    await res.fold(
      (f) async => setState(() {
        _saving = false;
        _error = f.message;
      }),
      (_) async {
        if (sl.isRegistered<HapticsService>()) {
          await sl<HapticsService>().light();
        }
        if (mounted) Navigator.of(context).pop(true);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppDesignSpacing.md,
        AppDesignSpacing.sm,
        AppDesignSpacing.md,
        AppDesignSpacing.md +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Add note', style: AppDesignTypography.headlineSm),
                    Text(widget.partyName, style: AppDesignTypography.bodySm),
                  ],
                ),
              ),
              AppIconCircleButton(
                icon: AppIcons.close,
                semanticLabel: KhataUiText.close,
                onPressed: () => Navigator.of(context).pop(false),
              ),
            ],
          ),
          const SizedBox(height: AppDesignSpacing.md),
          AppTextField(
            label: 'Note',
            hint: 'e.g. Will settle after Eid',
            controller: _noteCtrl,
            errorText: _error,
          ),
          const SizedBox(height: AppDesignSpacing.md),
          AppButton(
            label: 'Save note',
            loading: _saving,
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
    );
  }
}

/// M3-S2 Reversal bottom sheet with required reason.
class MobileReverseSheet extends StatefulWidget {
  const MobileReverseSheet({
    super.key,
    required this.title,
    required this.explain,
    required this.onConfirm,
  });

  final String title;
  final String explain;
  final Future<String?> Function(String reason) onConfirm;

  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String explain,
    required Future<String?> Function(String reason) onConfirm,
  }) async {
    final res = await showAppBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MobileReverseSheet(
        title: title,
        explain: explain,
        onConfirm: onConfirm,
      ),
    );
    return res ?? false;
  }

  @override
  State<MobileReverseSheet> createState() => _MobileReverseSheetState();
}

class _MobileReverseSheetState extends State<MobileReverseSheet> {
  final _reasonCtrl = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final reason = _reasonCtrl.text.trim();
    if (reason.isEmpty) {
      setState(() => _error = KhataText.reasonRequired);
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    final err = await widget.onConfirm(reason);
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _submitting = false;
        _error = err;
      });
      return;
    }
    if (sl.isRegistered<HapticsService>()) {
      await sl<HapticsService>().light();
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppDesignSpacing.md,
        AppDesignSpacing.sm,
        AppDesignSpacing.md,
        AppDesignSpacing.md +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(widget.title, style: AppDesignTypography.headlineSm),
              ),
              AppIconCircleButton(
                icon: AppIcons.close,
                semanticLabel: KhataUiText.close,
                onPressed: () => Navigator.of(context).pop(false),
              ),
            ],
          ),
          const SizedBox(height: AppDesignSpacing.xs),
          Text(widget.explain, style: AppDesignTypography.bodySm),
          const SizedBox(height: AppDesignSpacing.md),
          AppTextField(
            label: KhataText.reasonLabel,
            hint: 'e.g. Wrong amount entered',
            controller: _reasonCtrl,
            errorText: _error,
          ),
          const SizedBox(height: AppDesignSpacing.md),
          AppButton(
            label: widget.title,
            variant: AppButtonVariant.destructive,
            loading: _submitting,
            onPressed: _submitting ? null : _submit,
          ),
        ],
      ),
    );
  }
}

/// M3-S2 Opening Balance bottom sheet for an existing party.
class MobileOpeningBalanceSheet extends StatefulWidget {
  const MobileOpeningBalanceSheet({
    super.key,
    required this.repository,
    required this.partyType,
    required this.partyId,
    required this.partyName,
    this.branchId,
  });

  final KhataRepository repository;
  final PartyType partyType;
  final String partyId;
  final String partyName;
  final String? branchId;

  static Future<bool> show(
    BuildContext context, {
    required KhataRepository repository,
    required PartyType partyType,
    required String partyId,
    required String partyName,
    String? branchId,
  }) async {
    final res = await showAppBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MobileOpeningBalanceSheet(
        repository: repository,
        partyType: partyType,
        partyId: partyId,
        partyName: partyName,
        branchId: branchId,
      ),
    );
    return res ?? false;
  }

  @override
  State<MobileOpeningBalanceSheet> createState() =>
      _MobileOpeningBalanceSheetState();
}

class _MobileOpeningBalanceSheetState extends State<MobileOpeningBalanceSheet> {
  late OpeningBalanceDraft _draft;
  final _amountCtrl = TextEditingController();
  bool _saving = false;
  String? _error;
  String? _key;

  @override
  void initState() {
    super.initState();
    _draft = OpeningBalanceDraft.empty(widget.partyType, DateTime.now());
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _draft.date,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (picked != null && mounted) {
      setState(() => _draft = _draft.copyWith(date: picked));
    }
  }

  Future<void> _save() async {
    final updated = _draft.copyWith(amountText: _amountCtrl.text);
    if (updated.amount == null) {
      setState(() => _error = EntryText.amountInvalid);
      return;
    }
    if (!widget.repository.isOnline) {
      setState(() => _error = EntryText.openingNeedsInternet);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    _key ??= UuidUtils.v4();
    final res = await widget.repository.openingBalance(
      widget.partyType,
      widget.partyId,
      updated.toJson(branchId: widget.branchId),
      idempotencyKey: _key,
    );
    if (!mounted) return;
    await res.fold(
      (f) async {
        if (f is! NetworkFailure && (f.code != null || f is! ServerFailure)) {
          _key = null;
        }
        setState(() {
          _saving = false;
          _error = f is NetworkFailure
              ? EntryText.openingNeedsInternet
              : EntryText.forCode(f.code) ?? f.message;
        });
      },
      (_) async {
        _key = null;
        if (sl.isRegistered<HapticsService>()) {
          await sl<HapticsService>().light();
        }
        if (mounted) Navigator.of(context).pop(true);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppDesignSpacing.md,
        AppDesignSpacing.sm,
        AppDesignSpacing.md,
        AppDesignSpacing.md +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        EntryText.openingTitle,
                        style: AppDesignTypography.headlineSm,
                      ),
                      Text(widget.partyName, style: AppDesignTypography.bodySm),
                    ],
                  ),
                ),
                AppIconCircleButton(
                  icon: AppIcons.close,
                  semanticLabel: KhataUiText.close,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            Wrap(
              spacing: AppDesignSpacing.xs,
              runSpacing: AppDesignSpacing.xs,
              children: [
                for (final dir in OpeningDirection.values)
                  AppCategoryChip(
                    label: EntryText.directionLabel(dir),
                    selected: _draft.direction == dir,
                    onTap: () => setState(
                      () => _draft = _draft.copyWith(direction: dir),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.md),
            AppTextField(
              label: '${EntryText.amount} (PKR)',
              hint: '0',
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            AppCard(
              onTap: _pickDate,
              padding: const EdgeInsets.all(AppDesignSpacing.md12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(EntryText.asOf, style: AppDesignTypography.labelMd),
                  Text(
                    KhataFormat.fullDay(_draft.date),
                    style: AppDesignTypography.labelLg.tnum,
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppDesignSpacing.sm),
              AppCard(
                backgroundColor: AppDesignColors.udhaarTint,
                borderColor: AppDesignColors.udhaar,
                padding: const EdgeInsets.all(AppDesignSpacing.md12),
                child: Text(
                  _error!,
                  style: AppDesignTypography.bodySm.copyWith(
                    color: AppDesignColors.udhaar,
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppDesignSpacing.md),
            AppButton(
              label: EntryText.saveOpening,
              loading: _saving,
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}

/// M3-S2 Manual Entry bottom sheet: udhaar (no sale), goods on credit, or
/// adjustment, with online-only handling and owner credit-limit override.
class MobileManualEntrySheet extends StatefulWidget {
  const MobileManualEntrySheet({
    super.key,
    required this.repository,
    required this.partyType,
    required this.partyId,
    required this.partyName,
    required this.kind,
    this.branchId,
    this.canOverrideCredit = false,
  });

  final KhataRepository repository;
  final PartyType partyType;
  final String partyId;
  final String partyName;
  final ManualKind kind;
  final String? branchId;
  final bool canOverrideCredit;

  static Future<bool> show(
    BuildContext context, {
    required KhataRepository repository,
    required PartyType partyType,
    required String partyId,
    required String partyName,
    required ManualKind kind,
    String? branchId,
    bool canOverrideCredit = false,
  }) async {
    final res = await showAppBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MobileManualEntrySheet(
        repository: repository,
        partyType: partyType,
        partyId: partyId,
        partyName: partyName,
        kind: kind,
        branchId: branchId,
        canOverrideCredit: canOverrideCredit,
      ),
    );
    return res ?? false;
  }

  @override
  State<MobileManualEntrySheet> createState() => _MobileManualEntrySheetState();
}

class _MobileManualEntrySheetState extends State<MobileManualEntrySheet> {
  late ManualKind _kind;
  late DateTime _date;
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  bool _saving = false;
  String? _error;
  bool _creditLimitHit = false;
  String? _key;

  @override
  void initState() {
    super.initState();
    _kind = widget.kind;
    final now = DateTime.now();
    _date = DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit({bool overrideCredit = false}) async {
    final amount = KhataAmount.parse(_amountCtrl.text);
    if (amount == null) {
      setState(() => _error = EntryText.amountRequired);
      return;
    }
    final note = _noteCtrl.text.trim();
    if (note.isEmpty) {
      setState(() => _error = EntryText.noteRequired);
      return;
    }
    if (!widget.repository.isOnline) {
      setState(() => _error = EntryText.offline);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
      if (!overrideCredit) _creditLimitHit = false;
    });

    final body = <String, dynamic>{
      'kind': _kind.apiValue,
      'amount': amount,
      'note': note,
      'entry_date': khataIsoDay(_date),
      if (widget.branchId != null) 'branch_id': widget.branchId,
      if (overrideCredit) 'override_credit_limit': true,
    };
    _key ??= UuidUtils.v4();
    final res = await widget.repository.manualEntry(
      widget.partyType,
      widget.partyId,
      body,
      idempotencyKey: _key,
    );
    if (!mounted) return;
    await res.fold(
      (f) async {
        final isCredit = f.code == KhataText.creditLimitCode;
        if (f is! NetworkFailure && (f.code != null || f is! ServerFailure)) {
          _key = null;
        }
        setState(() {
          _saving = false;
          _creditLimitHit = isCredit;
          _error = f is NetworkFailure
              ? EntryText.offline
              : EntryText.forCode(f.code) ??
                    KhataText.forCode(f.code) ??
                    f.message;
        });
      },
      (_) async {
        _key = null;
        if (sl.isRegistered<HapticsService>()) {
          await sl<HapticsService>().light();
        }
        if (mounted) Navigator.of(context).pop(true);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final parsed = Decimal.tryParse(_amountCtrl.text.trim());
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppDesignSpacing.md,
        AppDesignSpacing.sm,
        AppDesignSpacing.md,
        AppDesignSpacing.md +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        EntryText.title(_kind),
                        style: AppDesignTypography.headlineSm,
                      ),
                      Text(widget.partyName, style: AppDesignTypography.bodySm),
                    ],
                  ),
                ),
                AppIconCircleButton(
                  icon: AppIcons.close,
                  semanticLabel: KhataUiText.close,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.xs),
            Text(
              EntryText.help(widget.partyType, _kind),
              style: AppDesignTypography.bodySm,
            ),
            if (_kind.isAdjustment) ...[
              const SizedBox(height: AppDesignSpacing.sm),
              Wrap(
                spacing: AppDesignSpacing.xs,
                runSpacing: AppDesignSpacing.xs,
                children: [
                  AppCategoryChip(
                    label: EntryText.increase(widget.partyType),
                    selected: _kind == ManualKind.adjustmentIncrease,
                    onTap: () => setState(
                      () => _kind = ManualKind.adjustmentIncrease,
                    ),
                  ),
                  AppCategoryChip(
                    label: EntryText.decrease(widget.partyType),
                    selected: _kind == ManualKind.adjustmentDecrease,
                    onTap: () => setState(
                      () => _kind = ManualKind.adjustmentDecrease,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppDesignSpacing.md),
            AppTextField(
              label: '${EntryText.amount} (PKR)',
              hint: '0',
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            AppTextField(
              label: EntryText.note,
              hint: EntryText.noteHint,
              controller: _noteCtrl,
            ),
            if (_error != null) ...[
              const SizedBox(height: AppDesignSpacing.md),
              AppCard(
                backgroundColor: AppDesignColors.udhaarTint,
                borderColor: AppDesignColors.udhaar,
                padding: const EdgeInsets.all(AppDesignSpacing.md12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _error!,
                      style: AppDesignTypography.bodySm.copyWith(
                        color: AppDesignColors.udhaar,
                      ),
                    ),
                    if (_creditLimitHit && widget.canOverrideCredit) ...[
                      const SizedBox(height: AppDesignSpacing.sm),
                      AppButton(
                        label:
                            'Allow anyway (${parsed != null ? formatPKR(parsed, hideZeroDecimals: true) : ''})',
                        variant: AppButtonVariant.destructive,
                        loading: _saving,
                        onPressed: _saving
                            ? null
                            : () => _submit(overrideCredit: true),
                      ),
                    ] else if (_creditLimitHit) ...[
                      const SizedBox(height: AppDesignSpacing.xs),
                      Text(
                        EntryText.creditNoOverride,
                        style: AppDesignTypography.bodySm,
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppDesignSpacing.md),
            AppButton(
              label: EntryText.save,
              loading: _saving,
              onPressed: _saving ? null : () => _submit(),
            ),
          ],
        ),
      ),
    );
  }
}
