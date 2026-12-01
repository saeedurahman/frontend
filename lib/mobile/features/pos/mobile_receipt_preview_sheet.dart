import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/app_error_mapper.dart';
import 'package:frantend/core/platform/file_share_service.dart';
import 'package:frantend/core/platform/haptics_service.dart';
import 'package:frantend/features/receipts/domain/receipt_layout.dart';
import 'package:frantend/features/receipts/domain/receipt_plain_text.dart';
import 'package:frantend/features/receipts/presentation/services/receipt_service.dart';
import 'package:frantend/features/receipts/presentation/widgets/receipt_view.dart';
import 'package:frantend/features/sales/data/models/sale_response_model.dart';
import 'package:frantend/features/sales/presentation/services/sale_receipt_service.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// M2-S3 Receipt preview and PDF / WhatsApp share sheet powered by the shared
/// [ReceiptService] / [SaleReceiptService] layouts engine and [ReceiptView].
class MobileReceiptPreviewSheet extends StatefulWidget {
  const MobileReceiptPreviewSheet({
    super.key,
    required this.sale,
    this.isReturn = false,
  });

  final SaleResponseModel sale;
  final bool isReturn;

  static Future<void> show(
    BuildContext context, {
    required SaleResponseModel sale,
    bool isReturn = false,
  }) {
    return showAppBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MobileReceiptPreviewSheet(
        sale: sale,
        isReturn: isReturn,
      ),
    );
  }

  @override
  State<MobileReceiptPreviewSheet> createState() =>
      _MobileReceiptPreviewSheetState();
}

class _MobileReceiptPreviewSheetState extends State<MobileReceiptPreviewSheet> {
  PreparedReceipt? _prepared;
  bool _loading = true;
  Object? _error;
  bool _sharingPdf = false;
  bool _sharingWhatsapp = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final prepared = sl.isRegistered<ReceiptService>()
          ? await sl<ReceiptService>().prepare(
              widget.sale,
              ReceiptChannel.print,
              isReturn: widget.isReturn,
              allowNetwork: false,
            )
          : await SaleReceiptService.prepare(
              widget.sale,
              channel: ReceiptChannel.print,
              isReturn: widget.isReturn,
            );
      if (!mounted) return;
      setState(() {
        _prepared = prepared;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  String get _receiptNumber =>
      widget.sale.saleNumber ??
      widget.sale.clientReceiptNo ??
      widget.sale.id;

  FileShareService get _shareService => sl.isRegistered<FileShareService>()
      ? sl<FileShareService>()
      : const MobileFileShareService();

  Future<void> _sharePdf() async {
    final prepared = _prepared;
    if (prepared == null || _sharingPdf) return;
    setState(() => _sharingPdf = true);
    try {
      final Uint8List bytes;
      if (sl.isRegistered<ReceiptService>()) {
        final doc = await sl<ReceiptService>().renderPdf(prepared);
        bytes = await doc.save();
      } else {
        final doc = await SaleReceiptService.buildPdf(
          widget.sale,
          thermal: !prepared.layout.design.isA4,
          layout: prepared.layout,
          isReturn: widget.isReturn,
        );
        bytes = await doc.save();
      }
      await _shareService.share(
        'receipt_$_receiptNumber.pdf',
        bytes,
        text: 'Receipt $_receiptNumber',
      );
      if (sl.isRegistered<HapticsService>()) {
        await sl<HapticsService>().light();
      }
    } catch (e) {
      if (!mounted) return;
      final mapped = AppErrorMapper.map(e);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(mapped.message)));
    } finally {
      if (mounted) setState(() => _sharingPdf = false);
    }
  }

  Future<void> _shareWhatsapp() async {
    if (_sharingWhatsapp) return;
    setState(() => _sharingWhatsapp = true);
    try {
      final PreparedReceipt waPrepared;
      if (sl.isRegistered<ReceiptService>()) {
        waPrepared = await sl<ReceiptService>().prepare(
          widget.sale,
          ReceiptChannel.whatsapp,
          isReturn: widget.isReturn,
          allowNetwork: false,
        );
      } else {
        waPrepared = await SaleReceiptService.prepare(
          widget.sale,
          channel: ReceiptChannel.whatsapp,
          isReturn: widget.isReturn,
        );
      }
      final text = ReceiptPlainText.render(waPrepared.model);
      await _shareService.shareText(text, subject: 'Receipt $_receiptNumber');
      if (sl.isRegistered<HapticsService>()) {
        await sl<HapticsService>().light();
      }
    } catch (e) {
      if (!mounted) return;
      final mapped = AppErrorMapper.map(e);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(mapped.message)));
    } finally {
      if (mounted) setState(() => _sharingWhatsapp = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.sizeOf(context).height * 0.85;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDesignSpacing.md,
              AppDesignSpacing.sm,
              AppDesignSpacing.sm,
              AppDesignSpacing.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.isReturn ? 'Return receipt' : 'Receipt preview',
                        style: AppDesignTypography.headlineSm,
                      ),
                      Text(
                        _receiptNumber,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppDesignTypography.bodySm.tnum,
                      ),
                    ],
                  ),
                ),
                if (widget.sale.offline) ...[
                  const AppStatusPill(
                    label: 'Not synced yet',
                    tone: AppStatusTone.warning,
                  ),
                  const SizedBox(width: AppDesignSpacing.xs),
                ],
                AppIconCircleButton(
                  icon: AppIcons.close,
                  semanticLabel: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppDesignColors.borderSubtle),
          Flexible(
            child: _buildBody(context),
          ),
          const Divider(height: 1, color: AppDesignColors.borderSubtle),
          Padding(
            padding: EdgeInsets.fromLTRB(
              AppDesignSpacing.md,
              AppDesignSpacing.md12,
              AppDesignSpacing.md,
              AppDesignSpacing.md + MediaQuery.viewPaddingOf(context).bottom,
            ),
            child: Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'WhatsApp',
                    leadingIcon: AppIcons.whatsapp,
                    variant: AppButtonVariant.secondary,
                    loading: _sharingWhatsapp,
                    onPressed:
                        _prepared != null && !_sharingWhatsapp
                            ? _shareWhatsapp
                            : null,
                  ),
                ),
                const SizedBox(width: AppDesignSpacing.sm),
                Expanded(
                  child: AppButton(
                    label: 'Share PDF',
                    leadingIcon: AppIcons.share,
                    loading: _sharingPdf,
                    onPressed:
                        _prepared != null && !_sharingPdf ? _sharePdf : null,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(AppDesignSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppSkeletonBox(width: double.infinity, height: 180),
            SizedBox(height: AppDesignSpacing.sm),
            AppSkeletonBox(width: 220, height: 16),
          ],
        ),
      );
    }
    if (_error != null || _prepared == null) {
      return Padding(
        padding: const EdgeInsets.all(AppDesignSpacing.md),
        child: AppErrorState(
          message: AppErrorMapper.map(_error ?? 'Could not build receipt.').message,
          onRetry: _load,
        ),
      );
    }

    return Container(
      color: AppDesignColors.canvas,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDesignSpacing.md),
        child: Center(
          child: LayoutBuilder(
            builder: (context, constraints) => ReceiptView(
              model: _prepared!.model,
              maxWidth: constraints.maxWidth,
            ),
          ),
        ),
      ),
    );
  }
}
