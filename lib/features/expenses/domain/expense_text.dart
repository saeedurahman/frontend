/// The words of the phone's Expenses screens.
library;

import 'package:frantend/core/error/failures.dart';
import 'package:frantend/features/expenses/domain/expense_book.dart';
import 'package:frantend/features/khata/domain/payment_source.dart';

abstract final class ExpenseText {
  static const title = 'Expenses';
  static const add = 'Add expense';
  static const edit = 'Edit expense';
  static const save = 'Save expense';
  static const saveChanges = 'Save changes';
  static const delete = 'Delete expense';
  static const categories = 'Categories';
  static const addCategory = 'Add category';
  static const noAccess = 'You do not have access to expenses.';
  static const empty = 'No expenses for these filters.';
  static const total = 'Total spent';
  static const notPaid = 'Not paid yet';
  static const today = 'Today';
  static const yesterday = 'Yesterday';
  static const week = '7 days';
  static const month = 'This month';
  static const custom = 'Custom';
  static const pickDate = 'Pick date';
  static const allCategories = 'All categories';
  static const allSources = 'All money sources';
  static const amount = 'Amount';
  static const category = 'Category';
  static const subcategory = 'Subcategory';
  static const note = 'Note (optional)';
  static const date = 'Date';
  static const paidFrom = 'Paid from';
  static const whichShift = 'Which drawer';
  static const categoryName = 'Category name';
  static const saveCategory = 'Save';
  static const parent = 'Under';
  static const topLevel = 'No parent';
  static const rename = 'Rename';
  static const hide = 'Hide';
  static const show = 'Show again';
  static const hidden = 'Hidden';
  static const noCategories =
      'No categories yet. Add one before recording an expense.';
  static const askForCategories =
      'No categories yet. Ask the owner to add one.';
  static const amountRequired = 'Enter an amount above zero.';
  static const categoryRequired = 'Choose a category.';
  static const nameRequired = 'Enter at least 2 letters.';
  static const noOpenShift =
      'No shift is open, so no cash can come from the drawer.';
  static const openShift = 'Open a shift';
  static const useOutsideTill = 'Use cash outside till';
  static const chooseShift = 'Choose which drawer.';
  static const saved = 'Expense saved';
  static const updated = 'Expense updated';
  static const deleted = 'Expense deleted';
  static const notSaved = 'This could not be saved on the phone. Try again.';
  static const waiting = 'Waiting to sync';
  static const refused = 'Not sent';
  static const waitingHelp =
      'Saved on this phone. You can edit or delete it after it syncs.';
  static const discard = 'Discard';
  static const discardAsk = 'Discard this expense? It was never sent.';
  static const deleteAsk = 'Delete this expense?';
  static const deleteDrawer =
      'The cash goes back into the drawer figures of an open shift.';
  static const cancel = 'Cancel';
  static const needsInternet = 'This needs internet. Connect and try again.';
  static const openShiftToReverse =
      "Open a shift first to correct a closed shift's expense";
  static const notEditableCategory =
      'The category of a saved expense cannot be changed.';
  static const sourceFixedUnpaid =
      'This expense is not paid yet, so it has no money source.';
  static const sourceFixedMixed =
      'This expense was paid in several parts. Change it on the computer.';

  static String history(int days) =>
      'This phone keeps the last $days days of expenses.';

  static String myShift(String? counter) =>
      counter == null ? 'My shift' : 'My shift · $counter';

  static String theirShift(String? name, String? counter) => [
        name == null ? 'Another shift' : "$name's shift",
        ?counter,
      ].join(' · ');

  /// The words for a money source of an expense.
  static String source(String? value) => switch (value) {
        null => notPaid,
        ExpenseMath.mixed => 'Several sources',
        ExpenseMath.unspecified => 'Not stated',
        _ => PaymentSource.describe(value),
      };

  /// A refusal in plain words; anything else keeps its own message.
  static String problem(Failure failure) {
    if (failure is NetworkFailure) return needsInternet;
    return switch (failure.code) {
      'open_shift_required_to_reverse' => openShiftToReverse,
      'no_open_shift' => noOpenShift,
      'shift_not_yours' => 'That drawer belongs to someone else.',
      'unknown_shift' =>
        'The server does not know that shift yet. Sync and try again.',
      'shift_branch_mismatch' => 'That shift is in another branch.',
      'shift_closed' ||
      'shift_already_closed' =>
        'That shift is closed. Choose an open one.',
      'occurred_before_open' =>
        'It is timed before the shift opened. Check the date and time.',
      'payment_source_mismatch' =>
        'That way of paying does not match the money source.',
      'amount_below_paid' =>
        'The amount cannot be lower than what is already paid.',
      'expense_not_paid' => sourceFixedUnpaid,
      'multiple_payments' => sourceFixedMixed,
      _ => failure.message,
    };
  }
}
