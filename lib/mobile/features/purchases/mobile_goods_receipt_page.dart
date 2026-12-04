import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/connectivity/connectivity_probe.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/khata/presentation/cubit/paid_now_cubit.dart';
import 'package:frantend/features/khata/presentation/widgets/paid_now_section.dart';
import 'package:frantend/features/purchases/presentation/cubit/goods_receipt_cubit.dart';
import 'package:frantend/features/purchases/presentation/cubit/goods_receipt_state.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:intl/intl.dart';

/// M5-S3 Goods Receipt screen backed by [GoodsReceiptCubit] & [PaidNowCubit].
class MobileGoodsReceiptPage extends StatefulWidget {
  const MobileGoodsReceiptPage({
    super.key,
    required this.purchaseOrderId,
    required this.access,
    this.cubit,
    this.paidNowCubit,
    this.connectivityProbe,
  });

  final String purchaseOrderId;
  final UserAccess access;
  final GoodsReceiptCubit? cubit;
  final PaidNowCubit? paidNowCubit;
  final ConnectivityProbe? connectivityProbe;

  static Future<bool?> open(
    BuildContext context, {
    required String purchaseOrderId,
    required UserAccess access,
  }) {
    return Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MobileGoodsReceiptPage(
          purchaseOrderId: purchaseOrderId,
          access: access,
        ),
      ),
    );
  }

  @override
  State<MobileGoodsReceiptPage> createState() => _MobileGoodsReceiptPageState();
}

class _MobileGoodsReceiptPageState extends State<MobileGoodsReceiptPage> {
  late final GoodsReceiptCubit _cubit =
      widget.cubit ?? sl<GoodsReceiptCubit>();
  late final PaidNowCubit? _paidNow = widget.paidNowCubit ??
      (sl.isRegistered<PaidNowCubit>() ? sl<PaidNowCubit>() : null);
  late final ConnectivityProbe? _probe = widget.connectivityProbe ??
      (sl.isRegistered<ConnectivityProbe>() ? sl<ConnectivityProbe>() : null);
  StreamSubscription<ReachabilityStatus>? _connSub;
  bool _offline = false;

  final _invoiceCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _offline = _probe?.current == ReachabilityStatus.offline;
    _connSub = _probe?.status.listen((s) {
      if (mounted) setState(() => _offline = s == ReachabilityStatus.offline);
    });
    if (widget.cubit == null || _cubit.state.order == null) {
      unawaited(_cubit.load(widget.purchaseOrderId));
    }
    if (_paidNow != null && widget.paidNowCubit == null) {
      unawaited(_paidNow.init());
    }
  }

  @override
  void dispose() {
    unawaited(_connSub?.cancel() ?? Future<void>.value());
    _invoiceCtrl.dispose();
    _notesCtrl.dispose();
    if (widget.cubit == null) unawaited(_cubit.close());
    if (widget.paidNowCubit == null) {
      unawaited(_paidNow?.close() ?? Future<void>.value());
    }
    super.dispose();
  }

  Future<void> _pickExpiry(int index, DateTime? current) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? now.add(const Duration(days: 180)),
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now.add(const Duration(days: 3650)),
    );
    if (picked != null && index < _cubit.state.lines.length) {
      _cubit.updateLine(
        index,
        _cubit.state.lines[index].copyWith(expiryDate: picked),
      );
    }
  }

  Future<void> _confirm(GoodsReceiptState state) async {
    final payment = _paidNow?.inputFor(state.total);
    final err = await _cubit.confirmReceipt(payment: payment);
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
    final canPaidNow = widget.access.can(Perm.suppliersPaymentsCreate);

    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      appBar: AppBar(
        backgroundColor: AppDesignColors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const AppIcon(AppIcons.back, size: 22),
        ),
        title: const Text('Receive goods'),
      ),
      body: BlocBuilder<GoodsReceiptCubit, GoodsReceiptState>(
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
                    'Offline · Receiving goods needs internet. Your quantities stay ready.',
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
              if (state.order != null) ...[
                Text(
                  '${state.order!.poNumber} · ${state.order!.supplier?.name ?? 'Supplier'}',
                  style: AppDesignTypography.titleMd,
                ),
                const SizedBox(height: AppDesignSpacing.sm),
              ],
              TextField(
                controller: _invoiceCtrl,
                decoration: const InputDecoration(
                  labelText: 'Supplier invoice no. (optional)',
                ),
                onChanged: _cubit.updateSupplierInvoiceNo,
              ),
              const SizedBox(height: AppDesignSpacing.sm),
              TextField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Notes (optional)'),
                onChanged: _cubit.updateNotes,
              ),
              const SizedBox(height: AppDesignSpacing.md),
              Text(
                'Items to receive (${state.lines.length})',
                style: AppDesignTypography.titleMd,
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
                _ReceiptLineCard(
                  index: i,
                  item: state.lines[i],
                  errorText: state.errors['line_$i'],
                  onChanged: (updated) => _cubit.updateLine(i, updated),
                  onPickExpiry: () =>
                      _pickExpiry(i, state.lines[i].expiryDate),
                ),
                const SizedBox(height: AppDesignSpacing.sm),
              ],
              if (canPaidNow && _paidNow != null) ...[
                BlocProvider<PaidNowCubit>.value(
                  value: _paidNow,
                  child: PaidNowSection(
                    total: state.total,
                    enabled: !state.isSubmitting,
                  ),
                ),
                const SizedBox(height: AppDesignSpacing.md),
              ],
              Container(
                padding: const EdgeInsets.all(AppDesignSpacing.md),
                decoration: BoxDecoration(
                  color: AppDesignColors.surfaceCard,
                  borderRadius: BorderRadius.circular(AppDesignRadii.card),
                  border: Border.all(color: AppDesignColors.borderSubtle),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Receipt total', style: AppDesignTypography.titleMd),
                    Text(
                      formatPKR(state.total),
                      style: AppDesignTypography.headlineSm.tnum,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppDesignSpacing.md),
              AppButton(
                label: state.isSubmitting ? 'Saving…' : 'Confirm receipt',
                loading: state.isSubmitting,
                onPressed: state.isSubmitting || _offline
                    ? null
                    : () => _confirm(state),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ReceiptLineCard extends StatelessWidget {
  const _ReceiptLineCard({
    required this.index,
    required this.item,
    required this.errorText,
    required this.onChanged,
    required this.onPickExpiry,
  });

  final int index;
  final GoodsReceiptLineItem item;
  final String? errorText;
  final ValueChanged<GoodsReceiptLineItem> onChanged;
  final VoidCallback onPickExpiry;

  @override
  Widget build(BuildContext context) {
    final l = item.line;
    final title = l.variationName == null
        ? (l.productName ?? l.sku ?? 'Item')
        : '${l.productName ?? 'Item'} · ${l.variationName}';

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
          Text(title, style: AppDesignTypography.titleMd),
          Text(
            'Remaining to receive: ${l.qtyToReceive}',
            style: AppDesignTypography.bodySm.tnum,
          ),
          const SizedBox(height: AppDesignSpacing.xs),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  initialValue: item.qtyReceived,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Receive qty'),
                  onChanged: (v) => onChanged(item.copyWith(qtyReceived: v)),
                ),
              ),
              const SizedBox(width: AppDesignSpacing.xs),
              Expanded(
                child: TextFormField(
                  initialValue: item.costPerUnit,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Cost (Rs.)'),
                  onChanged: (v) => onChanged(item.copyWith(costPerUnit: v)),
                ),
              ),
            ],
          ),
          if (item.trackExpiry) ...[
            const SizedBox(height: AppDesignSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: item.batchNumber,
                    decoration: const InputDecoration(labelText: 'Batch no. *'),
                    onChanged: (v) => onChanged(item.copyWith(batchNumber: v)),
                  ),
                ),
                const SizedBox(width: AppDesignSpacing.xs),
                Expanded(
                  child: InkWell(
                    onTap: onPickExpiry,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Expiry date *',
                      ),
                      child: Text(
                        item.expiryDate == null
                            ? 'Select'
                            : DateFormat('dd MMM yy').format(item.expiryDate!),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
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
