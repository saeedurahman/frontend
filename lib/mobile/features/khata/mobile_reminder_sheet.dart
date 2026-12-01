import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/platform/haptics_service.dart';
import 'package:frantend/core/platform/url_launcher_service.dart';
import 'package:frantend/features/khata/data/khata_repository.dart';
import 'package:frantend/features/khata/domain/text/khata_ui_text.dart';
import 'package:frantend/features/khata/domain/text/reminder_text.dart';
import 'package:frantend/features/khata/presentation/cubit/khata_message_cubit.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// M3-S3 WhatsApp Reminder / Statement Message bottom sheet backed by
/// the shared [KhataMessageCubit].
class MobileReminderSheet extends StatefulWidget {
  const MobileReminderSheet({
    super.key,
    required this.request,
    this.cubit,
  });

  final MessageRequest request;
  final KhataMessageCubit? cubit;

  static Future<bool> show(
    BuildContext context, {
    required MessageRequest request,
    KhataMessageCubit? cubit,
  }) async {
    final res = await showAppBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MobileReminderSheet(request: request, cubit: cubit),
    );
    return res ?? false;
  }

  @override
  State<MobileReminderSheet> createState() => _MobileReminderSheetState();
}

class _MobileReminderSheetState extends State<MobileReminderSheet> {
  late final KhataMessageCubit _cubit;
  late final bool _ownsCubit;
  final _textCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  int _lastRevision = -1;

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit =
        widget.cubit ??
        KhataMessageCubit(
          repository: sl<KhataRepository>(),
          launcher: sl<UrlLauncherService>(),
          request: widget.request,
        );
    if (_cubit.state.stage == MessageStage.loading) {
      _cubit.load();
    } else {
      _syncFromState(_cubit.state);
    }
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    _phoneCtrl.dispose();
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  void _syncFromState(MessageState state) {
    if (state.revision != _lastRevision) {
      _lastRevision = state.revision;
      _textCtrl.value = TextEditingValue(
        text: state.text,
        selection: TextSelection.collapsed(offset: state.text.length),
      );
    }
    if (_phoneCtrl.text.isEmpty && state.phone.isNotEmpty) {
      _phoneCtrl.text = state.phone;
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.sizeOf(context).height * 0.88;
    return BlocConsumer<KhataMessageCubit, MessageState>(
      bloc: _cubit,
      listener: (context, state) {
        _syncFromState(state);
        if (state.stage == MessageStage.done) {
          if (sl.isRegistered<HapticsService>()) {
            sl<HapticsService>().light();
          }
          Navigator.of(context).pop(true);
        }
      },
      builder: (context, state) {
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxH),
          child: Padding(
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
                          Text(
                            widget.request.kind == MessageKind.statement
                                ? ReminderText.statementTitle
                                : ReminderText.reminderTitle,
                            style: AppDesignTypography.headlineSm,
                          ),
                          Text(
                            widget.request.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppDesignTypography.bodySm,
                          ),
                        ],
                      ),
                    ),
                    if (state.offline) ...[
                      const AppStatusPill(
                        label: KhataUiText.offlineShort,
                        tone: AppStatusTone.warning,
                      ),
                      const SizedBox(width: AppDesignSpacing.xs),
                    ],
                    AppIconCircleButton(
                      icon: AppIcons.close,
                      semanticLabel: KhataUiText.close,
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                  ],
                ),
                const SizedBox(height: AppDesignSpacing.sm),
                Flexible(child: _buildBody(context, state)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, MessageState state) {
    switch (state.stage) {
      case MessageStage.loading:
        return const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppSkeletonBox(width: double.infinity, height: 140),
            SizedBox(height: AppDesignSpacing.sm),
            AppSkeletonBox(width: double.infinity, height: 48),
          ],
        );
      case MessageStage.unavailable:
        return AppErrorState(
          message: state.error ?? ReminderText.needsInternetOnce,
          onRetry: _cubit.load,
        );
      case MessageStage.confirming:
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppCard(
              backgroundColor: AppDesignColors.primaryTint,
              borderColor: AppDesignColors.primary,
              padding: const EdgeInsets.all(AppDesignSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ReminderText.didYouSend,
                    style: AppDesignTypography.headlineSm,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    ReminderText.didYouSendBody,
                    style: AppDesignTypography.bodySm,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDesignSpacing.md),
            AppButton(
              label: ReminderText.yesSent,
              loading: state.busy,
              onPressed: state.busy ? null : _cubit.confirmSent,
            ),
            const SizedBox(height: AppDesignSpacing.xs),
            AppButton(
              label: ReminderText.notYet,
              variant: AppButtonVariant.secondary,
              onPressed: state.busy ? null : _cubit.notSent,
            ),
          ],
        );
      case MessageStage.done:
      case MessageStage.editing:
        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.phoneNeeded) ...[
                AppTextField(
                  label: ReminderText.phoneMissing,
                  hint: '03001234567',
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  errorText: state.phoneProblem,
                  onChanged: _cubit.editPhone,
                ),
                const SizedBox(height: AppDesignSpacing.xs),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: AppButton(
                    label: ReminderText.savePhone,
                    height: 40,
                    variant: AppButtonVariant.secondary,
                    loading: state.busy,
                    onPressed: state.busy ? null : _cubit.savePhone,
                  ),
                ),
                const SizedBox(height: AppDesignSpacing.sm),
              ],
              if (widget.request.kind == MessageKind.statement) ...[
                AppCard(
                  onTap: state.linkBusy
                      ? null
                      : () => _cubit.setIncludeLink(!state.includeLink),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDesignSpacing.md12,
                    vertical: AppDesignSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          ReminderText.includeLink,
                          style: AppDesignTypography.labelMd,
                        ),
                      ),
                      if (state.linkBusy)
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else
                        AppIcon(
                          state.includeLink ? AppIcons.check : AppIcons.plus,
                          size: 18,
                          color: state.includeLink
                              ? AppDesignColors.primary
                              : AppDesignColors.textSecondary,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppDesignSpacing.sm),
              ],
              TextField(
                controller: _textCtrl,
                maxLines: 6,
                minLines: 4,
                onChanged: _cubit.editText,
                style: AppDesignTypography.bodyMd,
                decoration: InputDecoration(
                  labelText: 'Message',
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
              if (state.edited) ...[
                const SizedBox(height: AppDesignSpacing.xs),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: AppButton(
                    label: ReminderText.resetText,
                    height: 36,
                    variant: AppButtonVariant.ghost,
                    onPressed: _cubit.resetText,
                  ),
                ),
              ],
              if (state.notice != null) ...[
                const SizedBox(height: AppDesignSpacing.sm),
                AppCard(
                  backgroundColor: AppDesignColors.infoTint,
                  borderColor: AppDesignColors.info,
                  padding: const EdgeInsets.all(AppDesignSpacing.md12),
                  child: Text(state.notice!, style: AppDesignTypography.bodySm),
                ),
              ],
              if (state.error != null) ...[
                const SizedBox(height: AppDesignSpacing.sm),
                AppCard(
                  backgroundColor: AppDesignColors.udhaarTint,
                  borderColor: AppDesignColors.udhaar,
                  padding: const EdgeInsets.all(AppDesignSpacing.md12),
                  child: Text(
                    state.error!,
                    style: AppDesignTypography.bodySm.copyWith(
                      color: AppDesignColors.udhaar,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppDesignSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: ReminderText.copyText,
                      variant: AppButtonVariant.secondary,
                      onPressed: () async {
                        await _cubit.copyText();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            const SnackBar(
                              content: Text(ReminderText.textCopied),
                            ),
                          );
                      },
                    ),
                  ),
                  const SizedBox(width: AppDesignSpacing.sm),
                  Expanded(
                    flex: 2,
                    child: AppButton(
                      label: ReminderText.openWhatsApp,
                      leadingIcon: AppIcons.whatsapp,
                      loading: state.busy,
                      onPressed: state.busy ? null : _cubit.openWhatsApp,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
    }
  }
}
