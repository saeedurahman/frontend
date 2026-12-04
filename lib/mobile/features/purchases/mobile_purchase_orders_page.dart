import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/purchases/data/models/purchase_order_model.dart';
import 'package:frantend/features/purchases/presentation/cubit/purchase_orders_list_cubit.dart';
import 'package:frantend/features/purchases/presentation/cubit/purchase_orders_list_state.dart';
import 'package:frantend/mobile/features/purchases/mobile_purchase_order_detail_page.dart';
import 'package:frantend/mobile/features/purchases/mobile_purchase_order_form_page.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:intl/intl.dart';

/// M5-S3 Purchase Orders list screen backed by [PurchaseOrdersListCubit].
class MobilePurchaseOrdersPage extends StatefulWidget {
  const MobilePurchaseOrdersPage({
    super.key,
    required this.access,
    this.cubit,
  });

  final UserAccess access;
  final PurchaseOrdersListCubit? cubit;

  static Future<void> open(
    BuildContext context, {
    required UserAccess access,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => MobilePurchaseOrdersPage(access: access),
      ),
    );
  }

  @override
  State<MobilePurchaseOrdersPage> createState() =>
      _MobilePurchaseOrdersPageState();
}

class _MobilePurchaseOrdersPageState extends State<MobilePurchaseOrdersPage> {
  late final PurchaseOrdersListCubit _cubit =
      widget.cubit ?? sl<PurchaseOrdersListCubit>();

  static const _statuses = <(String?, String)>[
    (null, 'All'),
    (PurchaseOrderStatus.draft, 'Draft'),
    (PurchaseOrderStatus.ordered, 'Ordered'),
    (PurchaseOrderStatus.partial, 'Partial'),
    (PurchaseOrderStatus.received, 'Received'),
    (PurchaseOrderStatus.cancelled, 'Cancelled'),
  ];

  @override
  void initState() {
    super.initState();
    if (widget.cubit == null || _cubit.state is PurchaseOrdersListInitial) {
      unawaited(_cubit.load());
    }
  }

  @override
  void dispose() {
    if (widget.cubit == null) unawaited(_cubit.close());
    super.dispose();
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

  String _formatDate(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    return DateFormat('dd MMM yyyy').format(dt.toLocal());
  }

  Future<void> _openCreate() async {
    final created = await MobilePurchaseOrderFormPage.open(context);
    if (created == true && mounted) {
      unawaited(_cubit.load());
    }
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = widget.access.can(Perm.purchasesCreate);

    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      appBar: AppBar(
        backgroundColor: AppDesignColors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const AppIcon(AppIcons.back, size: 22),
        ),
        title: const Text('Purchase orders'),
        actions: [
          if (canCreate)
            IconButton(
              tooltip: 'New PO',
              onPressed: _openCreate,
              icon: const AppIcon(
                AppIcons.plus,
                size: 22,
                color: AppDesignColors.primary,
              ),
            ),
        ],
      ),
      body: BlocBuilder<PurchaseOrdersListCubit, PurchaseOrdersListState>(
        bloc: _cubit,
        builder: (context, state) {
          return switch (state) {
            PurchaseOrdersListInitial() ||
            PurchaseOrdersListLoading() =>
              const Padding(
                padding: EdgeInsets.all(AppDesignSpacing.screenHorizontal),
                child: AppProductGridSkeleton(itemCount: 6),
              ),
            PurchaseOrdersListError(:final message) => AppErrorState(
                message: 'Could not load purchase orders',
                subtitle: message,
                onRetry: _cubit.load,
              ),
            PurchaseOrdersListLoaded(
              :final filteredOrders,
              :final statusFilter,
            ) =>
              Column(
                children: [
                  const SizedBox(height: AppDesignSpacing.sm),
                  SizedBox(
                    height: 48,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppDesignSpacing.screenHorizontal,
                      ),
                      itemCount: _statuses.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(width: AppDesignSpacing.xs),
                      itemBuilder: (_, i) {
                        final (key, label) = _statuses[i];
                        return AppCategoryChip(
                          label: label,
                          selected: statusFilter == key,
                          onTap: () => _cubit.filterByStatus(key),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppDesignSpacing.xs),
                  Expanded(
                    child: filteredOrders.isEmpty
                        ? AppEmptyState(
                            illustration: AppIllustrations.emptyCatalog,
                            message: statusFilter == null
                                ? 'No purchase orders yet.'
                                : 'No purchase orders match this status.',
                            actionLabel: canCreate ? 'New PO' : null,
                            onAction: canCreate ? _openCreate : null,
                          )
                        : RefreshIndicator(
                            onRefresh: _cubit.load,
                            child: ListView.separated(
                              padding: const EdgeInsets.all(
                                AppDesignSpacing.screenHorizontal,
                              ),
                              itemCount: filteredOrders.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: AppDesignSpacing.sm),
                              itemBuilder: (context, index) {
                                final po = filteredOrders[index];
                                final (label, tone) = _statusStyle(po.status);
                                final date = _formatDate(
                                  po.orderedAt ?? po.createdAt,
                                );

                                return Material(
                                  color: AppDesignColors.surfaceCard,
                                  borderRadius: BorderRadius.circular(
                                    AppDesignRadii.card,
                                  ),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(
                                      AppDesignRadii.card,
                                    ),
                                    onTap: () async {
                                      await MobilePurchaseOrderDetailPage.open(
                                        context,
                                        orderId: po.id,
                                        access: widget.access,
                                      );
                                      if (mounted) {
                                        unawaited(_cubit.load());
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(
                                        AppDesignSpacing.md12,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(
                                          AppDesignRadii.card,
                                        ),
                                        border: Border.all(
                                          color: AppDesignColors.borderSubtle,
                                        ),
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  po.poNumber,
                                                  style:
                                                      AppDesignTypography.titleMd,
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  po.supplier?.name ??
                                                      'Supplier',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style:
                                                      AppDesignTypography.bodySm,
                                                ),
                                                const SizedBox(height: 6),
                                                Wrap(
                                                  spacing: AppDesignSpacing.xs,
                                                  runSpacing:
                                                      AppDesignSpacing.xs,
                                                  crossAxisAlignment:
                                                      WrapCrossAlignment.center,
                                                  children: [
                                                    AppStatusPill(
                                                      label: label,
                                                      tone: tone,
                                                    ),
                                                    if (date.isNotEmpty)
                                                      Text(
                                                        date,
                                                        style:
                                                            AppDesignTypography
                                                                .bodySm,
                                                      ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(
                                            width: AppDesignSpacing.sm,
                                          ),
                                          Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              Text(
                                                formatPKR(po.grandTotal),
                                                style: AppDesignTypography
                                                    .titleMd.tnum,
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${po.lines.length} items',
                                                style:
                                                    AppDesignTypography.bodySm,
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                  ),
                ],
              ),
          };
        },
      ),
    );
  }
}
