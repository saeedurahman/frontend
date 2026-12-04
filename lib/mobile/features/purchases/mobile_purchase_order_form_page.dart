import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/connectivity/connectivity_probe.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/purchases/presentation/cubit/purchase_order_form_cubit.dart';
import 'package:frantend/features/purchases/presentation/cubit/purchase_order_form_state.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:intl/intl.dart';

/// M5-S3 Create Purchase Order screen backed by [PurchaseOrderFormCubit].
class MobilePurchaseOrderFormPage extends StatefulWidget {
  const MobilePurchaseOrderFormPage({
    super.key,
    this.cubit,
    this.connectivityProbe,
  });

  final PurchaseOrderFormCubit? cubit;
  final ConnectivityProbe? connectivityProbe;

  static Future<bool?> open(BuildContext context) {
    return Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const MobilePurchaseOrderFormPage(),
      ),
    );
  }

  @override
  State<MobilePurchaseOrderFormPage> createState() =>
      _MobilePurchaseOrderFormPageState();
}

class _MobilePurchaseOrderFormPageState
    extends State<MobilePurchaseOrderFormPage> {
  late final PurchaseOrderFormCubit _cubit =
      widget.cubit ?? sl<PurchaseOrderFormCubit>();
  late final ConnectivityProbe? _probe = widget.connectivityProbe ??
      (sl.isRegistered<ConnectivityProbe>() ? sl<ConnectivityProbe>() : null);
  StreamSubscription<ReachabilityStatus>? _connSub;
  bool _offline = false;

  final _notesCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _offline = _probe?.current == ReachabilityStatus.offline;
    _connSub = _probe?.status.listen((s) {
      if (mounted) setState(() => _offline = s == ReachabilityStatus.offline);
    });
    if (widget.cubit == null || _cubit.state.lines.isEmpty) {
      unawaited(_cubit.init());
    }
  }

  @override
  void dispose() {
    unawaited(_connSub?.cancel() ?? Future<void>.value());
    _notesCtrl.dispose();
    if (widget.cubit == null) unawaited(_cubit.close());
    super.dispose();
  }

  Future<void> _pickExpectedDate(DateTime? current) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? now.add(const Duration(days: 3)),
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null) _cubit.updateExpectedAt(picked);
  }

  Future<void> _submit({required bool asOrdered}) async {
    final err = asOrdered
        ? await _cubit.submitAndOrder()
        : await _cubit.submitDraft();
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      appBar: AppBar(
        backgroundColor: AppDesignColors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const AppIcon(AppIcons.back, size: 22),
        ),
        title: const Text('New purchase order'),
      ),
      body: BlocBuilder<PurchaseOrderFormCubit, PurchaseOrderFormState>(
        bloc: _cubit,
        builder: (context, state) {
          if (state.isLoading) {
            return const Padding(
              padding: EdgeInsets.all(AppDesignSpacing.screenHorizontal),
              child: AppProductGridSkeleton(itemCount: 5),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
            children: [
              if (_offline) ...[
                Container(
                  padding: const EdgeInsets.all(AppDesignSpacing.md12),
                  decoration: BoxDecoration(
                    color: AppDesignColors.warningTint,
                    borderRadius: BorderRadius.circular(AppDesignRadii.input),
                    border: Border.all(color: AppDesignColors.warningBorder),
                  ),
                  child: Text(
                    'Offline · Creating purchase orders needs internet. Your draft stays ready.',
                    style: AppDesignTypography.bodySm,
                  ),
                ),
                const SizedBox(height: AppDesignSpacing.sm),
              ],
              if (state.errors['_general'] != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppDesignSpacing.md12),
                  decoration: BoxDecoration(
                    color: AppDesignColors.udhaarTint,
                    borderRadius: BorderRadius.circular(AppDesignRadii.input),
                  ),
                  child: Text(
                    state.errors['_general']!,
                    style: AppDesignTypography.bodySm.copyWith(
                      color: AppDesignColors.udhaar,
                    ),
                  ),
                ),
                const SizedBox(height: AppDesignSpacing.sm),
              ],
              DropdownButtonFormField<String?>(
                initialValue: state.supplierId,
                decoration: InputDecoration(
                  labelText: 'Supplier *',
                  errorText: state.errors['supplier'],
                ),
                items: [
                  for (final s in state.suppliers)
                    DropdownMenuItem<String?>(
                      value: s.id,
                      child: Text(s.name),
                    ),
                ],
                onChanged: _cubit.updateSupplierId,
              ),
              const SizedBox(height: AppDesignSpacing.sm),
              InkWell(
                onTap: () => _pickExpectedDate(state.expectedAt),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Expected delivery date (optional)',
                  ),
                  child: Text(
                    state.expectedAt == null
                        ? 'Select date'
                        : DateFormat('dd MMM yyyy').format(state.expectedAt!),
                  ),
                ),
              ),
              const SizedBox(height: AppDesignSpacing.sm),
              TextField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Notes (optional)'),
                onChanged: _cubit.updateNotes,
              ),
              const SizedBox(height: AppDesignSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Line items (${state.lines.length})',
                      style: AppDesignTypography.titleMd,
                    ),
                  ),
                  AppCategoryChip(
                    label: '+ Add item',
                    selected: true,
                    onTap: _cubit.addLine,
                  ),
                ],
              ),
              if (state.errors['lines'] != null) ...[
                const SizedBox(height: 4),
                Text(
                  state.errors['lines']!,
                  style: AppDesignTypography.bodySm.copyWith(
                    color: AppDesignColors.udhaar,
                  ),
                ),
              ],
              const SizedBox(height: AppDesignSpacing.sm),
              for (var i = 0; i < state.lines.length; i++) ...[
                _PoLineCard(
                  index: i,
                  line: state.lines[i],
                  products: state.products,
                  errorText: state.errors['line_$i'],
                  canRemove: state.lines.length > 1,
                  onSelectProduct: (id) {
                    if (id != null) unawaited(_cubit.selectProduct(i, id));
                  },
                  onSelectVariation: (vid) => _cubit.selectVariation(i, vid),
                  onChanged: (updated) => _cubit.updateLine(i, updated),
                  onRemove: () => _cubit.removeLine(i),
                ),
                const SizedBox(height: AppDesignSpacing.sm),
              ],
              Container(
                padding: const EdgeInsets.all(AppDesignSpacing.md),
                decoration: BoxDecoration(
                  color: AppDesignColors.surfaceCard,
                  borderRadius: BorderRadius.circular(AppDesignRadii.card),
                  border: Border.all(color: AppDesignColors.borderSubtle),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Subtotal', style: AppDesignTypography.bodySm),
                        Text(
                          formatPKR(state.subtotal),
                          style: AppDesignTypography.bodyMd.tnum,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Tax', style: AppDesignTypography.bodySm),
                        Text(
                          formatPKR(state.taxTotal),
                          style: AppDesignTypography.bodyMd.tnum,
                        ),
                      ],
                    ),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Grand total', style: AppDesignTypography.titleMd),
                        Text(
                          formatPKR(state.grandTotal),
                          style: AppDesignTypography.headlineSm.tnum,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppDesignSpacing.md),
              AppButton(
                label: state.isSubmitting ? 'Submitting…' : 'Save & Order',
                loading: state.isSubmitting,
                onPressed: state.isSubmitting || _offline
                    ? null
                    : () => _submit(asOrdered: true),
              ),
              const SizedBox(height: AppDesignSpacing.sm),
              AppButton(
                label: 'Save as draft',
                variant: AppButtonVariant.secondary,
                onPressed: state.isSubmitting || _offline
                    ? null
                    : () => _submit(asOrdered: false),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PoLineCard extends StatelessWidget {
  const _PoLineCard({
    required this.index,
    required this.line,
    required this.products,
    required this.errorText,
    required this.canRemove,
    required this.onSelectProduct,
    required this.onSelectVariation,
    required this.onChanged,
    required this.onRemove,
  });

  final int index;
  final PurchaseLineFormItem line;
  final List<dynamic> products;
  final String? errorText;
  final bool canRemove;
  final ValueChanged<String?> onSelectProduct;
  final ValueChanged<String?> onSelectVariation;
  final ValueChanged<PurchaseLineFormItem> onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppDesignSpacing.md12),
      decoration: BoxDecoration(
        color: AppDesignColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppDesignRadii.card),
        border: Border.all(
          color: errorText != null
              ? AppDesignColors.udhaar
              : AppDesignColors.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Item ${index + 1}',
                  style: AppDesignTypography.labelMd,
                ),
              ),
              if (canRemove)
                IconButton(
                  tooltip: 'Remove line',
                  onPressed: onRemove,
                  icon: const AppIcon(
                    AppIcons.trash,
                    size: 18,
                    color: AppDesignColors.udhaar,
                  ),
                ),
            ],
          ),
          DropdownButtonFormField<String?>(
            initialValue: line.productId,
            decoration: const InputDecoration(labelText: 'Product *'),
            items: [
              for (final p in products)
                DropdownMenuItem<String?>(
                  value: p.id as String,
                  child: Text(p.name as String),
                ),
            ],
            onChanged: onSelectProduct,
          ),
          if (line.variations.isNotEmpty) ...[
            const SizedBox(height: AppDesignSpacing.xs),
            DropdownButtonFormField<String?>(
              initialValue: line.variationId,
              decoration: const InputDecoration(labelText: 'Variation'),
              items: [
                for (final v in line.variations)
                  DropdownMenuItem<String?>(
                    value: v.id,
                    child: Text(v.name),
                  ),
              ],
              onChanged: onSelectVariation,
            ),
          ],
          const SizedBox(height: AppDesignSpacing.xs),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  key: ValueKey('qty-$index-${line.productId}'),
                  initialValue: line.orderedQty,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Qty *'),
                  onChanged: (v) => onChanged(line.copyWith(orderedQty: v)),
                ),
              ),
              const SizedBox(width: AppDesignSpacing.xs),
              Expanded(
                child: TextFormField(
                  key: ValueKey('cost-$index-${line.productId}'),
                  initialValue: line.costPerUnit,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Cost (Rs.) *'),
                  onChanged: (v) => onChanged(line.copyWith(costPerUnit: v)),
                ),
              ),
              const SizedBox(width: AppDesignSpacing.xs),
              Expanded(
                child: TextFormField(
                  key: ValueKey('tax-$index-${line.productId}'),
                  initialValue: line.taxRate,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Tax %'),
                  onChanged: (v) => onChanged(line.copyWith(taxRate: v)),
                ),
              ),
            ],
          ),
          if (errorText != null) ...[
            const SizedBox(height: 4),
            Text(
              errorText!,
              style: AppDesignTypography.bodySm.copyWith(
                color: AppDesignColors.udhaar,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
