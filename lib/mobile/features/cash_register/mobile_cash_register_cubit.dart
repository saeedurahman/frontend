import 'package:dartz/dartz.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/data_changes/auto_refresh.dart';
import 'package:frantend/core/data_changes/data_change_bus.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/permissions/permission_keys.dart';
import 'package:frantend/core/permissions/user_access.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/core/utils/decimal_utils.dart';
import 'package:frantend/features/cash_register/data/models/cash_register_model.dart';
import 'package:frantend/features/cash_register/data/models/register_shift_model.dart';
import 'package:frantend/features/cash_register/data/models/shift_summary_model.dart';
import 'package:frantend/features/cash_register/domain/pending_shift_source.dart';
import 'package:frantend/features/cash_register/domain/repositories/cash_register_repository.dart';
import 'package:frantend/features/cash_register/domain/shift_report.dart';
import 'package:frantend/features/cash_register/domain/shift_text.dart';
import 'package:frantend/features/pos/domain/usecases/pos_local_usecases.dart';

/// Opens a shift when the branch has no counter yet (creates one first).
typedef OpenFirstShift = Future<Either<Failure, String>> Function({
  Decimal? openingFloat,
  String? branchId,
});

class MobileCashRegisterState {
  const MobileCashRegisterState({
    this.loading = true,
    this.error,
    this.registers = const [],
    this.myShift,
    this.summary,
    this.summaryError,
    this.otherShifts = const [],
    this.notSynced = false,
    this.refused = const [],
  });

  final bool loading;

  /// Nothing can be shown (the first read failed).
  final String? error;
  final List<CashRegisterModel> registers;
  final RegisterShiftModel? myShift;
  final ShiftSummaryModel? summary;
  final String? summaryError;

  /// Open shifts of other people (managers and owners).
  final List<RegisterShiftModel> otherShifts;

  /// Part of my shift is still waiting to reach the server.
  final bool notSynced;

  /// Cash entries the server would not take, in words.
  final List<String> refused;
}

/// The signed-in user as the register screens need them.
class ShiftUser {
  const ShiftUser({
    required this.id,
    required this.name,
    required this.access,
    this.branchId,
    this.shopName,
  });

  final String id;
  final String name;
  final UserAccess access;

  /// The branch picked on screen.
  final String? branchId;
  final String? shopName;
}

/// Cash Register & Shifts on a phone: the user's own drawer, plus other open
/// drawers for those allowed to see them.
class MobileCashRegisterCubit extends Cubit<MobileCashRegisterState>
    with AutoRefresh<MobileCashRegisterState> {
  MobileCashRegisterCubit({
    required CashRegisterRepository repository,
    required this.user,
    OpenFirstShift? openFirstShift,
    DataChangeBus? dataChanges,
  })  : _repo = repository,
        _openFirstShift = openFirstShift,
        super(const MobileCashRegisterState()) {
    watchData(
      const {
        DataTopic.shifts,
        DataTopic.cashMovements,
        DataTopic.sales,
        DataTopic.returns,
        DataTopic.expenses,
      },
      () => load(quiet: true),
      bus: dataChanges,
    );
  }

  final CashRegisterRepository _repo;
  final OpenFirstShift? _openFirstShift;
  final ShiftUser user;

  // Permissions: keys only, never role names (UserAccess knows the owner).
  bool get canOpen => user.access.can(Perm.shiftsOpen);
  bool get canMoveCash => user.access.can(Perm.shiftsCashMovement);
  bool get canViewAll => user.access.can(Perm.shiftsView);
  bool get hasAccess =>
      canViewAll || canOpen || user.access.can(Perm.shiftsClose);

  /// Everyone sees their own closed shifts; `shifts.view` sees the branch's.
  bool get hasHistory => canViewAll || _repo is OwnShiftSource;

  Future<Either<Failure, List<RegisterShiftModel>>> ownClosedShifts() =>
      (_repo as OwnShiftSource).ownClosedShifts();

  Future<List<String>> _refused({String? shiftId}) async {
    final repo = _repo;
    if (repo is! PendingShiftSource) return const [];
    final refused =
        await (repo as PendingShiftSource).refusedMovements(shiftId: shiftId);
    return [
      for (final m in refused)
        ShiftText.refused(
          cashIn: m.cashIn,
          money: formatPKR(DecimalUtils.parse(m.amount)),
          reason: m.reason,
        ),
    ];
  }

  /// Your own drawer, or anybody's with `shifts.manage` (the server's rule).
  bool canClose(RegisterShiftModel shift) =>
      user.access.can(Perm.shiftsClose) &&
      (shift.openedBy == user.id || user.access.can(Perm.shiftsManage));

  Future<void> load({bool quiet = false}) async {
    final read = beginRead();
    if (!quiet) {
      emit(MobileCashRegisterState(
        registers: state.registers,
        myShift: state.myShift,
        summary: state.summary,
        otherShifts: state.otherShifts,
        notSynced: state.notSynced,
        refused: state.refused,
      ));
    }
    final registers = (await _repo.getRegisters(branchId: user.branchId))
        .fold((_) => state.registers, (r) => r);
    final mine = await _repo.getMyActiveShift();
    if (isStale(read)) return;
    final failure = mine.fold((f) => f, (_) => null);
    if (failure != null) {
      emit(MobileCashRegisterState(
        loading: false,
        error: state.myShift == null ? failure.message : null,
        registers: registers,
        myShift: state.myShift,
        summary: state.summary,
        summaryError: failure.message,
        otherShifts: state.otherShifts,
      ));
      return;
    }
    final shift = mine.fold((_) => null, (s) => s);

    ShiftSummaryModel? summary;
    String? summaryError;
    var notSynced = false;
    if (shift != null) {
      (await _repo.getShiftSummary(shift.id)).fold(
        (f) => summaryError = f.message,
        (s) => summary = s,
      );
      notSynced = await _unsent(shift.id);
    }

    var others = const <RegisterShiftModel>[];
    if (canViewAll) {
      others = (await _repo.getShifts(branchId: user.branchId, status: 'open'))
          .fold(
        (_) => state.otherShifts,
        (list) => [
          for (final s in list)
            if (s.id != shift?.id && s.openedBy != user.id) s,
        ],
      );
    }
    final refused = await _refused();
    if (isStale(read)) return;
    emit(MobileCashRegisterState(
      loading: false,
      refused: refused,
      registers: registers,
      myShift: shift,
      summary: summary,
      summaryError: summaryError,
      otherShifts: others,
      notSynced: notSynced,
    ));
  }

  Future<bool> _unsent(String shiftId) async {
    final repo = _repo;
    return repo is PendingShiftSource &&
        await (repo as PendingShiftSource).hasUnsentWork(shiftId);
  }

  String? registerName(RegisterShiftModel shift) {
    if (shift.register?.name != null) return shift.register!.name;
    for (final r in state.registers) {
      if (r.id == shift.cashRegisterId) return r.name;
    }
    return null;
  }

  String openedByName(RegisterShiftModel shift) =>
      shift.openedByName ??
      (shift.openedBy == user.id ? user.name : ShiftText.unknownUser);

  /// Opens a shift. [error] carries the real reason; [adopted] is true when
  /// the user already had one open (another device, the demo) and it is shown.
  Future<({String? error, bool adopted})> openShift({
    String? registerId,
    required Decimal openingFloat,
    String? notes,
  }) async {
    if (!canOpen) return (error: ShiftText.noAccess, adopted: false);
    final id = registerId ??
        state.registers.where((r) => r.isActive).map((r) => r.id).firstOrNull;
    Failure? failure;
    var adopted = false;
    if (id == null) {
      final opener = _openFirstShift;
      if (opener == null) {
        return (error: 'This branch has no cash counter yet.', adopted: false);
      }
      final result = await opener(
        openingFloat: openingFloat,
        branchId: user.branchId,
      );
      result.fold((f) => failure = f, (_) {});
    } else {
      final startedAt = DateTime.now().toUtc();
      final result = await _repo.openShift(
        ShiftPolicy.openBody(
          registerId: id,
          openingFloat: openingFloat,
          notes: notes,
        ),
      );
      result.fold((f) => failure = f, (shift) {
        final opened = DateTime.tryParse(shift.openedAt ?? '');
        adopted = opened != null &&
            opened.isBefore(startedAt.subtract(const Duration(minutes: 1)));
      });
    }
    if (failure != null) return (error: failure!.message, adopted: false);
    await load(quiet: true);
    return (error: null, adopted: adopted);
  }

  /// Cash put in or taken out by hand. Returns the reason it was refused.
  Future<String?> addMovement({
    required bool cashIn,
    required Decimal amount,
    required String reason,
  }) async {
    final shift = state.myShift;
    if (shift == null) return 'Open a shift first.';
    if (!canMoveCash) return ShiftText.noAccess;
    if (amount <= Decimal.zero) return ShiftText.amountRequired;
    if (reason.trim().isEmpty) return ShiftText.reasonRequired;
    final result = await _repo.addCashMovement(
      shift.id,
      cashIn: cashIn,
      amount: DecimalUtils.format(amount),
      reason: reason.trim(),
    );
    final error = result.fold((f) => f.message, (_) => null);
    if (error == null) await load(quiet: true);
    return error;
  }

  /// Closes [shift] with the counted cash. Works offline for your own shift.
  Future<Either<Failure, ShiftSummaryModel>> closeShift(
    RegisterShiftModel shift, {
    required Decimal counted,
    String? notes,
  }) async {
    if (!canClose(shift)) {
      return const Left(ValidationFailure(
        'Only the person who opened this shift or a manager can close it.',
      ));
    }
    final result = await _repo.closeShift(
      shift.id,
      actualCash: DecimalUtils.format(counted),
      notes: notes?.trim(),
    );
    if (result.isRight()) await load(quiet: true);
    return result;
  }

  /// The closing summary of [shift], ready to show, print or send.
  Future<Either<Failure, ShiftReport>> report(RegisterShiftModel shift) async {
    // The freshest record: who closed it and when.
    final current = (await _repo.getShiftById(shift.id))
        .fold((_) => shift, (s) => s);
    final summary = await _repo.getShiftSummary(shift.id);
    final notSynced = await _unsent(shift.id);
    final refused = await _refused(shiftId: shift.id);
    return summary.map((s) {
      final closedHere = current.closedBy == user.id ||
          (current.closedBy == null && notSynced);
      return ShiftReport(
        shift: current.copyWith(
          openedByName: current.openedByName ?? shift.openedByName,
          closedByName: current.closedByName ?? shift.closedByName,
          notes: current.notes ?? shift.notes,
        ),
        summary: s,
        openedByName: openedByName(current),
        closedByName: current.closedByName ??
            shift.closedByName ??
            (closedHere ? user.name : null),
        shopName: user.shopName,
        registerName: registerName(current) ?? registerName(shift),
        notSynced: notSynced,
        refused: refused,
      );
    });
  }
}
