import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/user_error_message.dart';
import 'package:frantend/core/utils/decimal_utils.dart';
import 'package:frantend/features/inventory/data/models/stock_model.dart';
import 'package:frantend/features/inventory/domain/usecases/inventory_usecases.dart';
import 'package:frantend/features/inventory/presentation/cubit/inventory_stock_state.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// M5-S3 Stock Adjustment bottom sheet backed by [CreateStockAdjustmentUseCase].
class MobileStockAdjustmentSheet extends StatefulWidget {
  const MobileStockAdjustmentSheet({
    super.key,
    required this.row,
    this.createAdjustment,
    this.branchIdOverride,
  });

  final StockDisplayRow row;
  final CreateStockAdjustmentUseCase? createAdjustment;
  final String? branchIdOverride;

  static Future<bool?> show(
    BuildContext context, {
    required StockDisplayRow row,
    CreateStockAdjustmentUseCase? createAdjustment,
    String? branchIdOverride,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppDesignColors.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppDesignRadii.sheet),
        ),
      ),
      builder: (_) => MobileStockAdjustmentSheet(
        row: row,
        createAdjustment: createAdjustment,
        branchIdOverride: branchIdOverride,
      ),
    );
  }

  @override
  State<MobileStockAdjustmentSheet> createState() =>
      _MobileStockAdjustmentSheetState();
}

class _MobileStockAdjustmentSheetState
    extends State<MobileStockAdjustmentSheet> {
  final _qtyCtrl = TextEditingController();
  final _costCtrl = TextEditingController(text: '0');
  final _notesCtrl = TextEditingController();

  bool _isAdd = true;
  String _reason = AdjustmentReasons.countCorrection;
  bool _saving = false;
  String? _error;

  static const _reasons = <(String, String)>[
    (AdjustmentReasons.countCorrection, 'Count correction'),
    (AdjustmentReasons.damage, 'Damage'),
    (AdjustmentReasons.theft, 'Theft'),
    (AdjustmentReasons.expiry, 'Expiry'),
    (AdjustmentReasons.other, 'Other'),
  ];

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _costCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final qty = double.tryParse(_qtyCtrl.text.trim());
    if (qty == null || qty <= 0) {
      setState(() => _error = 'Enter a quantity greater than 0.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final branchId = widget.branchIdOverride ?? widget.row.balance.branchId;
    if (branchId.isEmpty) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Branch not found. Please select a branch.';
        });
      }
      return;
    }

    final delta = _isAdd ? qty : -qty;
    final costText = _costCtrl.text.trim();
    final params = CreateStockAdjustmentParams(
      branchId: branchId,
      reason: _reason,
      notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      lines: [
        CreateStockAdjustmentLineParams(
          productId: widget.row.product.id,
          variationId: widget.row.balance.variationId,
          qtyDelta: DecimalUtils.parse(delta.toString()),
          costPerUnit: DecimalUtils.parse(costText.isEmpty ? '0' : costText),
        ),
      ],
    );

    final useCase =
        widget.createAdjustment ?? sl<CreateStockAdjustmentUseCase>();
    final result = await useCase(params);
    if (!mounted) return;

    result.fold(
      (failure) => setState(() {
        _saving = false;
        _error = UserErrorMessage.from(failure);
      }),
      (_) => Navigator.of(context).pop(true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final title = widget.row.variationName == null
        ? widget.row.product.name
        : '${widget.row.product.name} · ${widget.row.variationName}';

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppDesignSpacing.screenHorizontal,
        AppDesignSpacing.md,
        AppDesignSpacing.screenHorizontal,
        AppDesignSpacing.lg + bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppDesignColors.borderSubtle,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppDesignSpacing.md),
            Text('Adjust stock', style: AppDesignTypography.headlineSm),
            const SizedBox(height: 2),
            Text(
              '$title · Current: ${widget.row.balance.currentQty} ${widget.row.unitName ?? ''}',
              style: AppDesignTypography.bodySm,
            ),
            const SizedBox(height: AppDesignSpacing.md),
            AppSegmentedTabs<bool>(
              selected: _isAdd,
              onChanged: (v) => setState(() => _isAdd = v),
              items: const [
                AppSegmentedTabItem(
                  value: true,
                  label: 'Add stock (+)',
                  icon: AppIcons.plus,
                ),
                AppSegmentedTabItem(
                  value: false,
                  label: 'Remove (-)',
                  icon: AppIcons.minus,
                ),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.md),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _qtyCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Quantity',
                      hintText: 'e.g. 5',
                    ),
                  ),
                ),
                const SizedBox(width: AppDesignSpacing.sm),
                Expanded(
                  child: TextField(
                    controller: _costCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Cost / unit (Rs.)',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.md),
            Text('Reason', style: AppDesignTypography.labelMd),
            const SizedBox(height: AppDesignSpacing.xs),
            Wrap(
              spacing: AppDesignSpacing.xs,
              runSpacing: AppDesignSpacing.xs,
              children: [
                for (final (key, label) in _reasons)
                  AppCategoryChip(
                    label: label,
                    selected: _reason == key,
                    onTap: () => setState(() => _reason = key),
                  ),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.md),
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Notes (optional)',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppDesignSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppDesignSpacing.sm),
                decoration: BoxDecoration(
                  color: AppDesignColors.udhaarTint,
                  borderRadius: BorderRadius.circular(AppDesignRadii.input),
                ),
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
              label: _saving ? 'Saving…' : 'Save adjustment',
              variant: _isAdd ? AppButtonVariant.jama : AppButtonVariant.udhaar,
              loading: _saving,
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}
