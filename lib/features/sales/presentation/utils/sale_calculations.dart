import 'package:decimal/decimal.dart';
import 'package:frantend/core/utils/decimal_utils.dart';
import 'package:frantend/features/sales/data/models/sale_response_model.dart';

abstract final class SaleCalculations {
  /// [inclusive]: the sale's prices already contain the tax (snapshot flag).
  static Decimal lineTotal(SaleLineModel line, {bool inclusive = false}) {
    if (line.lineTotal != null && line.lineTotal!.isNotEmpty) {
      return DecimalUtils.parse(line.lineTotal!);
    }
    final qty = DecimalUtils.parse(line.qty);
    final price = DecimalUtils.parse(line.unitPrice);
    final discount = DecimalUtils.parse(line.discountAmount);
    final tax = DecimalUtils.parse(line.taxAmount ?? '0');
    final gross = (qty * price) - discount;
    return inclusive ? gross : gross + tax;
  }

  static Decimal sumLines(List<SaleLineModel> lines) =>
      lines.fold(Decimal.zero, (sum, line) => sum + lineTotal(line));

  /// An Udhaar (`credit`) payment row books the amount on the customer's
  /// khata: it is still owed, not money received.
  static bool isCreditPayment(SalePaymentModel p) =>
      p.paymentMethod.trim().toLowerCase() == 'credit';

  /// What the customer actually paid (cash, card, ...), without Udhaar.
  ///
  /// The payment rows decide when there are any: the server's sale detail has
  /// no `total_paid`, and the device's own record stores it WITH the Udhaar
  /// part. A sale summary without rows falls back to its `total_paid` (pulled
  /// summaries already leave Udhaar out).
  static Decimal totalPaid(SaleResponseModel sale) {
    if (sale.payments.isNotEmpty) {
      return sale.payments.fold(
        Decimal.zero,
        (sum, p) =>
            isCreditPayment(p) ? sum : sum + DecimalUtils.parse(p.amount),
      );
    }
    if (sale.totalPaid != null && sale.totalPaid!.isNotEmpty) {
      return DecimalUtils.parse(sale.totalPaid!);
    }
    return Decimal.zero;
  }

  /// The part of the sale put on the customer's khata (Udhaar).
  static Decimal creditAmount(SaleResponseModel sale) => sale.payments.fold(
        Decimal.zero,
        (sum, p) =>
            isCreditPayment(p) ? sum + DecimalUtils.parse(p.amount) : sum,
      );

  static Decimal balanceDue(SaleResponseModel sale) {
    final total = DecimalUtils.parse(sale.totalAmount);
    final paid = totalPaid(sale);
    final due = total - paid;
    return due > Decimal.zero ? due : Decimal.zero;
  }
}

abstract final class SaleStatus {
  static const draft = 'draft';
  static const held = 'held';
  static const completed = 'completed';
  static const partiallyPaid = 'partially_paid';
  static const cancelled = 'cancelled';
  static const voided = 'voided';

  static bool canCancel(String status) =>
      status != completed && status != voided && status != cancelled;

  static bool canReturn(String status) =>
      status == completed || status == partiallyPaid;

  static bool hasReturnLines(SaleResponseModel sale) => sale.lines.any(
        (line) => (Decimal.tryParse(line.returnedQty) ?? Decimal.zero) > Decimal.zero,
      );

  static bool isVoidCandidate(SaleResponseModel sale) =>
      sale.saleStatus == completed &&
      sale.registerShiftId != null &&
      sale.registerShiftId!.trim().isNotEmpty &&
      !hasReturnLines(sale);
}
