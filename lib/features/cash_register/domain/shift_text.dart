/// Every sentence the cash register screens and papers say.
abstract final class ShiftText {
  static const title = 'Cash register';
  static const history = 'Shift history';
  static const noShift = 'No shift is open. Open one to start counting cash.';
  static const noShiftNoPermission =
      'No shift is open. Ask your manager to open one for you.';
  static const openShift = 'Open shift';
  static const closeShift = 'Close shift';
  static const cashIn = 'Cash in';
  static const cashOut = 'Cash out';
  static const expectedInDrawer = 'Expected cash in drawer';
  static const openingFloat = 'Opening float';
  static const openingFloatHelp = 'Cash already in the drawer.';
  static const cashSales = 'Cash sales';
  static const cashRefunds = 'Cash refunds';
  static const expenses = 'Cash expenses';
  static const countedCash = 'Counted cash';
  static const countedHelp = 'Count the notes and coins in the drawer.';
  static const difference = 'Difference';
  static const note = 'Note (optional)';
  static const noteWhy = 'Why is it different? (recommended)';
  static const reason = 'Reason';
  static const reasonRequired = 'Write why the money moved.';
  static const amount = 'Amount';
  static const amountRequired = 'Enter an amount above zero.';
  static const countRequired = 'Enter the cash you counted (0 if empty).';
  static const movements = 'Cash in and out';
  static const noMovements = 'No cash was added or taken out.';
  static const otherShifts = 'Other open shifts';
  static const notSynced = 'Saved on this phone, will sync when online.';
  static String refused({
    required bool cashIn,
    required String money,
    required String reason,
  }) =>
      '${cashIn ? ShiftText.cashIn : ShiftText.cashOut} of $money was not '
      'saved. $reason';
  static const alreadyOpen = 'You already had a shift open. Showing it.';
  static const opened = 'Shift opened';
  static const closed = 'Shift closed';
  static const movementSaved = 'Saved to the drawer';
  static const sharePdf = 'Share PDF';
  static const shareText = 'WhatsApp text';
  static const shareFailed = 'Could not share the summary.';
  static const noAccess = 'You do not have access to the cash register.';
  static const noHistory = 'No closed shifts in this period.';
  static const you = 'You';
  static const unknownUser = 'Staff member';

  static const cashInReasons = ['Change added', 'Owner added cash', 'Other cash received'];
  static const cashOutReasons = ['Owner took cash', 'Moved to bank', 'Small expense'];
}
