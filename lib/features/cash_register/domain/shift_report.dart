/// The closing summary of one shift: one list of figures for the screen, the
/// PDF and the WhatsApp message, so the three can never disagree.
library;

import 'package:decimal/decimal.dart';
import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/core/utils/date_formatter.dart';
import 'package:frantend/core/utils/decimal_utils.dart';
import 'package:frantend/features/cash_register/data/models/register_shift_model.dart';
import 'package:frantend/features/cash_register/data/models/shift_cash_movement.dart';
import 'package:frantend/features/cash_register/data/models/shift_summary_model.dart';
import 'package:frantend/features/cash_register/domain/shift_math.dart';
import 'package:frantend/features/cash_register/domain/shift_text.dart';
import 'package:frantend/features/khata/domain/khata_text.dart';

class ShiftReportRow {
  const ShiftReportRow(this.label, this.amount, {this.strong = false});

  final String label;
  final Decimal amount;
  final bool strong;

  String get money => formatPKR(amount);
}

class ShiftReport {
  ShiftReport({
    required this.shift,
    required this.summary,
    required this.openedByName,
    this.closedByName,
    this.shopName,
    this.registerName,
    this.notSynced = false,
    this.refused = const [],
  });

  final RegisterShiftModel shift;
  final ShiftSummaryModel summary;
  final String openedByName;
  final String? closedByName;
  final String? shopName;
  final String? registerName;

  /// Part of this shift is still waiting to reach the server.
  final bool notSynced;

  /// Cash entries of this shift the server would not take (shown on screen;
  /// they are in none of the figures).
  final List<String> refused;

  bool get isClosed => (summary.status ?? shift.status) != 'open';

  String get title => isClosed ? 'Shift closing summary' : 'Shift so far';

  static String when(String? iso) {
    final date = iso == null ? null : DateTime.tryParse(iso);
    return date == null ? '—' : DateFormatter.formatDateTime(date.toLocal());
  }

  String get openedLine => '${when(shift.openedAt)} · $openedByName';

  String? get closedLine => !isClosed
      ? null
      : '${when(shift.closedAt)} · ${closedByName ?? ShiftText.unknownUser}';

  Decimal _money(String value) => DecimalUtils.parse(value);

  Decimal get expected => summary.expectedCashDecimal;

  Decimal? get counted =>
      summary.actualCash == null ? null : summary.actualCashDecimal;

  Decimal? get difference =>
      counted == null ? null : ShiftMath.difference(counted!, expected);

  /// "Matches exactly", "Rs. 50.00 short" or "Rs. 50.00 over".
  static String differenceText(Decimal value) =>
      switch (ShiftMath.kindOf(value)) {
        ShiftDifference.exact => 'Matches exactly',
        ShiftDifference.over => '${formatPKR(value)} over',
        ShiftDifference.short => '${formatPKR(value.abs())} short',
      };

  /// Sales by how they were paid. Credit is money not yet received.
  List<ShiftReportRow> get sales => [
        ShiftReportRow('Cash', _money(summary.totalCashSales)),
        ShiftReportRow('Card', _money(summary.totalCardSales)),
        ShiftReportRow('Mobile wallet', _money(summary.totalWalletSales)),
        ShiftReportRow('Bank and other', _money(summary.totalOtherSales)),
        ShiftReportRow('Credit given (udhaar)', _money(summary.creditSales)),
        ShiftReportRow('Total sales', summary.totalSalesAmount, strong: true),
      ];

  List<ShiftReportRow> get outgoing => [
        ShiftReportRow('Returns (all methods)', _money(summary.totalReturns)),
        ShiftReportRow(ShiftText.expenses, _money(summary.totalExpenses)),
        ShiftReportRow('Credit given', _money(summary.creditSales)),
      ];

  /// The lines that add up to the expected cash.
  List<ShiftReportRow> get drawer => [
        ShiftReportRow(ShiftText.openingFloat, summary.openingFloatDecimal),
        ShiftReportRow('+ ${ShiftText.cashSales}', _money(summary.totalCashSales)),
        ShiftReportRow('− ${ShiftText.cashRefunds}', ShiftMath.cashRefunds(summary)),
        ShiftReportRow('+ ${ShiftText.cashIn}', _money(summary.totalCashIn)),
        ShiftReportRow('− ${ShiftText.cashOut}', _money(summary.totalCashOut)),
        ShiftReportRow('− ${ShiftText.expenses}', _money(summary.totalExpenses)),
        ShiftReportRow('Expected cash', expected, strong: true),
        if (counted != null)
          ShiftReportRow(ShiftText.countedCash, counted!, strong: true),
      ];

  static String movementTitle(ShiftCashMovement m) {
    final line = KhataText.movementLine(m.source, m.type, m.partyName);
    final note = m.notes?.trim() ?? '';
    return note.isEmpty ? line : '$line · $note';
  }

  String get fileName {
    final date = DateTime.tryParse(shift.closedAt ?? shift.openedAt ?? '');
    final stamp = date == null
        ? shift.id
        : date.toLocal().toIso8601String().substring(0, 16).replaceAll(':', '');
    return 'shift-$stamp.pdf';
  }

  /// The message sent on WhatsApp.
  String get plainText {
    final shop = shopName?.trim() ?? '';
    return [
      if (shop.isNotEmpty) shop,
      '*$title*',
      if (registerName != null) 'Counter: $registerName',
      'Opened: $openedLine',
      if (closedLine != null) 'Closed: $closedLine',
      '',
      '*Sales*',
      for (final r in sales) '${r.label}: ${r.money}',
      '',
      'Returns: ${formatPKR(_money(summary.totalReturns))}',
      '',
      '*Cash drawer*',
      for (final r in drawer) '${r.label}: ${r.money}',
      if (difference != null) '*${differenceText(difference!)}*',
      if (summary.cashMovements.isNotEmpty) ...[
        '',
        '*${ShiftText.movements}*',
        for (final m in summary.cashMovements)
          '${m.intoDrawer ? '+' : '−'}${formatPKR(m.amount)} ${movementTitle(m)}',
      ],
      if ((shift.notes ?? '').trim().isNotEmpty) ...['', 'Note: ${shift.notes}'],
      if (notSynced) ...['', 'Not synced yet: figures may still change.'],
    ].join('\n');
  }
}
