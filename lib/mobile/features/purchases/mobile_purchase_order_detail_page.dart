import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/platform/file_share_service.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/purchases/data/models/purchase_order_model.dart';
import 'package:frantend/features/purchases/presentation/cubit/purchase_order_detail_cubit.dart';
import 'package:frantend/features/purchases/presentation/cubit/purchase_order_detail_state.dart';
import 'package:frantend/features/purchases/presentation/services/purchase_order_pdf_service.dart';
import 'package:frantend/mobile/features/purchases/mobile_goods_receipt_page.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:intl/intl.dart';

/// M5-S3 Purchase Order detail screen with status transitions, Receive goods,
/// and PO PDF share.
class MobilePurchaseOrderDetailPage extends StatefulWidget {
  const MobilePurchaseOrderDetailPage({
    super.key,
    required this.orderId,
    required this.access,
    this.cubit,
    this.pdfService,
    this.shareService,
  });

  final String orderId;
  final UserAccess access;
  final PurchaseOrderDetailCubit? cubit;
  final PurchaseOrderPdfService? pdfService;
  final FileShareService? shareService;

  static Future<void> open(
    BuildContext context, {
    required String orderId,
    required UserAccess access,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => MobilePurchaseOrderDetailPage(
          orderId: orderId,
          access: access,
        ),
      ),
    );
  }

  @override
  State<MobilePurchaseOrderDetailPage> createState() =>
      _MobilePurchaseOrderDetailPageState();
}

class _MobilePurchaseOrderDetailPageState
    extends State<MobilePurchaseOrderDetailPage> {
  late final PurchaseOrderDetailCubit _cubit =
      widget.cubit ?? sl<PurchaseOrderDetailCubit>();
  bool _sharingPdf = false;

  @override
  void initState() {
    super.initState();
    if (widget.cubit == null || _cubit.state is PurchaseOrderDetailInitial) {
      unawaited(_cubit.load(widget.orderId));
    }
  }

  @override
  void dispose() {
    if (widget.cubit == null) unawaited(_cubit.close());
    super.dispose();
  }

  Future<void> _sharePdf(PurchaseOrderModel order) async {
    if (_sharingPdf) return;
    setState(() => _sharingPdf = true);
    try {
      final pdfSvc = widget.pdfService ?? sl<PurchaseOrderPdfService>();
      final shareSvc = widget.shareService ?? sl<FileShareService>();
      final bytes = await pdfSvc.pdfBytes(order);
      final doc = PurchaseOrderDocument(order);
      await shareSvc.share(
        doc.fileName,
        bytes,
        text: 'Purchase Order ${order.poNumber}',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text('Could not share PDF: $e')));
      }
    } finally {
      if (mounted) setState(() => _sharingPdf = false);
    }
  }

  Future<void> _updateStatus(String status) async {
    final err = await _cubit.updateStatus(status);
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _openReceive(PurchaseOrderModel order) async {
    final done = await MobileGoodsReceiptPage.open(
      context,
      purchaseOrderId: order.id,
      access: widget.access,
    );
    if (done == true && mounted) {
      unawaited(_cubit.load(order.id));
    }
  }

  String _formatDate(String? iso) {
    if (iso == null || iso.isEmpty) return '—';
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    return DateFormat('dd MMM yyyy').format(dt.toLocal());
  }

  (String, AppStatusTone) _statusStyle(String status) {
    return switch (status) {
      PurchaseOrderStatus.draft => ('Draft', AppStatusTone.neutral),
      PurchaseOrderStatus.ordered => ('Ordered', AppStatusTone.info),
      PurchaseOrderStatus.partial => ('Partial', AppStatusTone.warning),
      PurchaseOrderStatus.received => ('Received', AppStatusTone.positive),
      PurchaseOrderStatus.cancelled => ('Cancelled', AppStatusTone.danger),
      _ => (status, AppStatusTone.neutral),
    };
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
        title: const Text('Purchase order'),
        actions: [
          BlocBuilder<PurchaseOrderDetailCubit, PurchaseOrderDetailState>(
            bloc: _cubit,
            builder: (context, state) {
              if (state is! PurchaseOrderDetailLoaded) {
                return const SizedBox.shrink();
              }
              return IconButton(
                tooltip: 'Share PDF',
                onPressed:
                    _sharingPdf ? null : () => _sharePdf(state.order),
                icon: const AppIcon(
                  AppIcons.share,
                  size: 20,
                  color: AppDesignColors.primary,
                ),
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<PurchaseOrderDetailCubit, PurchaseOrderDetailState>(
        bloc: _cubit,
        builder: (context, state) {
          return switch (state) {
            PurchaseOrderDetailInitial() ||
            PurchaseOrderDetailLoading() =>
              const Padding(
                padding: EdgeInsets.all(AppDesignSpacing.screenHorizontal),
                child: AppProductGridSkeleton(itemCount: 5),
              ),
            PurchaseOrderDetailError(:final message) => AppErrorState(
                message: 'Could not load purchase order',
                subtitle: message,
                onRetry: () => _cubit.load(widget.orderId),
              ),
            PurchaseOrderDetailLoaded(:final order, :final isUpdating) =>
              _buildLoaded(order, isUpdating),
          };
        },
      ),
    );
  }

  Widget _buildLoaded(PurchaseOrderModel order, bool isUpdating) {
    final (statusLabel, tone) = _statusStyle(order.status);
    final canReceive = widget.access.can(Perm.purchasesReceive) &&
        (order.status == PurchaseOrderStatus.ordered ||
            order.status == PurchaseOrderStatus.partial);
    final canSubmit = widget.access.can(Perm.purchasesCreate) &&
        order.status == PurchaseOrderStatus.draft;
    final canCancel = widget.access.can(Perm.purchasesCreate) &&
        (order.status == PurchaseOrderStatus.draft ||
            order.status == PurchaseOrderStatus.ordered);

    return ListView(
      padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
      children: [
        Container(
          padding: const EdgeInsets.all(AppDesignSpacing.md),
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
                  Expanded(
                    child: Text(
                      order.poNumber,
                      style: AppDesignTypography.headlineSm,
                    ),
                  ),
                  AppStatusPill(label: statusLabel, tone: tone),
                ],
              ),
              const SizedBox(height: AppDesignSpacing.xs),
              Text(
                order.supplier?.name ?? 'Supplier',
                style: AppDesignTypography.titleMd,
              ),
              const SizedBox(height: 4),
              Text(
                'Ordered: ${_formatDate(order.orderedAt ?? order.createdAt)} · Expected: ${_formatDate(order.expectedAt)}',
                style: AppDesignTypography.bodySm,
              ),
              if (order.notes != null && order.notes!.trim().isNotEmpty) ...[
                const SizedBox(height: AppDesignSpacing.xs),
                Text(order.notes!, style: AppDesignTypography.bodySm),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppDesignSpacing.md),
        Text('Items (${order.lines.length})', style: AppDesignTypography.titleMd),
        const SizedBox(height: AppDesignSpacing.xs),
        for (final line in order.lines) ...[
          Container(
            padding: const EdgeInsets.all(AppDesignSpacing.md12),
            decoration: BoxDecoration(
              color: AppDesignColors.surfaceCard,
              borderRadius: BorderRadius.circular(AppDesignRadii.card),
              border: Border.all(color: AppDesignColors.borderSubtle),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        line.variationName == null
                            ? (line.productName ?? line.sku ?? 'Item')
                            : '${line.productName ?? 'Item'} · ${line.variationName}',
                        style: AppDesignTypography.titleMd,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Ordered ${line.orderedQty} · Received ${line.receivedQty} · Unit ${formatPKR(double.tryParse(line.costPerUnit) ?? 0)}',
                        style: AppDesignTypography.bodySm.tnum,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppDesignSpacing.sm),
                Text(
                  formatPKR(double.tryParse(line.lineSubtotal) ?? 0),
                  style: AppDesignTypography.titleMd.tnum,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDesignSpacing.xs),
        ],
        const SizedBox(height: AppDesignSpacing.sm),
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
              Text('Grand total', style: AppDesignTypography.titleMd),
              Text(
                formatPKR(order.grandTotal),
                style: AppDesignTypography.headlineSm.tnum,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppDesignSpacing.md),
        AppButton(
          label: _sharingPdf ? 'Building PDF…' : 'Share PO PDF',
          variant: AppButtonVariant.secondary,
          leadingIcon: AppIcons.share,
          loading: _sharingPdf,
          onPressed: _sharingPdf ? null : () => _sharePdf(order),
        ),
        if (canReceive) ...[
          const SizedBox(height: AppDesignSpacing.sm),
          AppButton(
            label: 'Receive goods',
            leadingIcon: AppIcons.posPurchase,
            onPressed: isUpdating ? null : () => _openReceive(order),
          ),
        ],
        if (canSubmit) ...[
          const SizedBox(height: AppDesignSpacing.sm),
          AppButton(
            label: isUpdating ? 'Submitting…' : 'Mark as ordered',
            loading: isUpdating,
            onPressed: isUpdating
                ? null
                : () => _updateStatus(PurchaseOrderStatus.ordered),
          ),
        ],
        if (canCancel) ...[
          const SizedBox(height: AppDesignSpacing.sm),
          AppButton(
            label: 'Cancel order',
            variant: AppButtonVariant.destructive,
            onPressed: isUpdating
                ? null
                : () => _updateStatus(PurchaseOrderStatus.cancelled),
          ),
        ],
      ],
    );
  }
}
