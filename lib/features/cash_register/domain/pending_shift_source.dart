import 'package:dartz/dartz.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/features/cash_register/data/models/register_shift_model.dart';

/// A cash in / cash out the server would not take, with why.
class RefusedMovement {
  const RefusedMovement({
    required this.cashIn,
    required this.amount,
    required this.reason,
  });

  final bool cashIn;
  final String amount;
  final String reason;
}

/// Tells what part of a shift has not reached the server.
abstract class PendingShiftSource {
  /// True while part of the shift is still only on this device.
  Future<bool> hasUnsentWork(String shiftId);

  /// Cash entries the server refused, of one shift or of all of them.
  Future<List<RefusedMovement>> refusedMovements({String? shiftId});
}

/// The signed-in user's own closed shifts: no `shifts.view` needed.
abstract class OwnShiftSource {
  Future<Either<Failure, List<RegisterShiftModel>>> ownClosedShifts({
    int limit = 10,
  });
}
