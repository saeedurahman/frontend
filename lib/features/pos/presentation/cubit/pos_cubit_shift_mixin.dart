part of 'pos_cubit.dart';

mixin PosCubitShiftMixin on PosCubitBase {
  Future<void> checkActiveShift() async {
    _safeEmit(state.patch(isCheckingShift: true, registersError: null));
    final branchId = state.branchId;

    if (branchId == null) {
      _safeEmit(state.patch(
        isCheckingShift: false,
        registersError:
            'Branch not configured for your account. Please re-login.',
      ));
      return;
    }

    final registersResult = await _getRegisters(branchId: branchId);
    final shiftResult = await _getMyActiveShift();
    if (isClosed) return;

    await registersResult.fold(
      (Failure failure) async {
        _safeEmit(state.patch(
          isCheckingShift: false,
          registersError: failure.message,
        ));
      },
      (List<CashRegisterModel> registers) async {
        await shiftResult.fold(
          (Failure failure) async {
            _safeEmit(state.patch(
              registers: registers,
              isCheckingShift: false,
              activeShift: null,
              registersError: failure.message,
            ));
          },
          (RegisterShiftModel? shift) async {
            ShiftSummaryModel? summary;
            String? summaryError;
            if (shift != null) {
              final summaryResult = await _getShiftSummary(shift.id);
              if (isClosed) return;
              summaryResult.fold(
                (failure) => summaryError = failure.message,
                (s) => summary = s,
              );
            }

            final selectedRegisterId = shift?.cashRegisterId ??
                state.selectedRegisterId ??
                (registers.isNotEmpty ? registers.first.id : null);

            _safeEmit(state.patch(
              registers: registers,
              selectedRegisterId: selectedRegisterId,
              activeShift: shift,
              shiftSummary: summary,
              shiftSummaryError: summaryError,
              isCheckingShift: false,
              registersError: null,
            ));
          },
        );
      },
    );
  }

  Future<bool> createDefaultRegister({String name = 'Main Counter'}) async {
    final branchId = state.branchId;
    if (branchId == null) return false;

    _safeEmit(state.patch(isCreatingRegister: true, registersError: null));
    final result = await _createRegister({
      'name': name,
      'branch_id': branchId,
    });
    if (isClosed) return false;

    return result.fold(
      (failure) {
        _safeEmit(state.patch(
          isCreatingRegister: false,
          registersError: failure.message,
        ));
        return false;
      },
      (register) {
        _safeEmit(state.patch(
          registers: [register],
          selectedRegisterId: register.id,
          isCreatingRegister: false,
        ));
        return true;
      },
    );
  }

  Future<void> refreshShiftSummary() async {
    final shift = state.activeShift;
    if (shift == null) return;
    final result = await _getShiftSummary(shift.id);
    if (isClosed) return;
    result.fold(
      (failure) => _safeEmit(
        state.patch(shiftSummaryError: failure.message),
      ),
      (summary) => _safeEmit(
        state.patch(shiftSummary: summary, shiftSummaryError: null),
      ),
    );
  }

  /// Shift data changed (a pull brought the user's shifts, a shift was
  /// adopted from the server, or closed elsewhere): the till follows without
  /// a spinner. Nothing happens while a shift is being checked or opened, or
  /// a sale is being saved.
  Future<void> recheckShiftQuietly() async {
    if (state.isCheckingShift || state.isOpeningShift || state.isSubmittingSale) {
      return;
    }
    final result = await _getMyActiveShift();
    if (isClosed) return;
    final shift = result.fold((_) => state.activeShift, (s) => s);
    if (shift?.id == state.activeShift?.id) return;
    _safeEmit(state.patch(
      activeShift: shift,
      shiftSummary: null,
      selectedRegisterId: shift?.cashRegisterId ?? state.selectedRegisterId,
      openShiftError: null,
    ));
    if (shift != null) await refreshShiftSummary();
  }

  /// Retry button for the shift summary banner.
  Future<void> retryShiftSummary() => refreshShiftSummary();

  /// The server refused a sale because the shift on screen is not an open
  /// shift of this user. It is dropped, so "Open shift first" shows. When it
  /// was somebody else's, the user's own shift is looked up.
  Future<void> _dropRefusedShift(String? code) async {
    _safeEmit(state.patch(activeShift: null, shiftSummary: null));
    if (code == KhataText.shiftNotYoursCode) await checkActiveShift();
  }

  /// Opens a shift. On failure [PosState.openShiftError] carries the real
  /// reason (server message, missing permission, no register selected).
  Future<bool> openShift(Decimal openingFloat, String? notes) async {
    final blocker = ShiftPolicy.openBlocker(
      canOpenShift: state.canOpenShift,
      registerId: state.selectedRegisterId,
    );
    if (blocker != null) {
      _safeEmit(state.patch(openShiftError: blocker));
      return false;
    }
    final registerId = state.selectedRegisterId!;

    _safeEmit(state.patch(isOpeningShift: true, openShiftError: null));
    final result = await _openShift(ShiftPolicy.openBody(
      registerId: registerId,
      openingFloat: openingFloat,
      notes: notes,
    ));
    if (isClosed) return false;

    return result.fold(
      (failure) {
        _safeEmit(state.patch(
          isOpeningShift: false,
          openShiftError: failure.message,
        ));
        return false;
      },
      (shift) {
        // May be a shift the user already had open (another device, the
        // demo seed): the sale carries on in it, on its counter.
        _safeEmit(state.patch(
          activeShift: shift,
          selectedRegisterId: shift.cashRegisterId,
          isOpeningShift: false,
          isCheckingShift: false,
          openShiftError: null,
        ));
        refreshShiftSummary();
        return true;
      },
    );
  }

  void selectRegister(String registerId) {
    emit(state.patch(selectedRegisterId: registerId));
  }
}
