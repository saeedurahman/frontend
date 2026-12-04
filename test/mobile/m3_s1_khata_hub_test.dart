import 'package:dartz/dartz.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/features/auth/data/models/user_model.dart';
import 'package:frantend/features/khata/data/khata_remote_datasource.dart';
import 'package:frantend/features/khata/data/khata_repository.dart';
import 'package:frantend/features/khata/data/models/khata_p1_models.dart';
import 'package:frantend/features/khata/domain/text/khata_ui_text.dart';
import 'package:frantend/features/khata/presentation/cubit/khata_hub_cubit.dart';
import 'package:frantend/mobile/features/khata/mobile_khata_hub_view.dart';
import 'package:frantend/mobile/shell/mobile_shell_page.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

class _FakeKhataRepo implements KhataRepository {
  _FakeKhataRepo({
    this.offline = false,
    this.failWithOfflineEmpty = false,
    this.failWithServer = false,
  });

  final bool offline;
  final bool failWithOfflineEmpty;
  final bool failWithServer;

  @override
  Future<Either<Failure, KhataData<KhataOverview>>> overview({
    String? branchId, bool deviceOnly = false,
  }) async {
    if (failWithOfflineEmpty) {
      return const Left(NetworkFailure('No internet'));
    }
    if (failWithServer) {
      return const Left(ServerFailure('Server down'));
    }
    return Right(
      KhataData(
        KhataOverview(
          receivable: KhataSide(
            total: Decimal.parse('39000'),
            count: 2,
            buckets: AgingBuckets({
              AgeBucket.upTo30: Decimal.parse('14500'),
              AgeBucket.over90: Decimal.parse('24500'),
            }),
          ),
          payable: KhataSide(
            total: Decimal.parse('20000'),
            count: 1,
            buckets: AgingBuckets({AgeBucket.upTo30: Decimal.parse('20000')}),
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
    if (failWithOfflineEmpty) {
      return const Left(NetworkFailure('No internet'));
    }
    if (failWithServer) {
      return const Left(ServerFailure('Server down'));
    }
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
        oldestAgeDays: 22,
      ),
    ];
    final supplierRows = [
      HubRow(
        id: 's1',
        name: 'Al-Noor Pharma',
        phone: '042-35761234',
        balanceOwed: Decimal.parse('20000'),
        oldestAgeDays: 18,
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
          .where((r) => r.name.toLowerCase().contains(q))
          .toList();
    }
    if (query.sort == HubSort.name) {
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

Widget _wrap(
  Widget child, {
  double width = 390,
  double height = 844,
  double textScale = 1.0,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: Size(width, height),
      textScaler: TextScaler.linear(textScale),
    ),
    child: MaterialApp(
      theme: AppMobileTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Khata Hub renders summary cards, aging bars, chips, filters, sort & offline as-of', (
    tester,
  ) async {
    final cubit = KhataHubCubit(_FakeKhataRepo(offline: true));
    await cubit.load();

    await tester.pumpWidget(
      _wrap(MobileKhataHubView(cubit: cubit, autoLoad: false)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppAgingBar), findsNWidgets(2));
    expect(find.textContaining('Offline · as of'), findsOneWidget);
    expect(find.text('Zahid Medical Store'), findsOneWidget);
    expect(find.text('Oldest bill 95 days'), findsOneWidget);
    expect(find.text('Reminded 2 days ago'), findsOneWidget);
    expect(find.text('Receive'), findsWidgets);
    expect(find.text('Remind'), findsWidgets);

    // Filter by 90+ days bucket
    await tester.tap(find.text('90+ days'));
    await tester.pumpAndSettle();
    expect(find.text('Zahid Medical Store'), findsOneWidget);
    expect(find.text('Al-Madina Pharmacy'), findsNothing);

    // Switch to To pay tab
    await tester.tap(find.text('To pay').last);
    await tester.pumpAndSettle();
    expect(find.text('Al-Noor Pharma'), findsOneWidget);
    expect(find.text('Pay'), findsOneWidget);

    await cubit.close();
  });

  testWidgets('Khata Hub handles offline-no-copy and server error retry states', (
    tester,
  ) async {
    final offlineCubit = KhataHubCubit(_FakeKhataRepo(failWithOfflineEmpty: true));
    await offlineCubit.load();
    await tester.pumpWidget(
      _wrap(MobileKhataHubView(cubit: offlineCubit, autoLoad: false)),
    );
    await tester.pumpAndSettle();
    expect(find.text(HubText.offlineNoCopy), findsOneWidget);
    await offlineCubit.close();

    final errCubit = KhataHubCubit(_FakeKhataRepo(failWithServer: true));
    await errCubit.load();
    await tester.pumpWidget(
      _wrap(MobileKhataHubView(cubit: errCubit, autoLoad: false)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AppErrorState), findsOneWidget);
    await errCubit.close();
  });

  testWidgets('Khata tab is accessible directly from bottom nav without Dashboard permission', (
    tester,
  ) async {
    final cubit = KhataHubCubit(_FakeKhataRepo());
    await cubit.load();

    await tester.pumpWidget(
      _wrap(
        MobileShellPage(
          accessOverride: const UserAccess(
            role: 'manager',
            roles: ['manager'],
            permissionKeys: [Perm.productsView, Perm.salesCreate, Perm.khataView],
          ),
          userOverride: const UserModel(
            id: 'u1',
            businessId: 'b1',
            name: 'Manager',
            phone: '+923001234567',
            role: 'manager',
          ),
          khataHubCubit: cubit,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Dashboard is not in bottom nav, Khata is directly tappable.
    expect(find.text('Dashboard'), findsNothing);
    await tester.tap(find.text('Khata').last);
    await tester.pumpAndSettle();

    expect(find.text('Zahid Medical Store'), findsOneWidget);
    await cubit.close();
  });

  testWidgets('Khata Hub has zero RenderFlex overflow at 355..412dp x 1.0/1.3x', (
    tester,
  ) async {
    for (final width in [355.0, 360.0, 390.0, 412.0]) {
      for (final scale in [1.0, 1.3]) {
        final cubit = KhataHubCubit(_FakeKhataRepo(offline: true));
        await cubit.load();
        await tester.pumpWidget(
          _wrap(
            MobileKhataHubView(cubit: cubit, autoLoad: false),
            width: width,
            textScale: scale,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await cubit.close();
      }
    }
  });
}
