import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/features/inventory/presentation/cubit/stock_movements_cubit.dart';
import 'package:frantend/features/inventory/presentation/cubit/stock_movements_state.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:intl/intl.dart';

/// M5-S3 Stock Movements ledger for a product, backed by [StockMovementsCubit].
class MobileStockMovementsPage extends StatefulWidget {
  const MobileStockMovementsPage({
    super.key,
    required this.productId,
    required this.productName,
    this.cubit,
  });

  final String productId;
  final String productName;
  final StockMovementsCubit? cubit;

  static Future<void> open(
    BuildContext context, {
    required String productId,
    required String productName,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => MobileStockMovementsPage(
          productId: productId,
          productName: productName,
        ),
      ),
    );
  }

  @override
  State<MobileStockMovementsPage> createState() =>
      _MobileStockMovementsPageState();
}

class _MobileStockMovementsPageState extends State<MobileStockMovementsPage> {
  late final StockMovementsCubit _cubit =
      widget.cubit ?? sl<StockMovementsCubit>();
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    if (widget.cubit == null || _cubit.state is StockMovementsInitial) {
      unawaited(_cubit.load(productId: widget.productId));
    }
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    if (widget.cubit == null) unawaited(_cubit.close());
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    if (_scrollCtrl.position.extentAfter < 240) {
      unawaited(_cubit.loadMore());
    }
  }

  String _movementLabel(String raw) {
    return switch (raw.toLowerCase()) {
      'sale' => 'Sale',
      'purchase' || 'goods_receipt' => 'Purchase receipt',
      'return' || 'sale_return' => 'Customer return',
      'adjustment' || 'stock_adjustment' => 'Adjustment',
      'opening_balance' => 'Opening stock',
      _ => raw.replaceAll('_', ' '),
    };
  }

  String _formatDate(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    return DateFormat('dd MMM yyyy · h:mm a').format(dt.toLocal());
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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Stock movements'),
            Text(
              widget.productName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppDesignTypography.bodySm,
            ),
          ],
        ),
      ),
      body: BlocBuilder<StockMovementsCubit, StockMovementsState>(
        bloc: _cubit,
        builder: (context, state) {
          return switch (state) {
            StockMovementsInitial() ||
            StockMovementsLoading() =>
              const Padding(
                padding: EdgeInsets.all(AppDesignSpacing.screenHorizontal),
                child: AppProductGridSkeleton(itemCount: 6),
              ),
            StockMovementsError(:final message) => AppErrorState(
                message: 'Could not load movements',
                subtitle: message,
                onRetry: () => _cubit.load(productId: widget.productId),
              ),
            StockMovementsLoaded(
              :final rows,
              :final isLoadingMore,
            ) =>
              rows.isEmpty
                  ? const AppEmptyState(
                      illustration: AppIllustrations.emptyCatalog,
                      message: 'No stock movements yet.',
                    )
                  : RefreshIndicator(
                      onRefresh: () => _cubit.load(productId: widget.productId),
                      child: ListView.separated(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.all(
                          AppDesignSpacing.screenHorizontal,
                        ),
                        itemCount: rows.length + (isLoadingMore ? 1 : 0),
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppDesignSpacing.sm),
                        itemBuilder: (context, index) {
                          if (index >= rows.length) {
                            return const Padding(
                              padding: EdgeInsets.all(AppDesignSpacing.md),
                              child: Center(
                                child: CircularProgressIndicator(),
                              ),
                            );
                          }
                          final row = rows[index];
                          final m = row.movement;
                          final qtyNum = double.tryParse(m.qty) ?? 0;
                          final isPositive = qtyNum >= 0;
                          final qtyText = isPositive ? '+${m.qty}' : m.qty;

                          return Container(
                            padding: const EdgeInsets.all(AppDesignSpacing.md12),
                            decoration: BoxDecoration(
                              color: AppDesignColors.surfaceCard,
                              borderRadius: BorderRadius.circular(
                                AppDesignRadii.card,
                              ),
                              border: Border.all(
                                color: AppDesignColors.borderSubtle,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _movementLabel(m.movementType),
                                        style: AppDesignTypography.titleMd,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _formatDate(m.movementAt),
                                        style: AppDesignTypography.bodySm,
                                      ),
                                      if (m.batchNumber != null &&
                                          m.batchNumber!.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          'Batch: ${m.batchNumber}${m.expiryDate != null ? ' · Exp: ${m.expiryDate}' : ''}',
                                          style: AppDesignTypography.bodySm,
                                        ),
                                      ],
                                      if (m.notes != null &&
                                          m.notes!.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          m.notes!,
                                          style: AppDesignTypography.bodySm,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: AppDesignSpacing.sm),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      qtyText,
                                      style: AppDesignTypography.titleMd.tnum
                                          .copyWith(
                                        color: isPositive
                                            ? AppDesignColors.jama
                                            : AppDesignColors.udhaar,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Bal: ${row.runningBalance.toStringAsFixed(row.runningBalance % 1 == 0 ? 0 : 2)}',
                                      style: AppDesignTypography.bodySm.tnum,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
          };
        },
      ),
    );
  }
}
