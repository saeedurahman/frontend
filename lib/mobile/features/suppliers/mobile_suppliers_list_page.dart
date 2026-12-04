import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/khata/domain/balance_filter.dart';
import 'package:frantend/features/khata/domain/party_type.dart';
import 'package:frantend/features/suppliers/presentation/cubit/suppliers_list_cubit.dart';
import 'package:frantend/features/suppliers/presentation/cubit/suppliers_list_state.dart';
import 'package:frantend/mobile/features/home/mobile_pay_supplier_sheet.dart';
import 'package:frantend/mobile/features/khata/mobile_party_detail_page.dart';
import 'package:frantend/mobile/features/suppliers/mobile_supplier_form_page.dart';
import 'package:frantend/mobile/widgets/widgets.dart';
import 'package:intl/intl.dart';

/// M5-S3 Suppliers directory screen backed by [SuppliersListCubit],
/// supporting offline-safe create/edit, balance filters, Pay, and Khata detail.
class MobileSuppliersListPage extends StatefulWidget {
  const MobileSuppliersListPage({
    super.key,
    required this.access,
    this.cubit,
  });

  final UserAccess access;
  final SuppliersListCubit? cubit;

  static Future<void> open(
    BuildContext context, {
    required UserAccess access,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => MobileSuppliersListPage(access: access),
      ),
    );
  }

  @override
  State<MobileSuppliersListPage> createState() =>
      _MobileSuppliersListPageState();
}

class _MobileSuppliersListPageState extends State<MobileSuppliersListPage> {
  late final SuppliersListCubit _cubit =
      widget.cubit ?? sl<SuppliersListCubit>();
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.cubit == null || _cubit.state is SuppliersListInitial) {
      unawaited(_cubit.load());
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    if (widget.cubit == null) unawaited(_cubit.close());
    super.dispose();
  }

  Future<void> _openForm([String? supplierId]) async {
    final saved = await MobileSupplierFormPage.open(
      context,
      supplierId: supplierId,
    );
    if (saved == true && mounted) {
      unawaited(_cubit.refresh());
    }
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = widget.access.can(Perm.suppliersCreate);
    final canEdit = widget.access.can(Perm.suppliersUpdate);
    final canPay = widget.access.canAny(const [
      Perm.suppliersPaymentsCreate,
      Perm.suppliersLedgerPayment,
    ]);

    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      appBar: AppBar(
        backgroundColor: AppDesignColors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const AppIcon(AppIcons.back, size: 22),
        ),
        title: const Text('Suppliers'),
        actions: [
          if (canCreate)
            IconButton(
              tooltip: 'New supplier',
              onPressed: () => _openForm(),
              icon: const AppIcon(
                AppIcons.plus,
                size: 22,
                color: AppDesignColors.primary,
              ),
            ),
        ],
      ),
      body: BlocBuilder<SuppliersListCubit, SuppliersListState>(
        bloc: _cubit,
        builder: (context, state) {
          return switch (state) {
            SuppliersListInitial() || SuppliersListLoading() => const Padding(
                padding: EdgeInsets.all(AppDesignSpacing.screenHorizontal),
                child: AppProductGridSkeleton(itemCount: 6),
              ),
            SuppliersListError(:final message) => AppErrorState(
                message: 'Could not load suppliers',
                subtitle: message,
                onRetry: _cubit.load,
              ),
            SuppliersListLoaded(
              :final filteredItems,
              :final balanceFilter,
              :final asOf,
            ) =>
              Column(
                children: [
                  if (asOf != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppDesignSpacing.screenHorizontal,
                        AppDesignSpacing.sm,
                        AppDesignSpacing.screenHorizontal,
                        0,
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: AppStatusPill(
                          label:
                              'Offline · as of ${DateFormat('dd MMM, h:mm a').format(asOf.toLocal())}',
                          tone: AppStatusTone.warning,
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppDesignSpacing.screenHorizontal,
                      AppDesignSpacing.sm,
                      AppDesignSpacing.screenHorizontal,
                      AppDesignSpacing.xs,
                    ),
                    child: AppSearchField(
                      controller: _searchCtrl,
                      hint: 'Search supplier name or phone',
                      onChanged: _cubit.search,
                    ),
                  ),
                  SizedBox(
                    height: 48,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppDesignSpacing.screenHorizontal,
                      ),
                      children: [
                        AppCategoryChip(
                          label: 'All',
                          selected: balanceFilter == BalanceFilter.all,
                          onTap: () =>
                              _cubit.setBalanceFilter(BalanceFilter.all),
                        ),
                        const SizedBox(width: AppDesignSpacing.xs),
                        AppCategoryChip(
                          label: 'To pay',
                          selected: balanceFilter == BalanceFilter.owing,
                          onTap: () =>
                              _cubit.setBalanceFilter(BalanceFilter.owing),
                        ),
                        const SizedBox(width: AppDesignSpacing.xs),
                        AppCategoryChip(
                          label: 'Advance',
                          selected: balanceFilter == BalanceFilter.advance,
                          onTap: () =>
                              _cubit.setBalanceFilter(BalanceFilter.advance),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppDesignSpacing.xs),
                  Expanded(
                    child: filteredItems.isEmpty
                        ? AppEmptyState(
                            illustration: AppIllustrations.emptyCatalog,
                            message: 'No suppliers found.',
                            actionLabel: canCreate ? 'New supplier' : null,
                            onAction: canCreate ? () => _openForm() : null,
                          )
                        : RefreshIndicator(
                            onRefresh: _cubit.refresh,
                            child: ListView.separated(
                              padding: const EdgeInsets.all(
                                AppDesignSpacing.screenHorizontal,
                              ),
                              itemCount: filteredItems.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: AppDesignSpacing.sm),
                              itemBuilder: (context, index) {
                                final row = filteredItems[index];
                                final s = row.supplier;
                                final bal =
                                    double.tryParse(row.balance ?? '') ?? 0;

                                return Material(
                                  color: AppDesignColors.surfaceCard,
                                  borderRadius: BorderRadius.circular(
                                    AppDesignRadii.card,
                                  ),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(
                                      AppDesignRadii.card,
                                    ),
                                    onTap: () => Navigator.of(context).push<void>(
                                      MaterialPageRoute(
                                        builder: (_) => MobilePartyDetailPage(
                                          partyType: PartyType.supplier,
                                          partyId: s.id,
                                          partyName: s.name,
                                          partyPhone: s.phone,
                                          userAccess: widget.access,
                                        ),
                                      ),
                                    ),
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
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      s.name,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: AppDesignTypography
                                                          .titleMd,
                                                    ),
                                                    if (s.phone != null &&
                                                        s.phone!.isNotEmpty)
                                                      Text(
                                                        s.phone!,
                                                        style:
                                                            AppDesignTypography
                                                                .bodySm,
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
                                                    formatPKR(bal.abs()),
                                                    style: AppDesignTypography
                                                        .titleMd.tnum
                                                        .copyWith(
                                                      color: bal > 0
                                                          ? AppDesignColors
                                                              .udhaar
                                                          : AppDesignColors
                                                              .textPrimary,
                                                    ),
                                                  ),
                                                  Text(
                                                    bal > 0
                                                        ? 'To pay'
                                                        : (bal < 0
                                                            ? 'Advance'
                                                            : 'Settled'),
                                                    style: AppDesignTypography
                                                        .bodySm,
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                          if (canEdit || canPay) ...[
                                            const SizedBox(
                                              height: AppDesignSpacing.xs,
                                            ),
                                            Wrap(
                                              spacing: AppDesignSpacing.xs,
                                              children: [
                                                if (canPay)
                                                  AppCategoryChip(
                                                    label: 'Pay',
                                                    selected: true,
                                                    onTap: () =>
                                                        MobilePaySupplierSheet
                                                            .show(
                                                      context,
                                                      supplierId: s.id,
                                                      supplierName: s.name,
                                                      supplierPhone: s.phone,
                                                    ),
                                                  ),
                                                if (canEdit)
                                                  AppCategoryChip(
                                                    label: 'Edit',
                                                    selected: false,
                                                    onTap: () =>
                                                        _openForm(s.id),
                                                  ),
                                              ],
                                            ),
                                          ],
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
