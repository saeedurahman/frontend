// M6-1: permission gating, the one primary action per screen, keyboard-safe
// sheets and no overflow at 355/360/390/412 dp x 1.0/1.3.

import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/data_changes/data_change_bus.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/localization/app_localizations.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/platform/file_share_service.dart';
import 'package:frantend/core/platform/url_launcher_service.dart';
import 'package:frantend/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:frantend/features/auth/data/models/user_model.dart';
import 'package:frantend/features/cash_register/data/models/cash_register_model.dart';
import 'package:frantend/features/cash_register/data/models/register_shift_model.dart';
import 'package:frantend/features/cash_register/data/models/shift_cash_movement.dart';
import 'package:frantend/features/cash_register/data/models/shift_summary_model.dart';
import 'package:frantend/features/cash_register/domain/pending_shift_source.dart';
import 'package:frantend/features/cash_register/domain/repositories/cash_register_repository.dart';
import 'package:frantend/features/cash_register/domain/shift_report.dart';
import 'package:frantend/features/cash_register/domain/shift_report_pdf.dart';
import 'package:frantend/features/cash_register/domain/shift_text.dart';
import 'package:frantend/features/cash_register/domain/usecases/cash_register_usecases.dart';
import 'package:frantend/features/cash_register/presentation/cubit/shift_history_cubit.dart';
import 'package:frantend/mobile/features/cash_register/mobile_cash_register_cubit.dart';
import 'package:frantend/mobile/features/cash_register/mobile_shift_summary_page.dart';
import 'package:frantend/mobile/features/cash_register/mobile_cash_register_page.dart';
import 'package:frantend/mobile/shell/mobile_access_map.dart';

const _mine = RegisterShiftModel(
  id: 'sh-1',
  cashRegisterId: 'reg-1',
  openedBy: 'me',
  openedByName: 'Ayesha Cashier',
  openingFloat: '5000.00',
  openedAt: '2026-12-07T04:00:00Z',
);

const _theirs = RegisterShiftModel(
  id: 'sh-2',
  cashRegisterId: 'reg-2',
  openedBy: 'other',
  openedByName: 'Muhammad Bilal Chaudhry',
  openingFloat: '2000.00',
  openedAt: '2026-12-07T05:00:00Z',
);

const _summary = ShiftSummaryModel(
  shiftId: 'sh-1',
  status: 'open',
  openingFloat: '5000.00',
  totalCashSales: '1245300.50',
  totalCardSales: '8200.00',
  totalWalletSales: '1500.00',
  creditSales: '900.00',
  totalReturns: '300.00',
  totalCashIn: '2000.00',
  totalCashOut: '1500.00',
  totalExpenses: '450.00',
  expectedCash: '1250050.50',
  cashMovements: [
    ShiftCashMovement(
      id: 'm1',
      type: 'cash_out',
      amount: '1500.00',
      source: 'manual',
      notes: 'Owner took cash for the bank deposit this afternoon',
      time: '2026-12-07T07:00:00Z',
    ),
  ],
);

class _Repo implements CashRegisterRepository {
  _Repo({this.open = true});

  bool open;
  final closes = <String>[];
  final moves = <String>[];
  var listedShifts = 0;

  @override
  Future<Either<Failure, List<CashRegisterModel>>> getRegisters({
    String? branchId,
  }) async =>
      const Right([
        CashRegisterModel(id: 'reg-1', branchId: 'b', name: 'Front counter'),
        CashRegisterModel(id: 'reg-2', branchId: 'b', name: 'Back counter'),
      ]);

  @override
  Future<Either<Failure, RegisterShiftModel?>> getMyActiveShift() async =>
      Right(open ? _mine : null);

  @override
  Future<Either<Failure, List<RegisterShiftModel>>> getShifts({
    String? branchId,
    String? registerId,
    String? status,
    int skip = 0,
    int limit = 50,
  }) async {
    listedShifts++;
    if (status == 'open') return const Right([_theirs]);
    return Right([
      _theirs.copyWith(
        status: 'closed',
        closedByName: 'Ayesha Cashier',
        cashDifference: '-250.00',
      ),
    ]);
  }

  @override
  Future<Either<Failure, RegisterShiftModel>> getShiftById(String id) async =>
      Right(id == _mine.id ? _mine : _theirs);

  @override
  Future<Either<Failure, ShiftSummaryModel>> getShiftSummary(String id) async =>
      const Right(_summary);

  @override
  Future<Either<Failure, ShiftSummaryModel>> closeShift(
    String shiftId, {
    required String actualCash,
    String? notes,
  }) async {
    closes.add('$shiftId:$actualCash');
    open = false;
    return const Right(_summary);
  }

  @override
  Future<Either<Failure, ShiftCashMovement>> addCashMovement(
    String shiftId, {
    required bool cashIn,
    required String amount,
    required String reason,
  }) async {
    moves.add('${cashIn ? 'in' : 'out'}:$amount:$reason');
    return Right(ShiftCashMovement(
      id: 'x',
      type: cashIn ? 'cash_in' : 'cash_out',
      amount: amount,
      source: 'manual',
    ));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A repository that also knows the user's own history and refused entries.
class _OwnRepo extends _Repo implements OwnShiftSource, PendingShiftSource {
  var ownReads = 0;

  @override
  Future<Either<Failure, List<RegisterShiftModel>>> ownClosedShifts({
    int limit = 10,
  }) async {
    ownReads++;
    return Right([
      _mine.copyWith(status: 'closed', cashDifference: '-50.00'),
    ]);
  }

  @override
  Future<bool> hasUnsentWork(String shiftId) async => false;

  @override
  Future<List<RefusedMovement>> refusedMovements({String? shiftId}) async =>
      const [
        RefusedMovement(
          cashIn: false,
          amount: '1250000.00',
          reason: 'The shift was already closed when this cash moved. '
              'Record it in your open shift.',
        ),
      ];
}

class _Share extends Fake implements FileShareService {}

class _Launcher extends Fake implements UrlLauncherService {}

class _Auth extends Fake implements AuthLocalDataSource {
  @override
  Future<UserModel?> getCachedUser() async => const UserModel(
        id: 'me',
        name: 'Ayesha Cashier',
        role: 'owner',
        branchId: 'b',
      );
}

const _cashier = UserAccess(
  role: 'cashier',
  permissionKeys: [
    Perm.shiftsOpen,
    Perm.shiftsClose,
    Perm.shiftsCashMovement,
  ],
);
const _owner = UserAccess(role: 'owner');

MobileCashRegisterCubit _cubit(_Repo repo, UserAccess access) =>
    MobileCashRegisterCubit(
      repository: repo,
      dataChanges: DataChangeBus(),
      user: ShiftUser(
        id: 'me',
        name: 'Ayesha Cashier',
        access: access,
        branchId: 'b',
        shopName: 'Sehat Pharmacy',
      ),
    );

Future<void> _pump(
  WidgetTester tester,
  MobileCashRegisterCubit cubit, {
  double width = 360,
  double scale = 1.0,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 780);
  addTearDown(tester.view.reset);
  final repo = _Repo();
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: AppMobileTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: MobileCashRegisterPage(
        cubit: cubit,
        share: _Share(),
        launcher: _Launcher(),
        historyCubit: () => ShiftHistoryCubit(
          getShiftsUseCase: GetRegisterShiftsUseCase(repo),
          getRegistersUseCase: GetCashRegistersUseCase(repo),
          authLocalDataSource: _Auth(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('a cashier without shifts.view still finds the cash register', () {
    expect(
      MobileAccessMap.visibleMoreActionsFor(_cashier),
      contains(MobileMoreAction.cashRegister),
    );
    expect(
      MobileAccessMap.visibleMoreActionsFor(
        const UserAccess(role: 'x', permissionKeys: [Perm.salesView]),
      ),
      isNot(contains(MobileMoreAction.cashRegister)),
    );
  });

  testWidgets('cashier: own drawer only, no history, no other shifts',
      (tester) async {
    final repo = _Repo();
    final cubit = _cubit(repo, _cashier);
    addTearDown(cubit.close);
    await _pump(tester, cubit);

    expect(find.text('Rs. 1,250,050.50'), findsWidgets);
    expect(find.byKey(const Key('shift-history')), findsNothing);
    expect(find.text(ShiftText.otherShifts), findsNothing);
    expect(repo.listedShifts, 0);
    expect(find.byKey(const Key('close-shift')), findsOneWidget);
    expect(find.byKey(const Key('cash-in')), findsOneWidget);
    expect(cubit.canClose(_theirs), isFalse);

    final refused = await cubit.closeShift(_theirs, counted: Decimal.one);
    expect(refused.isLeft(), isTrue);
    expect(repo.closes, isEmpty);
  });

  testWidgets('cashier: own closed shifts and refused entries, at 355 x 1.3',
      (tester) async {
    final repo = _OwnRepo();
    final cubit = _cubit(repo, _cashier);
    addTearDown(cubit.close);
    await _pump(tester, cubit, width: 355, scale: 1.3);

    expect(find.textContaining('was not saved'), findsOneWidget);
    await tester.tap(find.byKey(const Key('shift-history')));
    await tester.pumpAndSettle();
    expect(repo.ownReads, 1);
    expect(repo.listedShifts, 0);
    expect(find.text('Rs. 50.00 short'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('owner sees history and other drawers, and may close them',
      (tester) async {
    final cubit = _cubit(_Repo(), _owner);
    addTearDown(cubit.close);
    await _pump(tester, cubit);

    expect(find.byKey(const Key('shift-history')), findsOneWidget);
    expect(cubit.state.otherShifts.single.id, 'sh-2');
    expect(cubit.canClose(_theirs), isTrue);
  });

  testWidgets('no shifts.open: no open button; no shifts.cash_movement: none',
      (tester) async {
    final cubit = _cubit(
      _Repo(open: false),
      const UserAccess(role: 'x', permissionKeys: [Perm.shiftsClose]),
    );
    addTearDown(cubit.close);
    await _pump(tester, cubit);

    expect(find.text(ShiftText.noShiftNoPermission), findsOneWidget);
    expect(find.text(ShiftText.openShift), findsNothing);
    expect(cubit.canMoveCash, isFalse);
  });

  testWidgets('cash out needs a reason, then saves; keyboard-safe',
      (tester) async {
    final repo = _Repo();
    final cubit = _cubit(repo, _cashier);
    addTearDown(cubit.close);
    await _pump(tester, cubit, scale: 1.3);

    await tester.tap(find.byKey(const Key('cash-out')));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('cash-movement-amount')),
        matching: find.byType(TextField),
      ),
      '500',
    );
    final save = find.byKey(const Key('cash-movement-submit'));
    // The button is above the keyboard.
    expect(tester.getBottomLeft(save).dy, lessThanOrEqualTo(780 - 320));
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text(ShiftText.reasonRequired), findsOneWidget);
    expect(repo.moves, isEmpty);

    // The quick reasons scroll inside the sheet while the keyboard is up.
    await tester.ensureVisible(find.text('Moved to bank'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Moved to bank'));
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(repo.moves, ['out:500.00:Moved to bank']);
  });

  testWidgets('close shift: count, difference, confirm, closing summary',
      (tester) async {
    final repo = _Repo();
    final cubit = _cubit(repo, _cashier);
    addTearDown(cubit.close);
    await _pump(tester, cubit);

    await tester.tap(find.byKey(const Key('close-shift')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('close-shift-submit')));
    await tester.pumpAndSettle();
    expect(find.text(ShiftText.countRequired), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('close-shift-counted')),
        matching: find.byType(TextField),
      ),
      '1250000',
    );
    await tester.pumpAndSettle();
    expect(find.text('Rs. 50.50 short'), findsOneWidget);

    await tester.tap(find.byKey(const Key('close-shift-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Count again'), findsOneWidget);
    await tester.tap(find.text(ShiftText.closeShift).last);
    await tester.pumpAndSettle();

    expect(repo.closes.single, startsWith('sh-1:1250000'));
    expect(find.byKey(const Key('shift-share-pdf')), findsOneWidget);
    expect(find.byKey(const Key('shift-share-text')), findsOneWidget);
  });

  for (final width in [355.0, 360.0, 390.0, 412.0]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('no overflow at $width dp x $scale', (tester) async {
        final cubit = _cubit(_Repo(), _owner);
        addTearDown(cubit.close);
        await _pump(tester, cubit, width: width, scale: scale);

        Future<void> scrollAll() async {
          final list = find.byType(ListView).last;
          for (var i = 0; i < 8; i++) {
            await tester.drag(list, const Offset(0, -400));
            await tester.pump();
          }
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        Future<void> back() async {
          tester.state<NavigatorState>(find.byType(Navigator)).pop();
          await tester.pumpAndSettle();
        }

        // Close page.
        await tester.tap(find.byKey(const Key('close-shift')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).first, '9');
        await tester.pumpAndSettle();
        await scrollAll();
        await back();

        // Cash sheet.
        await tester.tap(find.byKey(const Key('cash-in')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await back();

        // History, then a summary from it.
        await tester.tap(find.byKey(const Key('shift-history')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.textContaining('short'));
        await tester.pumpAndSettle();
        await scrollAll();
        await back();
        await back();

        // Home to the bottom.
        await scrollAll();
      });
    }
  }

  testWidgets('empty home and open sheet fit 355 dp x 1.3', (tester) async {
    final cubit = _cubit(_Repo(open: false), _owner);
    addTearDown(cubit.close);
    await _pump(tester, cubit, width: 355, scale: 1.3);
    await tester.tap(find.text(ShiftText.openShift));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.getBottomLeft(find.byKey(const Key('open-shift-submit'))).dy,
      lessThanOrEqualTo(780 - 320),
    );
  });

  testWidgets('an open summary re-reads when the shift reaches the server',
      (tester) async {
    final bus = DataChangeBus();
    var synced = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppMobileTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MobileShiftSummaryPage(
          share: _Share(),
          launcher: _Launcher(),
          dataChanges: bus,
          load: () async => Right(
            ShiftReport(
              shift: _mine,
              summary: _summary,
              openedByName: 'Ayesha',
              notSynced: !synced,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(ShiftText.notSynced), findsOneWidget);

    synced = true;
    bus.publish({DataTopic.shifts});
    await tester.pumpAndSettle();
    expect(find.text(ShiftText.notSynced), findsNothing);
  });

  TestWidgetsFlutterBinding.ensureInitialized();

  test('the PDF and the message carry the same figures', () async {
    final report = ShiftReport(
      shift: _mine.copyWith(status: 'closed', closedAt: '2026-12-07T13:00:00Z'),
      summary: _summary.copyWith(
        status: 'closed',
        actualCash: '1250000.00',
        cashDifference: '-50.50',
      ),
      openedByName: 'Ayesha',
      closedByName: 'Ayesha',
      shopName: 'Sehat Pharmacy',
    );
    final text = report.plainText;
    expect(text, contains('Rs. 1,250,050.50'));
    expect(text, contains('Rs. 50.50 short'));
    expect(text, contains('Credit given (udhaar): Rs. 900.00'));
    final bytes = await ShiftReportPdf.render(report);
    expect(String.fromCharCodes(Uint8List.sublistView(bytes, 0, 4)), '%PDF');
  });
}
