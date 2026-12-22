/// The cash drawer rules, the same as the server's `register_service`:
///
/// expected = opening float + cash sales − cash refunds
///            + cash in − cash out − cash expenses
library;

import 'package:decimal/decimal.dart';
import 'package:frantend/core/utils/decimal_utils.dart';
import 'package:frantend/features/cash_register/data/models/shift_cash_movement.dart';
import 'package:frantend/features/cash_register/data/models/shift_summary_model.dart';

/// Money that happened in a shift, added up action by action.
class ShiftTotals {
  Decimal cashSales = Decimal.zero;
  Decimal cardSales = Decimal.zero;
  Decimal walletSales = Decimal.zero;
  Decimal creditSales = Decimal.zero;
  Decimal otherSales = Decimal.zero;

  /// Refunds by every method.
  Decimal returns = Decimal.zero;

  /// Only the refunds paid in cash leave the drawer.
  Decimal cashRefunds = Decimal.zero;
  Decimal cashIn = Decimal.zero;
  Decimal cashOut = Decimal.zero;
  Decimal expenses = Decimal.zero;

  final List<ShiftCashMovement> movements = [];

  void sale(String method, Decimal amount) {
    switch (method) {
      case 'cash':
        cashSales += amount;
      case 'card':
        cardSales += amount;
      case 'wallet' || 'upi':
        walletSales += amount;
      case 'credit':
        creditSales += amount;
      default:
        otherSales += amount;
    }
  }

  void refund(String method, Decimal amount) {
    returns += amount;
    if (method == 'cash') cashRefunds += amount;
  }

  /// A movement that is not a sale: `cash_in`, `cash_out` or `expense`.
  void movement(ShiftCashMovement move) {
    final amount = DecimalUtils.parse(move.amount);
    switch (move.type) {
      case 'cash_in':
        cashIn += amount;
      case 'expense':
        expenses += amount;
      default:
        cashOut += amount;
    }
    movements.add(move);
  }

  Decimal get drawerChange =>
      cashSales - cashRefunds + cashIn - cashOut - expenses;

  /// [base] (the server's figures, or just the opening float) with these
  /// added. [counted] is the cash counted at close, when there is one.
  ShiftSummaryModel applyTo(
    ShiftSummaryModel base, {
    String? status,
    String? counted,
  }) {
    String add(String value, Decimal more) =>
        DecimalUtils.format(DecimalUtils.parse(value) + more);
    final expected = base.expectedCashDecimal + drawerChange;
    final actual = counted ?? base.actualCash;
    return base.copyWith(
      status: status ?? base.status,
      totalCashSales: add(base.totalCashSales, cashSales),
      totalCardSales: add(base.totalCardSales, cardSales),
      totalWalletSales: add(base.totalWalletSales, walletSales),
      creditSales: add(base.creditSales, creditSales),
      totalOtherSales: add(base.totalOtherSales, otherSales),
      totalReturns: add(base.totalReturns, returns),
      totalCashIn: add(base.totalCashIn, cashIn),
      totalCashOut: add(base.totalCashOut, cashOut),
      totalExpenses: add(base.totalExpenses, expenses),
      expectedCash: DecimalUtils.format(expected),
      actualCash: actual,
      cashDifference: actual == null
          ? null
          : DecimalUtils.format(
              ShiftMath.difference(DecimalUtils.parse(actual), expected),
            ),
      cashMovements: [...base.cashMovements, ...movements],
    );
  }
}

enum ShiftDifference { exact, over, short }

abstract final class ShiftMath {
  /// Positive: more cash than expected (over). Negative: short.
  static Decimal difference(Decimal counted, Decimal expected) =>
      counted - expected;

  static ShiftDifference kindOf(Decimal difference) {
    if (difference == Decimal.zero) return ShiftDifference.exact;
    return difference > Decimal.zero
        ? ShiftDifference.over
        : ShiftDifference.short;
  }

  /// The cash refunded, worked back from the summary: the server reports
  /// refunds of every method together, and the drawer lines must add up to
  /// the expected cash exactly.
  static Decimal cashRefunds(ShiftSummaryModel s) =>
      s.openingFloatDecimal +
      DecimalUtils.parse(s.totalCashSales) +
      DecimalUtils.parse(s.totalCashIn) -
      DecimalUtils.parse(s.totalCashOut) -
      DecimalUtils.parse(s.totalExpenses) -
      s.expectedCashDecimal;
}
