import 'package:decimal/decimal.dart';
import 'package:flutter/painting.dart';
import 'package:frantend/core/design/design.dart';

/// The status chip of a sale (label, colour, tint), the same on the Sales list and the sale detail.
///
/// [due] is what is still owed on the sale (Udhaar included, see
/// `SaleCalculations.balanceDue`).
(String, Color, Color) mobileSaleStatusChip({
  required String status,
  required Decimal due,
  String saleType = '',
}) {
  final st = status.toLowerCase();
  return switch (st) {
    'voided' => ('Voided', AppDesignColors.udhaar, AppDesignColors.udhaarTint),
    'cancelled' => ('Cancelled', AppDesignColors.udhaar, AppDesignColors.udhaarTint),
    'returned' => ('Returned', AppDesignColors.warning, AppDesignColors.warningTint),
    'partially_paid' => ('Partial', AppDesignColors.warning, AppDesignColors.warningTint),
    _ when due > Decimal.zero || saleType.toLowerCase() == 'credit' => ('Credit', AppDesignColors.info, AppDesignColors.infoTint),
    _ => ('Paid', AppDesignColors.jama, AppDesignColors.jamaTint),
  };
}
