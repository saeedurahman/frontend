import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/platform/haptics_service.dart';
import 'package:frantend/features/khata/data/khata_repository.dart';
import 'package:frantend/features/khata/data/models/khata_p1_models.dart';
import 'package:frantend/features/khata/domain/khata_settings.dart';
import 'package:frantend/features/khata/domain/message_template.dart';
import 'package:frantend/features/khata/domain/text/khata_settings_text.dart';
import 'package:frantend/features/khata/domain/text/khata_ui_text.dart';
import 'package:frantend/features/khata/presentation/cubit/khata_messages_cubit.dart';
import 'package:frantend/features/khata/presentation/cubit/payment_details_cubit.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// M3-S3 Payment Details settings screen backed by [PaymentDetailsCubit].
class MobilePaymentDetailsPage extends StatefulWidget {
  const MobilePaymentDetailsPage({super.key, this.cubit});

  final PaymentDetailsCubit? cubit;

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const MobilePaymentDetailsPage(),
      ),
    );
  }

  @override
  State<MobilePaymentDetailsPage> createState() =>
      _MobilePaymentDetailsPageState();
}

class _MobilePaymentDetailsPageState extends State<MobilePaymentDetailsPage> {
  late final PaymentDetailsCubit _cubit;
  late final bool _ownsCubit;

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? PaymentDetailsCubit(sl<KhataRepository>());
    if (_cubit.state.loading && _cubit.state.items.isEmpty) {
      unawaited(_cubit.load());
    }
  }

  @override
  void dispose() {
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  Future<void> _openForm({int? editIndex, PaymentInstruction? initial}) async {
    final result = await showAppBottomSheet<PaymentInstruction>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _PaymentInstructionFormSheet(initial: initial),
    );
    if (result == null || !mounted) return;
    final err = editIndex == null
        ? await _cubit.add(result)
        : await _cubit.replace(editIndex, result);
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(err)));
    } else if (sl.isRegistered<HapticsService>()) {
      await sl<HapticsService>().light();
    }
  }

  Future<void> _confirmRemove(int index, PaymentInstruction item) async {
    final confirmed = await showAppConfirmDialog(
      context: context,
      title: KhataSettingsText.removeTitle(item.title),
      message: KhataSettingsText.removeMessage,
      confirmLabel: KhataSettingsText.remove,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    final err = await _cubit.remove(index);
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      body: SafeArea(
        child: BlocBuilder<PaymentDetailsCubit, PaymentDetailsState>(
          bloc: _cubit,
          builder: (context, state) {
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
                        semanticLabel: 'Back',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: AppDesignSpacing.xs),
                      Expanded(
                        child: Text(
                          KhataSettingsText.paymentsTitle,
                          style: AppDesignTypography.headlineSm,
                        ),
                      ),
                      if (!state.isFull && !state.loading && state.error == null)
                        AppIconCircleButton(
                          icon: AppIcons.plus,
                          semanticLabel: KhataSettingsText.add,
                          onPressed: () => _openForm(),
                        ),
                    ],
                  ),
                ),
                Expanded(child: _buildBody(context, state)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, PaymentDetailsState state) {
    if (state.loading) {
      return ListView(
        padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
        children: const [
          AppSkeletonBox(width: double.infinity, height: 84),
          SizedBox(height: AppDesignSpacing.sm),
          AppSkeletonBox(width: double.infinity, height: 84),
        ],
      );
    }
    if (state.error != null) {
      return Padding(
        padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
        child: AppErrorState(
          message: state.error!,
          onRetry: _cubit.load,
        ),
      );
    }
    if (state.items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
        child: AppEmptyState(
          illustration: AppIllustrations.emptyLedger,
          message:
              '${KhataSettingsText.emptyTitle}. ${KhataSettingsText.emptyMessage}',
          actionLabel: KhataSettingsText.add,
          onAction: () => _openForm(),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
      children: [
        Text(
          KhataSettingsText.paymentsSubtitle,
          style: AppDesignTypography.bodySm,
        ),
        const SizedBox(height: AppDesignSpacing.md12),
        for (var i = 0; i < state.items.length; i++) ...[
          _PaymentMethodCard(
            item: state.items[i],
            canMoveUp: i > 0,
            canMoveDown: i < state.items.length - 1,
            onMoveUp: () => _cubit.move(i, i - 1),
            onMoveDown: () => _cubit.move(i, i + 1),
            onEdit: () => _openForm(editIndex: i, initial: state.items[i]),
            onRemove: () => _confirmRemove(i, state.items[i]),
          ),
          const SizedBox(height: AppDesignSpacing.sm),
        ],
        if (!state.isFull) ...[
          const SizedBox(height: AppDesignSpacing.xs),
          AppButton(
            label: KhataSettingsText.add,
            leadingIcon: AppIcons.plus,
            variant: AppButtonVariant.secondary,
            onPressed: () => _openForm(),
          ),
        ] else
          Padding(
            padding: const EdgeInsets.only(top: AppDesignSpacing.xs),
            child: Text(
              KhataSettingsText.limit(KhataSettings.maxPaymentInstructions),
              style: AppDesignTypography.bodySm,
            ),
          ),
      ],
    );
  }
}

class _PaymentMethodCard extends StatelessWidget {
  const _PaymentMethodCard({
    required this.item,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onEdit,
    required this.onRemove,
  });

  final PaymentInstruction item;
  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onEdit,
      padding: const EdgeInsets.all(AppDesignSpacing.md12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppStatusPill(label: item.kind.label, tone: AppStatusTone.info),
              const Spacer(),
              if (canMoveUp)
                AppButton(
                  label: 'Up',
                  height: 32,
                  variant: AppButtonVariant.ghost,
                  onPressed: onMoveUp,
                ),
              if (canMoveDown)
                AppButton(
                  label: 'Down',
                  height: 32,
                  variant: AppButtonVariant.ghost,
                  onPressed: onMoveDown,
                ),
              AppIconCircleButton(
                icon: AppIcons.trash,
                semanticLabel: KhataSettingsText.remove,
                onPressed: onRemove,
              ),
            ],
          ),
          const SizedBox(height: AppDesignSpacing.xs),
          Text(item.title, style: AppDesignTypography.labelLg),
          if (item.accountNumber != null && item.accountNumber!.isNotEmpty)
            Text(item.accountNumber!, style: AppDesignTypography.bodySm.tnum),
          if (item.bankName != null && item.bankName!.isNotEmpty)
            Text(item.bankName!, style: AppDesignTypography.bodySm),
        ],
      ),
    );
  }
}

class _PaymentInstructionFormSheet extends StatefulWidget {
  const _PaymentInstructionFormSheet({this.initial});

  final PaymentInstruction? initial;

  @override
  State<_PaymentInstructionFormSheet> createState() =>
      _PaymentInstructionFormSheetState();
}

class _PaymentInstructionFormSheetState
    extends State<_PaymentInstructionFormSheet> {
  late PaymentKind _kind;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _numberCtrl;
  late final TextEditingController _bankCtrl;
  late final TextEditingController _noteCtrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    final i = widget.initial;
    _kind = i?.kind ?? PaymentKind.bank;
    _titleCtrl = TextEditingController(text: i?.title ?? '');
    _numberCtrl = TextEditingController(text: i?.accountNumber ?? '');
    _bankCtrl = TextEditingController(text: i?.bankName ?? '');
    _noteCtrl = TextEditingController(text: i?.note ?? '');
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _numberCtrl.dispose();
    _bankCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final title = _titleCtrl.text.trim();
    final number = _numberCtrl.text.trim();
    if (title.isEmpty) {
      setState(() => _error = KhataSettingsText.titleRequired);
      return;
    }
    if (_kind != PaymentKind.cheque && number.isEmpty) {
      setState(() => _error = KhataSettingsText.numberRequired);
      return;
    }
    Navigator.of(context).pop(
      PaymentInstruction(
        kind: _kind,
        title: title,
        accountNumber: number.isEmpty ? null : number,
        bankName: _bankCtrl.text.trim().isEmpty ? null : _bankCtrl.text.trim(),
        note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
      ),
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
                  child: Text(
                    widget.initial == null
                        ? KhataSettingsText.addTitle
                        : KhataSettingsText.editTitle,
                    style: AppDesignTypography.headlineSm,
                  ),
                ),
                AppIconCircleButton(
                  icon: AppIcons.close,
                  semanticLabel: KhataUiText.close,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            Wrap(
              spacing: AppDesignSpacing.xs,
              runSpacing: AppDesignSpacing.xs,
              children: [
                for (final k in PaymentKind.values)
                  AppCategoryChip(
                    label: k.label,
                    selected: _kind == k,
                    onTap: () => setState(() => _kind = k),
                  ),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.md),
            AppTextField(
              label: _kind == PaymentKind.cheque
                  ? KhataSettingsText.chequeTitle
                  : KhataSettingsText.accountTitle,
              controller: _titleCtrl,
            ),
            if (_kind != PaymentKind.cheque) ...[
              const SizedBox(height: AppDesignSpacing.sm),
              AppTextField(
                label: _kind == PaymentKind.bank
                    ? KhataSettingsText.accountNumber
                    : KhataSettingsText.mobileNumber,
                controller: _numberCtrl,
              ),
            ],
            if (_kind == PaymentKind.bank) ...[
              const SizedBox(height: AppDesignSpacing.sm),
              AppTextField(
                label: KhataSettingsText.bankName,
                controller: _bankCtrl,
              ),
            ],
            const SizedBox(height: AppDesignSpacing.sm),
            AppTextField(
              label: KhataSettingsText.note,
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
              label: KhataSettingsText.done,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}

/// M3-S3 Khata Messages template settings screen backed by [KhataMessagesCubit].
class MobileKhataMessagesPage extends StatefulWidget {
  const MobileKhataMessagesPage({super.key, this.cubit});

  final KhataMessagesCubit? cubit;

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const MobileKhataMessagesPage(),
      ),
    );
  }

  @override
  State<MobileKhataMessagesPage> createState() =>
      _MobileKhataMessagesPageState();
}

class _MobileKhataMessagesPageState extends State<MobileKhataMessagesPage> {
  late final KhataMessagesCubit _cubit;
  late final bool _ownsCubit;
  final _templateCtrl = TextEditingController();
  final _termsCtrl = TextEditingController();
  int _lastRevision = -1;
  TemplateKind? _lastTab;

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? KhataMessagesCubit(sl<KhataRepository>());
    if (_cubit.state.loading) {
      unawaited(_cubit.load());
    } else {
      _sync(_cubit.state);
    }
  }

  @override
  void dispose() {
    _templateCtrl.dispose();
    _termsCtrl.dispose();
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  void _sync(KhataMessagesState state) {
    if (state.revision != _lastRevision || state.tab != _lastTab) {
      _lastRevision = state.revision;
      _lastTab = state.tab;
      _templateCtrl.value = TextEditingValue(
        text: state.template,
        selection: TextSelection.collapsed(offset: state.template.length),
      );
    }
    if (_termsCtrl.text != state.terms) {
      _termsCtrl.text = state.terms;
    }
  }

  void _insertVariable(String name) {
    final token = '{$name}';
    final text = _templateCtrl.text;
    final sel = _templateCtrl.selection;
    final next = sel.isValid
        ? text.replaceRange(sel.start, sel.end, token)
        : '$text$token';
    _templateCtrl.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(
        offset: (sel.isValid ? sel.start : text.length) + token.length,
      ),
    );
    _cubit.editTemplate(next);
  }

  Future<void> _save() async {
    final err = await _cubit.save();
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    if (sl.isRegistered<HapticsService>()) {
      await sl<HapticsService>().light();
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text(KhataSettingsText.saved)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      body: SafeArea(
        child: BlocConsumer<KhataMessagesCubit, KhataMessagesState>(
          bloc: _cubit,
          listener: (_, state) => _sync(state),
          builder: (context, state) {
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
                        semanticLabel: 'Back',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: AppDesignSpacing.xs),
                      Expanded(
                        child: Text(
                          KhataSettingsText.messagesTitle,
                          style: AppDesignTypography.headlineSm,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(child: _buildBody(context, state)),
                if (!state.loading && state.error == null)
                  Container(
                    decoration: const BoxDecoration(
                      color: AppDesignColors.surfaceCard,
                      border: Border(
                        top: BorderSide(color: AppDesignColors.borderSubtle),
                      ),
                    ),
                    padding: const EdgeInsets.all(
                      AppDesignSpacing.screenHorizontal,
                    ),
                    child: AppButton(
                      label: KhataSettingsText.save,
                      loading: state.saving,
                      onPressed: state.dirty && state.isValid && !state.saving
                          ? _save
                          : null,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, KhataMessagesState state) {
    if (state.loading) {
      return ListView(
        padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
        children: const [
          AppSkeletonBox(width: double.infinity, height: 120),
          SizedBox(height: AppDesignSpacing.sm),
          AppSkeletonBox(width: double.infinity, height: 140),
        ],
      );
    }
    if (state.error != null) {
      return Padding(
        padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
        child: AppErrorState(message: state.error!, onRetry: _cubit.load),
      );
    }

    final problem = state.problem;
    return ListView(
      padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
      children: [
        Text(
          KhataSettingsText.messagesSubtitle,
          style: AppDesignTypography.bodySm,
        ),
        const SizedBox(height: AppDesignSpacing.sm),
        AppSegmentedTabs<TemplateKind>(
          selected: state.tab,
          onChanged: _cubit.setTab,
          items: const [
            AppSegmentedTabItem(
              value: TemplateKind.reminder,
              label: KhataSettingsText.reminderTab,
              icon: AppIcons.whatsapp,
            ),
            AppSegmentedTabItem(
              value: TemplateKind.statement,
              label: KhataSettingsText.statementTab,
              icon: AppIcons.share,
            ),
          ],
        ),
        const SizedBox(height: AppDesignSpacing.md12),
        TextField(
          controller: _templateCtrl,
          maxLines: 6,
          minLines: 4,
          onChanged: _cubit.editTemplate,
          style: AppDesignTypography.bodyMd,
          decoration: InputDecoration(
            labelText: KhataSettingsText.templateLabel,
            errorText: problem != null
                ? KhataSettingsText.problem(problem)
                : null,
            filled: true,
            fillColor: AppDesignColors.surfaceCard,
            border: OutlineInputBorder(
              borderRadius: AppDesignRadii.inputRadius,
              borderSide: const BorderSide(
                color: AppDesignColors.borderSubtle,
              ),
            ),
          ),
        ),
        const SizedBox(height: AppDesignSpacing.xs),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                KhataSettingsText.variablesHint,
                style: AppDesignTypography.bodySm,
              ),
            ),
            AppButton(
              label: KhataSettingsText.reset,
              height: 36,
              variant: AppButtonVariant.ghost,
              onPressed: _cubit.resetTemplate,
            ),
          ],
        ),
        const SizedBox(height: AppDesignSpacing.xs),
        Wrap(
          spacing: AppDesignSpacing.xs,
          runSpacing: AppDesignSpacing.xs,
          children: [
            for (final v in MessageTemplate.variables)
              AppQuickChip(
                label: KhataSettingsText.variable(v),
                onTap: () => _insertVariable(v),
              ),
          ],
        ),
        const SizedBox(height: AppDesignSpacing.md),
        AppCard(
          backgroundColor: AppDesignColors.primaryTint,
          borderColor: AppDesignColors.primary,
          padding: const EdgeInsets.all(AppDesignSpacing.md12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${KhataSettingsText.preview} · ${KhataSettingsText.previewHint}',
                style: AppDesignTypography.labelMd,
              ),
              const SizedBox(height: AppDesignSpacing.xs),
              Text(state.preview, style: AppDesignTypography.bodySm),
            ],
          ),
        ),
        const SizedBox(height: AppDesignSpacing.md),
        AppCard(
          onTap: () => _cubit.setShowItems(!state.showItems),
          padding: const EdgeInsets.all(AppDesignSpacing.md12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      KhataSettingsText.showItems,
                      style: AppDesignTypography.labelMd,
                    ),
                    Text(
                      KhataSettingsText.showItemsHint,
                      style: AppDesignTypography.bodySm,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppDesignSpacing.sm),
              AppIcon(
                state.showItems ? AppIcons.check : AppIcons.plus,
                size: 20,
                color: state.showItems
                    ? AppDesignColors.primary
                    : AppDesignColors.textSecondary,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppDesignSpacing.sm),
        AppTextField(
          label: KhataSettingsText.terms,
          hint: '0',
          controller: _termsCtrl,
          keyboardType: TextInputType.number,
          errorText:
              state.termsDays == null ? KhataSettingsText.termsInvalid : null,
          onChanged: _cubit.setTerms,
        ),
      ],
    );
  }
}
