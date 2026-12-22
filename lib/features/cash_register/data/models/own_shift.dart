import 'package:frantend/features/cash_register/data/models/register_shift_model.dart';
import 'package:frantend/features/cash_register/data/models/shift_summary_model.dart';

/// One of the caller's own shifts with the server's figures for it
/// (`GET /shifts/my-active`, `GET /shifts/my-closed`; no `shifts.view`).
class OwnShift {
  const OwnShift({required this.shift, required this.summary});

  factory OwnShift.fromJson(Map<String, dynamic> json) => OwnShift(
        shift: RegisterShiftModel.fromJson(json),
        summary: ShiftSummaryModel.fromJson(
          Map<String, dynamic>.from(json['summary'] as Map),
        ),
      );

  final RegisterShiftModel shift;
  final ShiftSummaryModel summary;
}
