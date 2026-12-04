import 'package:dartz/dartz.dart' hide State;
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/features/auth/data/models/user_model.dart';
import 'package:frantend/features/khata/data/khata_remote_datasource.dart';
import 'package:frantend/features/khata/data/khata_repository.dart';
import 'package:frantend/features/khata/data/models/khata_p1_models.dart';
import 'package:frantend/features/khata/presentation/cubit/khata_hub_cubit.dart';
import 'package:frantend/mobile/features/khata/mobile_khata_hub_view.dart';
import 'package:frantend/mobile/shell/mobile_shell_page.dart';

/// Debug-only preview of M3-S1 Khata Hub inside [MobileShellPage] for
/// on-device A3.1 screenshots. Never exposed in release builds.
class M3S1DebugKhataPreview extends StatefulWidget {
  const M3S1DebugKhataPreview({super.key});

  @override
  State<M3S1DebugKhataPreview> createState() => _M3S1DebugKhataPreviewState();
}

class _M3S1DebugKhataPreviewState extends State<M3S1DebugKhataPreview> {
  late final KhataHubCubit _cubit;

  @override
  void initState() {
    super.initState();
    _cubit = KhataHubCubit(_PreviewKhataRepo());
    _cubit.load();
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: MobileShellPage(
        accessOverride: const UserAccess(
          role: 'owner',
          roles: ['owner'],
          permissionKeys: [
            Perm.productsView,
            Perm.salesCreate,
            Perm.salesView,
            Perm.khataView,
            Perm.reportsView,
            Perm.notificationsView,
          ],
        ),
        userOverride: const UserModel(
          id: 'u1',
          businessId: 'b1',
          name: 'Saeed',
          phone: '+923001234567',
          role: 'owner',
          businessSlug: 'Sehat Pharmacy',
        ),
        khataHubCubit: _cubit,
      ),
    );
  }
}

/// Standalone Khata-tab-only debug preview so screenshots open straight on
/// the Khata tab without extra navigation taps.
class M3S1DebugKhataTabOnly extends StatefulWidget {
  const M3S1DebugKhataTabOnly({super.key, this.offline = false});

  final bool offline;

  @override
  State<M3S1DebugKhataTabOnly> createState() => _M3S1DebugKhataTabOnlyState();
}

class _M3S1DebugKhataTabOnlyState extends State<M3S1DebugKhataTabOnly> {
  late final KhataHubCubit _cubit;

  @override
  void initState() {
    super.initState();
    _cubit = KhataHubCubit(_PreviewKhataRepo(offline: widget.offline));
    _cubit.load();
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: MobileKhataHubView(
          cubit: _cubit,
          autoLoad: false,
        ),
      ),
    );
  }
}

class _PreviewKhataRepo implements KhataRepository {
  _PreviewKhataRepo({this.offline = false});
  final bool offline;

  @override
  Future<Either<Failure, KhataData<KhataOverview>>> overview({
    String? branchId, bool deviceOnly = false,
  }) async {
    return Right(
      KhataData(
        KhataOverview(
          receivable: KhataSide(
            total: Decimal.parse('48500'),
            count: 3,
            buckets: AgingBuckets({
              AgeBucket.upTo30: Decimal.parse('18000'),
              AgeBucket.upTo60: Decimal.parse('14000'),
              AgeBucket.upTo90: Decimal.parse('9500'),
              AgeBucket.over90: Decimal.parse('7000'),
            }),
          ),
          payable: KhataSide(
            total: Decimal.parse('32000'),
            count: 2,
            buckets: AgingBuckets({
              AgeBucket.upTo30: Decimal.parse('20000'),
              AgeBucket.upTo60: Decimal.parse('12000'),
            }),
          ),
        ),
        offline: offline,
        asOf: offline ? DateTime(2026, 12, 1, 10, 42) : null,
      ),
    );
  }

  @override
  Future<Either<Failure, KhataData<HubPage>>> hub(
    HubQuery query, {
    int skip = 0,
    int limit = 50,
    bool deviceOnly = false,
  }) async {
    final now = DateTime.now();
    final customerRows = [
      HubRow(
        id: 'c1',
        name: 'Zahid Medical Store',
        phone: '0300-4128910',
        balanceOwed: Decimal.parse('24500'),
        oldestAgeDays: 95,
        lastReminderAt: now.subtract(const Duration(days: 2)),
        promiseDate: now.add(const Duration(days: 2)),
      ),
      HubRow(
        id: 'c2',
        name: 'Al-Madina Pharmacy',
        phone: '0321-7788990',
        balanceOwed: Decimal.parse('14500'),
        oldestAgeDays: 42,
        promiseDate: now.subtract(const Duration(days: 1)),
      ),
      HubRow(
        id: 'c3',
        name: 'Bilal Traders',
        phone: '0333-1122334',
        balanceOwed: Decimal.parse('9500'),
        oldestAgeDays: 14,
      ),
    ];
    final supplierRows = [
      HubRow(
        id: 's1',
        name: 'Al-Noor Pharma Distributors',
        phone: '042-35761234',
        balanceOwed: Decimal.parse('20000'),
        oldestAgeDays: 22,
      ),
      HubRow(
        id: 's2',
        name: 'Crescent Medicos',
        phone: '0301-8899001',
        balanceOwed: Decimal.parse('12000'),
        oldestAgeDays: 48,
      ),
    ];

    var rows = query.party.isCustomer ? customerRows : supplierRows;
    if (query.bucket != null) {
      rows = rows
          .where((r) => AgeBucket.of(r.oldestAgeDays) == query.bucket)
          .toList();
    }
    if (query.search.trim().isNotEmpty) {
      final q = query.search.trim().toLowerCase();
      rows = rows
          .where(
            (r) =>
                r.name.toLowerCase().contains(q) ||
                (r.phone?.toLowerCase().contains(q) ?? false),
          )
          .toList();
    }
    if (query.sort == HubSort.age) {
      rows.sort((a, b) => b.oldestAgeDays.compareTo(a.oldestAgeDays));
    } else if (query.sort == HubSort.name) {
      rows.sort((a, b) => a.name.compareTo(b.name));
    }

    return Right(
      KhataData(
        HubPage(
          items: rows,
          total: rows.length,
          partyCount: rows.length,
          balanceOwed: rows.fold(Decimal.zero, (s, r) => s + r.balanceOwed),
          buckets: AgingBuckets.empty,
        ),
        offline: offline,
        asOf: offline ? DateTime(2026, 12, 1, 10, 42) : null,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
