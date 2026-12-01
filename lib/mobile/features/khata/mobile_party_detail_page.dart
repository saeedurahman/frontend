import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/connectivity/connectivity_probe.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/app_error_mapper.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/customers/presentation/cubit/customer_ledger_cubit.dart';
import 'package:frantend/features/customers/presentation/cubit/customer_ledger_state.dart';
import 'package:frantend/features/customers/presentation/utils/customer_balance_utils.dart';
import 'package:frantend/features/khata/data/khata_repository.dart';
import 'package:frantend/features/khata/data/models/khata_p1_models.dart';
import 'package:frantend/features/khata/domain/khata_format.dart';
import 'package:frantend/features/khata/domain/khata_text.dart';
import 'package:frantend/features/khata/domain/manual_entry.dart';
import 'package:frantend/features/khata/domain/party_type.dart';
import 'package:frantend/features/khata/domain/text/entry_text.dart';
import 'package:frantend/features/khata/domain/text/khata_ui_text.dart';
import 'package:frantend/features/khata/domain/text/statement_text.dart';
import 'package:frantend/features/khata/presentation/cubit/khata_message_cubit.dart';
import 'package:frantend/features/khata/presentation/cubit/party_khata_cubit.dart';
import 'package:frantend/features/khata/presentation/cubit/supplier_ledger_cubit.dart';
import 'package:frantend/features/khata/presentation/utils/ledger_line.dart';
import 'package:frantend/mobile/features/home/mobile_pay_supplier_sheet.dart';
import 'package:frantend/mobile/features/home/mobile_receive_payment_sheet.dart';
import 'package:frantend/mobile/features/khata/mobile_khata_entry_sheets.dart';
import 'package:frantend/mobile/features/khata/mobile_reminder_sheet.dart';
import 'package:frantend/mobile/features/khata/mobile_statement_page.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// M3-S2 Customer & Supplier Detail Page with header balance + credit limit,
/// pending bills, promise/reminders timeline, ledger rows with words (not
/// signs), struck-through reversed rows with link, reversal with required
/// reason, opening balance, manual entries, credit-limit override, and
/// "Older entries need internet" footer.
class MobilePartyDetailPage extends StatefulWidget {
  const MobilePartyDetailPage({
    super.key,
    required this.partyType,
    required this.partyId,
    required this.partyName,
    this.partyPhone,
    this.branchId,
    this.userAccess,
    this.customerLedgerCubit,
    this.supplierLedgerCubit,
    this.partyKhataCubit,
    this.khataRepository,
  });

  final PartyType partyType;
  final String partyId;
  final String partyName;
  final String? partyPhone;
  final String? branchId;
  final UserAccess? userAccess;
  final CustomerLedgerCubit? customerLedgerCubit;
  final SupplierLedgerCubit? supplierLedgerCubit;
  final PartyKhataCubit? partyKhataCubit;
  final KhataRepository? khataRepository;

  static Future<void> open(
    BuildContext context, {
    required PartyType partyType,
    required String partyId,
    required String partyName,
    String? partyPhone,
    String? branchId,
    UserAccess? userAccess,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MobilePartyDetailPage(
          partyType: partyType,
          partyId: partyId,
          partyName: partyName,
          partyPhone: partyPhone,
          branchId: branchId,
          userAccess: userAccess,
        ),
      ),
    );
  }

  @override
  State<MobilePartyDetailPage> createState() => _MobilePartyDetailPageState();
}

class _MobilePartyDetailPageState extends State<MobilePartyDetailPage> {
  CustomerLedgerCubit? _customerCubit;
  bool _ownsCustomerCubit = false;
  SupplierLedgerCubit? _supplierCubit;
  bool _ownsSupplierCubit = false;
  PartyKhataCubit? _khataCubit;
  bool _ownsKhataCubit = false;
  KhataRepository? _repo;
  String? _highlightedLineId;

  @override
  void initState() {
    super.initState();
    _repo =
        widget.khataRepository ??
        (sl.isRegistered<KhataRepository>() ? sl<KhataRepository>() : null);

    if (widget.partyType.isCustomer) {
      _ownsCustomerCubit = widget.customerLedgerCubit == null;
      _customerCubit =
          widget.customerLedgerCubit ?? sl<CustomerLedgerCubit>();
      if (_customerCubit!.state is CustomerLedgerInitial) {
        unawaited(
          _customerCubit!.load(widget.partyId, branchId: widget.branchId),
        );
      }
    } else {
      _ownsSupplierCubit = widget.supplierLedgerCubit == null;
      _supplierCubit =
          widget.supplierLedgerCubit ?? sl<SupplierLedgerCubit>();
      if (_supplierCubit!.state.loading &&
          _supplierCubit!.state.entries.isEmpty) {
        unawaited(_supplierCubit!.load(widget.partyId));
      }
    }

    if (widget.partyKhataCubit != null) {
      _khataCubit = widget.partyKhataCubit;
    } else if (_repo != null) {
      _ownsKhataCubit = true;
      _khataCubit = PartyKhataCubit(
        _repo!,
        partyType: widget.partyType,
        partyId: widget.partyId,
        branchId: widget.branchId,
        probe: sl.isRegistered<ConnectivityProbe>()
            ? sl<ConnectivityProbe>()
            : null,
      )..load();
    }
  }

  @override
  void dispose() {
    if (_ownsCustomerCubit) _customerCubit?.close();
    if (_ownsSupplierCubit) _supplierCubit?.close();
    if (_ownsKhataCubit) _khataCubit?.close();
    super.dispose();
  }

  Future<void> _refreshAll() async {
    if (widget.partyType.isCustomer) {
      await _customerCubit?.load(widget.partyId, branchId: widget.branchId);
    } else {
      await _supplierCubit?.refresh();
    }
    await _khataCubit?.load();
  }

  bool get _canOverrideCredit =>
      widget.userAccess?.can(Perm.customersCreditOverride) ?? true;

  Future<void> _openPayOrReceive() async {
    final ok = widget.partyType.isCustomer
        ? await MobileReceivePaymentSheet.show(
            context,
            customerId: widget.partyId,
            customerName: widget.partyName,
          )
        : await MobilePaySupplierSheet.show(
            context,
            supplierId: widget.partyId,
            supplierName: widget.partyName,
            supplierPhone: widget.partyPhone,
          );
    if (ok && mounted) {
      await _refreshAll();
    }
  }

  Future<void> _openPromise() async {
    final repo = _repo;
    if (repo == null) return;
    final ok = await MobilePromiseSheet.show(
      context,
      repository: repo,
      partyType: widget.partyType,
      partyId: widget.partyId,
      partyName: widget.partyName,
      branchId: widget.branchId,
    );
    if (ok && mounted) {
      await _khataCubit?.load();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text(FollowupText.promiseSaved)));
    }
  }

  Future<void> _openAddNote() async {
    final repo = _repo;
    if (repo == null) return;
    final ok = await MobileAddNoteSheet.show(
      context,
      repository: repo,
      partyType: widget.partyType,
      partyId: widget.partyId,
      partyName: widget.partyName,
      branchId: widget.branchId,
    );
    if (ok && mounted) {
      await _khataCubit?.load();
    }
  }

  Future<void> _openRemind(Decimal owed) async {
    final sent = await MobileReminderSheet.show(
      context,
      request: MessageRequest(
        partyType: widget.partyType,
        partyId: widget.partyId,
        name: widget.partyName,
        phone: widget.partyPhone,
        branchId: widget.branchId,
        knownDue: owed,
      ),
    );
    if (sent && mounted) {
      await _khataCubit?.load();
    }
  }

  Future<void> _openStatement() async {
    await MobileStatementPage.open(
      context,
      partyType: widget.partyType,
      partyId: widget.partyId,
      partyName: widget.partyName,
      partyPhone: widget.partyPhone,
      branchId: widget.branchId,
    );
  }

  Future<void> _openEntriesMenu() async {
    final repo = _repo;
    await showAppBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          AppDesignSpacing.md,
          AppDesignSpacing.sm,
          AppDesignSpacing.md,
          AppDesignSpacing.md + MediaQuery.viewPaddingOf(ctx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    EntryText.manualMenu,
                    style: AppDesignTypography.headlineSm,
                  ),
                ),
                AppIconCircleButton(
                  icon: AppIcons.close,
                  semanticLabel: KhataUiText.close,
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            if (repo != null) ...[
              AppButton(
                label: widget.partyType.isCustomer
                    ? EntryText.giveUdhaar
                    : EntryText.goodsOnCredit,
                variant: AppButtonVariant.secondary,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _openManualEntry(
                    ManualKind.newDebtFor(widget.partyType),
                  );
                },
              ),
              const SizedBox(height: AppDesignSpacing.xs),
              AppButton(
                label: EntryText.adjustment,
                variant: AppButtonVariant.secondary,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _openManualEntry(ManualKind.adjustmentIncrease);
                },
              ),
              const SizedBox(height: AppDesignSpacing.xs),
              AppButton(
                label: EntryText.addOpening,
                variant: AppButtonVariant.secondary,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _openOpeningBalance();
                },
              ),
              const SizedBox(height: AppDesignSpacing.xs),
            ],
            AppButton(
              label: FollowupText.promiseTitle,
              variant: AppButtonVariant.ghost,
              onPressed: () {
                Navigator.of(ctx).pop();
                _openPromise();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openOpeningBalance() async {
    final repo = _repo;
    if (repo == null) return;
    final ok = await MobileOpeningBalanceSheet.show(
      context,
      repository: repo,
      partyType: widget.partyType,
      partyId: widget.partyId,
      partyName: widget.partyName,
      branchId: widget.branchId,
    );
    if (ok && mounted) {
      await _refreshAll();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text(EntryText.openingSaved)));
    }
  }

  Future<void> _openManualEntry(ManualKind kind) async {
    final repo = _repo;
    if (repo == null) return;
    final ok = await MobileManualEntrySheet.show(
      context,
      repository: repo,
      partyType: widget.partyType,
      partyId: widget.partyId,
      partyName: widget.partyName,
      kind: kind,
      branchId: widget.branchId,
      canOverrideCredit: _canOverrideCredit,
    );
    if (ok && mounted) {
      await _refreshAll();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text(EntryText.saved)));
    }
  }

  Future<void> _reverseLine(LedgerLine line) async {
    final isEntry = line.canReverseEntry && !line.canReverse;
    final ok = await MobileReverseSheet.show(
      context,
      title: isEntry ? EntryText.reverseEntry : KhataText.reverseTitle,
      explain: isEntry
          ? EntryText.reverseEntryExplain
          : KhataText.reverseExplain,
      onConfirm: (reason) async {
        if (isEntry) {
          final repo = _repo;
          if (repo == null) return EntryText.offline;
          final res = await repo.reverseEntry(
            widget.partyType,
            line.id,
            reason: reason,
          );
          return res.fold(
            (f) => f is NetworkFailure
                ? EntryText.offline
                : EntryText.forCode(f.code) ?? f.message,
            (_) => null,
          );
        }
        if (widget.partyType.isCustomer) {
          return _customerCubit!.reversePayment(line.id, reason);
        }
        return _supplierCubit!.reversePayment(line.id, reason);
      },
    );
    if (ok && mounted) {
      await _refreshAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(
              name: widget.partyName,
              phone: widget.partyPhone,
              onBack: () => Navigator.of(context).pop(),
              onAddEntry: _openEntriesMenu,
            ),
            Expanded(
              child: widget.partyType.isCustomer
                  ? _buildCustomerBody()
                  : _buildSupplierBody(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomerBody() {
    return BlocBuilder<CustomerLedgerCubit, CustomerLedgerState>(
      bloc: _customerCubit,
      builder: (context, state) {
        return switch (state) {
          CustomerLedgerInitial() || CustomerLedgerLoading() =>
            const _DetailSkeleton(),
          CustomerLedgerError(:final message) => Padding(
            padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
            child: AppErrorState(
              message: AppErrorMapper.map(message).message,
              onRetry: _refreshAll,
            ),
          ),
          CustomerLedgerLoaded() => _buildLoadedScroll(
            balance: CustomerBalanceUtils.parseBalance(state.balance),
            creditLimit: Decimal.tryParse(state.customer.creditLimit),
            offlineAsOf: null,
            olderNeedsInternet: _customerCubit?.olderNeedsInternet ?? false,
            hasMore: state.hasMore,
            isLoadingMore: state.isLoadingMore,
            onLoadMore: _customerCubit?.loadMore,
            lines: [
              for (final r in state.entries)
                LedgerLine.fromCustomer(
                  r.entry,
                  runningBalance: r.runningBalance,
                ),
            ],
          ),
        };
      },
    );
  }

  Widget _buildSupplierBody() {
    return BlocBuilder<SupplierLedgerCubit, SupplierLedgerState>(
      bloc: _supplierCubit,
      builder: (context, state) {
        if (state.loading && state.entries.isEmpty) {
          return const _DetailSkeleton();
        }
        if (state.error != null && state.entries.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
            child: state.offline
                ? AppEmptyState(
                    illustration: AppIllustrations.emptyLedger,
                    message: KhataText.offlineLedger,
                    actionLabel: KhataUiText.retry,
                    onAction: _refreshAll,
                  )
                : AppErrorState(
                    message: AppErrorMapper.map(state.error!).message,
                    onRetry: _refreshAll,
                  ),
          );
        }
        return _buildLoadedScroll(
          balance: state.balance ?? Decimal.zero,
          creditLimit: null,
          offlineAsOf: state.asOf,
          olderNeedsInternet: state.olderNeedsInternet,
          hasMore: state.hasMore,
          isLoadingMore: state.loadingMore,
          onLoadMore: _supplierCubit?.loadMore,
          lines: [
            for (final e in state.entries) LedgerLine.fromSupplier(e),
          ],
        );
      },
    );
  }

  Widget _buildLoadedScroll({
    required Decimal balance,
    required Decimal? creditLimit,
    required DateTime? offlineAsOf,
    required bool olderNeedsInternet,
    required bool hasMore,
    required bool isLoadingMore,
    required VoidCallback? onLoadMore,
    required List<LedgerLine> lines,
  }) {
    final isCustomer = widget.partyType.isCustomer;
    final owed = balance < Decimal.zero ? balance.abs() : Decimal.zero;
    final advance = balance > Decimal.zero ? balance : Decimal.zero;

    return RefreshIndicator(
      color: AppDesignColors.primary,
      onRefresh: _refreshAll,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppDesignSpacing.screenHorizontal,
              AppDesignSpacing.sm,
              AppDesignSpacing.screenHorizontal,
              0,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (offlineAsOf != null) ...[
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: AppStatusPill(
                        label: KhataUiText.asOf(KhataFormat.asOf(offlineAsOf)),
                        tone: AppStatusTone.warning,
                      ),
                    ),
                    const SizedBox(height: AppDesignSpacing.sm),
                  ],
                  _HeaderBalanceCard(
                    isCustomer: isCustomer,
                    owed: owed,
                    advance: advance,
                    creditLimit: creditLimit,
                    onPayOrReceive: _openPayOrReceive,
                    onPromise: _openPromise,
                    onNote: _openAddNote,
                    onRemind: () => _openRemind(owed),
                    onStatement: _openStatement,
                  ),
                  if (_khataCubit != null) ...[
                    const SizedBox(height: AppDesignSpacing.md12),
                    _PartyKhataSections(
                      cubit: _khataCubit!,
                      onAddPromise: _openPromise,
                      onAddNote: _openAddNote,
                    ),
                  ],
                  const SizedBox(height: AppDesignSpacing.md),
                  Text('Ledger', style: AppDesignTypography.headlineSm),
                  const SizedBox(height: AppDesignSpacing.sm),
                ],
              ),
            ),
          ),
          if (lines.isEmpty)
            const SliverPadding(
              padding: EdgeInsets.symmetric(
                horizontal: AppDesignSpacing.screenHorizontal,
              ),
              sliver: SliverToBoxAdapter(
                child: AppEmptyState(
                  illustration: AppIllustrations.emptyLedger,
                  message: 'No entries yet.',
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDesignSpacing.screenHorizontal,
              ),
              sliver: SliverList.separated(
                itemCount: lines.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(height: AppDesignSpacing.sm),
                itemBuilder: (_, i) {
                  final line = lines[i];
                  return _LedgerRowCard(
                    line: line,
                    highlighted: _highlightedLineId == line.id,
                    onTap: (line.canReverse || line.canReverseEntry)
                        ? () => _reverseLine(line)
                        : null,
                    onLinkTap: line.reversedById != null
                        ? () => setState(
                            () => _highlightedLineId = line.reversedById,
                          )
                        : line.reversalOfId != null
                        ? () => setState(
                            () => _highlightedLineId = line.reversalOfId,
                          )
                        : null,
                  );
                },
              ),
            ),
          if (hasMore)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(AppDesignSpacing.md),
                child: AppButton(
                  label: isLoadingMore ? 'Loading…' : 'Load more',
                  variant: AppButtonVariant.secondary,
                  loading: isLoadingMore,
                  onPressed: isLoadingMore ? null : onLoadMore,
                ),
              ),
            ),
          if (olderNeedsInternet)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppDesignSpacing.screenHorizontal,
                AppDesignSpacing.sm,
                AppDesignSpacing.screenHorizontal,
                0,
              ),
              sliver: SliverToBoxAdapter(
                child: AppCard(
                  backgroundColor: AppDesignColors.warningTint,
                  borderColor: AppDesignColors.warning,
                  padding: const EdgeInsets.all(AppDesignSpacing.md12),
                  child: Row(
                    children: [
                      const AppIcon(
                        AppIcons.offline,
                        size: 18,
                        color: AppDesignColors.warning,
                      ),
                      const SizedBox(width: AppDesignSpacing.sm),
                      Expanded(
                        child: Text(
                          KhataText.olderNeedInternet,
                          style: AppDesignTypography.bodySm,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SliverToBoxAdapter(
            child: SizedBox(height: AppDesignSpacing.lg),
          ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.name,
    this.phone,
    required this.onBack,
    required this.onAddEntry,
  });

  final String name;
  final String? phone;
  final VoidCallback onBack;
  final VoidCallback onAddEntry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDesignSpacing.xs,
        AppDesignSpacing.xs,
        AppDesignSpacing.sm,
        AppDesignSpacing.xs,
      ),
      child: Row(
        children: [
          AppIconCircleButton(
            icon: AppIcons.back,
            semanticLabel: 'Back',
            onPressed: onBack,
          ),
          const SizedBox(width: AppDesignSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppDesignTypography.headlineSm,
                ),
                if (phone != null && phone!.isNotEmpty)
                  Text(
                    phone!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppDesignTypography.bodySm.tnum,
                  ),
              ],
            ),
          ),
          AppIconCircleButton(
            icon: AppIcons.plus,
            semanticLabel: EntryText.manualMenu,
            onPressed: onAddEntry,
          ),
        ],
      ),
    );
  }
}

class _HeaderBalanceCard extends StatelessWidget {
  const _HeaderBalanceCard({
    required this.isCustomer,
    required this.owed,
    required this.advance,
    this.creditLimit,
    required this.onPayOrReceive,
    required this.onPromise,
    required this.onNote,
    required this.onRemind,
    required this.onStatement,
  });

  final bool isCustomer;
  final Decimal owed;
  final Decimal advance;
  final Decimal? creditLimit;
  final VoidCallback onPayOrReceive;
  final VoidCallback onPromise;
  final VoidCallback onNote;
  final VoidCallback onRemind;
  final VoidCallback onStatement;

  @override
  Widget build(BuildContext context) {
    final hasOwed = owed > Decimal.zero;
    final hasAdvance = advance > Decimal.zero;
    final heroColor = hasOwed
        ? (isCustomer ? AppDesignColors.jama : AppDesignColors.udhaar)
        : hasAdvance
        ? AppDesignColors.info
        : AppDesignColors.textSecondary;

    final heroText = hasOwed
        ? (isCustomer
              ? KhataText.balanceTheyOwe(
                  formatPKR(owed, hideZeroDecimals: false),
                )
              : KhataText.youOwe(formatPKR(owed, hideZeroDecimals: false)))
        : hasAdvance
        ? KhataText.balanceAdvance(
            formatPKR(advance, hideZeroDecimals: false),
          )
        : KhataText.settled;

    final hasLimit = creditLimit != null && creditLimit! > Decimal.zero;
    final limitExceeded = hasLimit && owed > creditLimit!;

    return AppCard(
      padding: const EdgeInsets.all(AppDesignSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              heroText,
              style: AppDesignTypography.headlineMd
                  .copyWith(color: heroColor)
                  .tnum,
            ),
          ),
          if (hasLimit) ...[
            const SizedBox(height: AppDesignSpacing.xs),
            Wrap(
              spacing: AppDesignSpacing.xs,
              runSpacing: AppDesignSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Credit limit: ${formatPKR(creditLimit!, hideZeroDecimals: true)}',
                  style: AppDesignTypography.bodySm.tnum,
                ),
                AppStatusPill(
                  label: limitExceeded ? 'Limit exceeded' : 'Within limit',
                  tone: limitExceeded
                      ? AppStatusTone.danger
                      : AppStatusTone.positive,
                ),
              ],
            ),
          ],
          const SizedBox(height: AppDesignSpacing.md12),
          AppButton(
            label: isCustomer ? 'Receive payment' : 'Pay supplier',
            leadingIcon: isCustomer
                ? AppIcons.khataReceive
                : AppIcons.khataPay,
            onPressed: onPayOrReceive,
          ),
          const SizedBox(height: AppDesignSpacing.xs),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Promise',
                  leadingIcon: AppIcons.promiseClock,
                  height: 44,
                  variant: AppButtonVariant.secondary,
                  onPressed: onPromise,
                ),
              ),
              const SizedBox(width: AppDesignSpacing.xs),
              Expanded(
                child: AppButton(
                  label: 'Add note',
                  leadingIcon: AppIcons.edit,
                  height: 44,
                  variant: AppButtonVariant.secondary,
                  onPressed: onNote,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppDesignSpacing.xs),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Remind',
                  leadingIcon: AppIcons.whatsapp,
                  height: 44,
                  variant: AppButtonVariant.ghost,
                  onPressed: onRemind,
                ),
              ),
              const SizedBox(width: AppDesignSpacing.xs),
              Expanded(
                child: AppButton(
                  label: StatementText.title,
                  leadingIcon: AppIcons.share,
                  height: 44,
                  variant: AppButtonVariant.ghost,
                  onPressed: onStatement,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PartyKhataSections extends StatelessWidget {
  const _PartyKhataSections({
    required this.cubit,
    required this.onAddPromise,
    required this.onAddNote,
  });

  final PartyKhataCubit cubit;
  final VoidCallback onAddPromise;
  final VoidCallback onAddNote;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PartyKhataCubit, PartyKhataState>(
      bloc: cubit,
      builder: (context, state) {
        final items = state.bills?.value.items ?? const <OpenItem>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppCard(
              padding: const EdgeInsets.all(AppDesignSpacing.md12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Pending bills', style: AppDesignTypography.labelLg),
                      if (items.isNotEmpty)
                        Text(
                          '${items.length}',
                          style: AppDesignTypography.labelMd.tnum,
                        ),
                    ],
                  ),
                  const SizedBox(height: AppDesignSpacing.xs),
                  if (state.loadingBills && items.isEmpty)
                    const AppSkeletonBox(width: double.infinity, height: 48)
                  else if (state.billsError != null && items.isEmpty)
                    Text(
                      AppErrorMapper.map(state.billsError!).message,
                      style: AppDesignTypography.bodySm,
                    )
                  else if (items.isEmpty)
                    Text(
                      'No pending bills.',
                      style: AppDesignTypography.bodySm,
                    )
                  else
                    for (final b in items.take(5)) ...[
                      const Divider(
                        height: 12,
                        color: AppDesignColors.borderSubtle,
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  b.number ?? b.documentType,
                                  style: AppDesignTypography.labelMd.tnum,
                                ),
                                Text(
                                  '${b.date != null ? KhataFormat.day(b.date!) : ''} · ${KhataFormat.days(b.ageDays)}',
                                  style: AppDesignTypography.bodySm.tnum,
                                ),
                              ],
                            ),
                          ),
                          Text(
                            formatPKR(b.remaining, hideZeroDecimals: true),
                            style: AppDesignTypography.labelMd.tnum,
                          ),
                        ],
                      ),
                    ],
                ],
              ),
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            AppCard(
              padding: const EdgeInsets.all(AppDesignSpacing.md12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Promises & notes',
                    style: AppDesignTypography.labelLg,
                  ),
                  const SizedBox(height: AppDesignSpacing.xs),
                  if (state.loadingFollowups && state.followups.isEmpty)
                    const AppSkeletonBox(width: double.infinity, height: 40)
                  else if (state.followups.isEmpty)
                    Text(
                      'No promises, reminders, or notes yet.',
                      style: AppDesignTypography.bodySm,
                    )
                  else
                    for (final f in state.followups.take(5)) ...[
                      const Divider(
                        height: 12,
                        color: AppDesignColors.borderSubtle,
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppIcon(
                            f.kind == FollowupKind.promise
                                ? AppIcons.promiseClock
                                : f.kind == FollowupKind.reminder
                                ? AppIcons.whatsapp
                                : AppIcons.edit,
                            size: 16,
                            color: AppDesignColors.textSecondary,
                          ),
                          const SizedBox(width: AppDesignSpacing.xs),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  f.kind == FollowupKind.promise &&
                                          f.promiseDate != null
                                      ? KhataUiText.promised(
                                          KhataFormat.day(f.promiseDate!),
                                        )
                                      : f.kind == FollowupKind.reminder
                                      ? 'Reminder sent'
                                      : 'Note',
                                  style: AppDesignTypography.labelMd,
                                ),
                                if (f.message != null && f.message!.isNotEmpty)
                                  Text(
                                    f.message!,
                                    style: AppDesignTypography.bodySm,
                                  ),
                              ],
                            ),
                          ),
                          Text(
                            KhataFormat.ago(f.createdAt),
                            style: AppDesignTypography.bodySm,
                          ),
                        ],
                      ),
                    ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _LedgerRowCard extends StatelessWidget {
  const _LedgerRowCard({
    required this.line,
    this.highlighted = false,
    this.onTap,
    this.onLinkTap,
  });

  final LedgerLine line;
  final bool highlighted;
  final VoidCallback? onTap;
  final VoidCallback? onLinkTap;

  @override
  Widget build(BuildContext context) {
    final amountView = line.amountView;
    final balanceView = line.balanceView;
    final strike = line.isReversed
        ? TextDecoration.lineThrough
        : TextDecoration.none;

    return AppCard(
      onTap: onTap,
      backgroundColor: highlighted
          ? AppDesignColors.primaryTint
          : AppDesignColors.surfaceCard,
      borderColor: highlighted
          ? AppDesignColors.primary
          : AppDesignColors.borderSubtle,
      padding: const EdgeInsets.all(AppDesignSpacing.md12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.typeLabel,
                      style: AppDesignTypography.labelLg.copyWith(
                        decoration: strike,
                        color: line.isReversed
                            ? AppDesignColors.textSecondary
                            : AppDesignColors.textPrimary,
                      ),
                    ),
                    if (line.when != null)
                      Text(
                        KhataFormat.day(line.when!),
                        style: AppDesignTypography.bodySm.tnum,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppDesignSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    amountView.text,
                    style: AppDesignTypography.labelMd
                        .copyWith(
                          decoration: strike,
                          color: line.isReversed
                              ? AppDesignColors.textSecondary
                              : amountView.color,
                        )
                        .tnum,
                  ),
                  if (balanceView != null)
                    Text(
                      balanceView.text,
                      style: AppDesignTypography.bodySm
                          .copyWith(color: balanceView.color)
                          .tnum,
                    ),
                ],
              ),
            ],
          ),
          if (line.detail.isNotEmpty || (line.note?.isNotEmpty ?? false)) ...[
            const SizedBox(height: 4),
            Text(
              [
                if (line.detail.isNotEmpty) line.detail,
                if (line.note?.isNotEmpty ?? false) line.note!,
              ].join(' · '),
              style: AppDesignTypography.bodySm,
            ),
          ],
          if (line.isReversed ||
              line.isReversal ||
              line.pending ||
              line.needsAttention ||
              line.canReverse ||
              line.canReverseEntry) ...[
            const SizedBox(height: AppDesignSpacing.xs),
            Wrap(
              spacing: AppDesignSpacing.xs,
              runSpacing: AppDesignSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (line.isReversed)
                  const AppStatusPill(
                    label: 'Reversed',
                    tone: AppStatusTone.neutral,
                  ),
                if (line.isReversal)
                  const AppStatusPill(
                    label: KhataText.reversalTag,
                    tone: AppStatusTone.info,
                  ),
                if (line.pending)
                  const AppStatusPill(
                    label: 'Not synced yet',
                    tone: AppStatusTone.warning,
                  ),
                if (line.needsAttention)
                  const AppStatusPill(
                    label: 'Needs attention',
                    tone: AppStatusTone.danger,
                  ),
                if (onLinkTap != null)
                  GestureDetector(
                    onTap: onLinkTap,
                    child: Text(
                      line.reversedById != null
                          ? 'View reversal'
                          : 'View original',
                      style: AppDesignTypography.labelSm.copyWith(
                        color: AppDesignColors.primary,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                if (line.canReverse || line.canReverseEntry)
                  Text(
                    'Tap to reverse',
                    style: AppDesignTypography.labelSm.copyWith(
                      color: AppDesignColors.udhaar,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailSkeleton extends StatelessWidget {
  const _DetailSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
      children: const [
        AppSkeletonBox(width: double.infinity, height: 140),
        SizedBox(height: AppDesignSpacing.md12),
        AppSkeletonBox(width: double.infinity, height: 100),
        SizedBox(height: AppDesignSpacing.md12),
        AppSkeletonBox(width: double.infinity, height: 84),
        SizedBox(height: AppDesignSpacing.sm),
        AppSkeletonBox(width: double.infinity, height: 84),
      ],
    );
  }
}
