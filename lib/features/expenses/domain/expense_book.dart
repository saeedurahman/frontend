/// Expenses as the phone shows them: always read from the local database.
library;

import 'package:dartz/dartz.dart';
import 'package:decimal/decimal.dart';
import 'package:frantend/core/error/failures.dart';

/// Whether the server has the expense.
enum ExpenseSync { synced, waiting, refused }

class ExpensePart {
  const ExpensePart({required this.amount, this.source, this.shiftId});

  /// `payment_source`; null on payments made before it existed.
  final String? source;
  final Decimal amount;
  final String? shiftId;
}

class ExpenseEntry {
  const ExpenseEntry({
    required this.id,
    required this.branchId,
    required this.categoryId,
    required this.date,
    required this.amount,
    required this.tax,
    this.number,
    this.note,
    this.parts = const [],
    this.createdAt,
    this.sync = ExpenseSync.synced,
    this.problem,
    this.opId,
  });

  /// [row] is a pulled `expense`, or one this device wrote.
  factory ExpenseEntry.fromRow(
    Map<String, dynamic> row, {
    ExpenseSync sync = ExpenseSync.synced,
    String? problem,
    String? opId,
  }) {
    String? text(String key) {
      final value = row[key]?.toString().trim();
      return value == null || value.isEmpty ? null : value;
    }

    Decimal money(Object? v) => Decimal.tryParse('${v ?? 0}') ?? Decimal.zero;
    final date = text('expense_date') ?? '';
    return ExpenseEntry(
      id: '${row['id']}',
      branchId: '${row['branch_id']}',
      categoryId: '${row['expense_category_id']}',
      number: text('expense_number'),
      note: text('description'),
      date: date.length > 10 ? date.substring(0, 10) : date,
      amount: money(row['amount']),
      tax: money(row['tax_amount']),
      createdAt: text('created_at'),
      sync: sync,
      problem: problem,
      opId: opId,
      parts: [
        for (final p in row['payments'] as List? ?? const [])
          ExpensePart(
            source: (p as Map)['payment_source']?.toString(),
            amount: money(p['amount']),
            shiftId: p['register_shift_id']?.toString(),
          ),
      ],
    );
  }

  final String id;
  final String branchId;
  final String categoryId;
  final String? number;
  final String? note;

  /// `yyyy-MM-dd`.
  final String date;
  final Decimal amount;
  final Decimal tax;
  final List<ExpensePart> parts;
  final String? createdAt;
  final ExpenseSync sync;

  /// Why the server would not take it.
  final String? problem;

  /// The queued action, while it has not reached the server.
  final String? opId;

  Decimal get total => amount + tax;

  Decimal get paid =>
      parts.fold(Decimal.zero, (sum, part) => sum + part.amount);

  /// The money source: one value, `mixed`, or null when nothing is paid.
  String? get source {
    final all = {for (final p in parts) p.source ?? ExpenseMath.unspecified};
    if (all.isEmpty) return null;
    return all.length == 1 ? all.first : ExpenseMath.mixed;
  }

  /// The drawer the cash came from.
  String? get shiftId {
    for (final p in parts) {
      if (p.source == 'drawer' && p.shiftId != null) return p.shiftId;
    }
    return null;
  }
}

class ExpenseCategoryEntry {
  const ExpenseCategoryEntry({
    required this.id,
    required this.name,
    this.parentId,
    this.active = true,
  });

  factory ExpenseCategoryEntry.fromRow(Map<String, dynamic> row) =>
      ExpenseCategoryEntry(
        id: '${row['id']}',
        name: '${row['name'] ?? ''}',
        parentId: row['parent_id']?.toString(),
        active: row['is_active'] != false,
      );

  final String id;
  final String name;
  final String? parentId;
  final bool active;
}

class ExpenseTotals {
  const ExpenseTotals({
    required this.total,
    required this.unpaid,
    required this.bySource,
  });

  /// Amount and tax of every expense listed.
  final Decimal total;
  final Decimal unpaid;

  /// What was paid from each source, largest first.
  final Map<String, Decimal> bySource;
}

abstract final class ExpenseMath {
  static const unspecified = 'unspecified';
  static const mixed = 'mixed';

  /// Totals as the server works them out: refused entries are not money.
  static ExpenseTotals totals(Iterable<ExpenseEntry> entries) {
    var total = Decimal.zero;
    var unpaid = Decimal.zero;
    final by = <String, Decimal>{};
    for (final e in entries) {
      if (e.sync == ExpenseSync.refused) continue;
      total += e.total;
      final rest = e.total - e.paid;
      if (rest > Decimal.zero) unpaid += rest;
      for (final p in e.parts) {
        final key = p.source ?? unspecified;
        by[key] = (by[key] ?? Decimal.zero) + p.amount;
      }
    }
    final sorted = by.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return ExpenseTotals(
      total: total,
      unpaid: unpaid,
      bySource: {for (final e in sorted) e.key: e.value},
    );
  }

  static String day(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

/// An open drawer an expense can be paid from.
class ExpenseShift {
  const ExpenseShift({
    required this.id,
    required this.label,
    required this.mine,
  });

  final String id;
  final String label;
  final bool mine;
}

class NewExpense {
  const NewExpense({
    required this.branchId,
    required this.categoryId,
    required this.amount,
    required this.date,
    required this.source,
    this.shiftId,
    this.note,
  });

  final String branchId;
  final String categoryId;
  final Decimal amount;
  final DateTime date;
  final String source;
  final String? shiftId;
  final String? note;
}

/// What the user changed; anything null is left as it is.
class ExpenseChange {
  const ExpenseChange({
    this.amount,
    this.date,
    this.note,
    this.source,
    this.shiftId,
  });

  final Decimal? amount;
  final DateTime? date;

  /// Empty clears the note.
  final String? note;
  final String? source;
  final String? shiftId;

  bool get isEmpty =>
      amount == null &&
      date == null &&
      note == null &&
      source == null &&
      shiftId == null;
}

abstract class ExpenseBook {
  /// The expenses of [branchId] dated [from] to [to] (`yyyy-MM-dd`, both
  /// included), newest first.
  Future<List<ExpenseEntry>> expenses({
    required String? branchId,
    required String from,
    required String to,
  });

  Future<List<ExpenseCategoryEntry>> categories();

  /// How many days of expenses the phone is sent.
  int get historyDays;

  /// Open drawers of [branchId] the user may pay from, their own first.
  Future<List<ExpenseShift>> openShifts({
    required String branchId,
    required String userId,
    required bool others,
  });

  /// Saved on the phone at once and sent when there is internet.
  Future<Either<Failure, void>> add(NewExpense expense);

  /// Needs internet, like [delete] and the category changes.
  Future<Either<Failure, void>> update(String id, ExpenseChange change);

  Future<Either<Failure, void>> delete(String id, {String? shiftId});

  /// Removes an expense the server would not take.
  Future<void> discard(ExpenseEntry entry);

  Future<Either<Failure, void>> addCategory(String name, {String? parentId});

  Future<Either<Failure, void>> renameCategory(String id, String name);

  Future<Either<Failure, void>> setCategoryActive(String id, bool active);

  /// Asks for the server's latest changes.
  void refresh();
}
