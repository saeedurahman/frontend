import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/features/cash_register/domain/shift_text.dart';
import 'package:frantend/mobile/features/cash_register/mobile_cash_register_cubit.dart';
import 'package:frantend/mobile/features/cash_register/mobile_shift_widgets.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Header, scrolling fields and a button that stays above the keyboard.
class _SheetFrame extends StatelessWidget {
  const _SheetFrame({
    required this.title,
    required this.children,
    required this.button,
    this.error,
  });

  final String title;
  final List<Widget> children;
  final Widget button;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: AppDesignTypography.headlineSm),
          const SizedBox(height: AppDesignSpacing.md12),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: AppDesignSpacing.sm),
            Text(
              error!,
              style: AppDesignTypography.bodySm.copyWith(
                color: AppDesignColors.udhaar,
              ),
            ),
          ],
          const SizedBox(height: AppDesignSpacing.md12),
          button,
        ],
      ),
    );
  }
}

/// Open a shift with the cash already in the drawer.
class MobileOpenShiftSheet extends StatefulWidget {
  const MobileOpenShiftSheet({super.key, required this.cubit});

  final MobileCashRegisterCubit cubit;

  /// True when a shift is open afterwards; [adopted] shifts say so first.
  static Future<bool?> show(
    BuildContext context,
    MobileCashRegisterCubit cubit,
  ) =>
      showAppBottomSheet<bool>(
        context: context,
        builder: (_) => MobileOpenShiftSheet(cubit: cubit),
      );

  @override
  State<MobileOpenShiftSheet> createState() => _MobileOpenShiftSheetState();
}

class _MobileOpenShiftSheetState extends State<MobileOpenShiftSheet> {
  final _float = TextEditingController();
  final _note = TextEditingController();
  late final _registers =
      widget.cubit.state.registers.where((r) => r.isActive).toList();
  late String? _registerId = _registers.isEmpty ? null : _registers.first.id;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _float.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.cubit.openShift(
      registerId: _registerId,
      openingFloat: ShiftAmountField.read(_float) ?? Decimal.zero,
      notes: _note.text,
    );
    if (!mounted) return;
    if (result.error != null) {
      setState(() {
        _busy = false;
        _error = result.error;
      });
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop(true);
    messenger.showSnackBar(SnackBar(
      content: Text(result.adopted ? ShiftText.alreadyOpen : ShiftText.opened),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return _SheetFrame(
      title: ShiftText.openShift,
      error: _error,
      button: AppButton(
        key: const Key('open-shift-submit'),
        label: ShiftText.openShift,
        expand: true,
        loading: _busy,
        onPressed: _submit,
      ),
      children: [
        if (_registers.length > 1) ...[
          Wrap(
            spacing: AppDesignSpacing.sm,
            runSpacing: AppDesignSpacing.sm,
            children: [
              for (final r in _registers)
                AppCategoryChip(
                  label: r.name,
                  selected: r.id == _registerId,
                  onTap: () => setState(() => _registerId = r.id),
                ),
            ],
          ),
          const SizedBox(height: AppDesignSpacing.md12),
        ],
        ShiftAmountField(
          key: const Key('open-shift-float'),
          label: ShiftText.openingFloat,
          help: ShiftText.openingFloatHelp,
          controller: _float,
          autofocus: true,
        ),
        const SizedBox(height: AppDesignSpacing.md12),
        AppTextField(label: ShiftText.note, controller: _note),
      ],
    );
  }
}

/// Cash put into or taken out of the drawer, with the reason.
class MobileCashMovementSheet extends StatefulWidget {
  const MobileCashMovementSheet({
    super.key,
    required this.cubit,
    required this.cashIn,
  });

  final MobileCashRegisterCubit cubit;
  final bool cashIn;

  static Future<bool?> show(
    BuildContext context,
    MobileCashRegisterCubit cubit, {
    required bool cashIn,
  }) =>
      showAppBottomSheet<bool>(
        context: context,
        builder: (_) => MobileCashMovementSheet(cubit: cubit, cashIn: cashIn),
      );

  @override
  State<MobileCashMovementSheet> createState() =>
      _MobileCashMovementSheetState();
}

class _MobileCashMovementSheetState extends State<MobileCashMovementSheet> {
  final _amount = TextEditingController();
  final _reason = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.cubit.addMovement(
      cashIn: widget.cashIn,
      amount: ShiftAmountField.read(_amount) ?? Decimal.zero,
      reason: _reason.text,
    );
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _busy = false;
        _error = error;
      });
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop(true);
    messenger.showSnackBar(
      const SnackBar(content: Text(ShiftText.movementSaved)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.cashIn ? ShiftText.cashIn : ShiftText.cashOut;
    return _SheetFrame(
      title: title,
      error: _error,
      button: AppButton(
        key: const Key('cash-movement-submit'),
        label: 'Save ${title.toLowerCase()}',
        expand: true,
        loading: _busy,
        onPressed: _submit,
      ),
      children: [
        ShiftAmountField(
          key: const Key('cash-movement-amount'),
          label: ShiftText.amount,
          controller: _amount,
          autofocus: true,
        ),
        const SizedBox(height: AppDesignSpacing.md12),
        AppTextField(
          key: const Key('cash-movement-reason'),
          label: ShiftText.reason,
          controller: _reason,
        ),
        const SizedBox(height: AppDesignSpacing.sm),
        Wrap(
          spacing: AppDesignSpacing.sm,
          runSpacing: AppDesignSpacing.sm,
          children: [
            for (final reason in widget.cashIn
                ? ShiftText.cashInReasons
                : ShiftText.cashOutReasons)
              AppQuickChip(
                label: reason,
                onTap: () => setState(() => _reason.text = reason),
              ),
          ],
        ),
      ],
    );
  }
}
