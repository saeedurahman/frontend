import 'package:frantend/core/sync/outbox_op.dart';
import 'package:frantend/features/khata/domain/khata_text.dart';

/// Tunables of the sync engine. Server-side limits (`SYNC_MAX_OPS` = 200,
/// `SYNC_MAX_PAYLOAD_BYTES` = 65536) are the backend defaults; a smaller batch
/// is always safe, and `413` halves it further at run time.
class SyncConfig {
  const SyncConfig({
    this.maxOps = const int.fromEnvironment('SYNC_MAX_OPS', defaultValue: 200),
    this.maxAttempts =
        const int.fromEnvironment('SYNC_MAX_ATTEMPTS', defaultValue: 10),
    this.pageLimit = 1000,
    this.busyInterval = const Duration(seconds: 30),
    this.idleInterval = const Duration(minutes: 5),
    this.minBackoff = const Duration(seconds: 5),
    this.maxBackoff = const Duration(minutes: 5),
    this.appVersion = '1.0.0',
  });

  /// Ops per `POST /sync/push`.
  final int maxOps;

  /// Retryable failures before an op needs the user ("failed").
  final int maxAttempts;

  /// `limit` for pull / snapshot pages: the server's maximum (`MAX_LIMIT`
  /// = 1000). Responses are gzipped by the host (about 8x smaller), so a big
  /// page costs little to download and saves a round trip per page.
  final int pageLimit;

  /// Cycle period while ops are waiting / otherwise.
  final Duration busyInterval;
  final Duration idleInterval;

  /// Backoff while the server cannot be reached.
  final Duration minBackoff;
  final Duration maxBackoff;

  final String appVersion;
}

/// Plain-language text for the server's error codes (README, "Error codes").
abstract final class SyncErrorText {
  static const _known = <String, String>{
    'malformed_op': 'The app produced an item the server could not read.',
    'malformed_payload': 'The details of this item are not valid.',
    'payload_too_large': 'This item is too large to send.',
    'unsupported_op_type': 'The server does not accept this kind of item.',
    'occurred_too_old':
        'This was done too long ago (the device stayed offline for too many days).',
    'occurred_in_future':
        "This item is dated in the future - check this device's clock.",
    'permission_denied': 'Your account is not allowed to do this.',
    'branch_forbidden': 'Your account cannot work in this branch.',
    'unknown_product': 'A product in this sale no longer exists on the server.',
    'unknown_branch': 'The branch no longer exists on the server.',
    'unknown_register': 'The cash register is not known to the server yet.',
    'unknown_customer': 'The customer is not known to the server yet.',
    'unknown_supplier': 'The supplier is not known to the server yet.',
    'supplier_deleted':
        'This supplier was deleted on the server. Discard this change.',
    'unknown_shift': 'The shift is not known to the server yet.',
    'sale_not_synced': 'The original sale has not reached the server yet.',
    'duplicate_receipt':
        'A different sale already uses this receipt number on the server.',
    'idempotency_key_reused': 'This item was already used for something else.',
    'id_conflict': 'The server already has a different record with this id.',
    'id_exists': 'The server already has this record.',
    'shift_conflict': 'The server has a conflicting shift for this register.',
    'shift_already_closed': 'This shift was already closed on the server.',
    'sale_not_voidable':
        'This sale cannot be voided any more (its shift is closed or it is already voided).',
    'return_rejected': 'The server did not accept this return.',
    'insufficient_stock': 'Not enough stock on the server.',
    'dependency_missing': 'An earlier item this depends on has not been sent.',
    'dependency_failed': 'An earlier item this depends on has not been accepted.',
    'dependency_cycle': 'These items depend on each other in a loop.',
    'subscription_grace_readonly':
        'Your subscription is in its read-only period. Renew to send this.',
    'subscription_expired': 'Your subscription has expired. Renew to send this.',
    'subscription_suspended': 'Your subscription is suspended.',
    'subscription_cancelled': 'Your subscription was cancelled.',
    'no_open_shift': 'Open shift first: open a shift, then press Retry.',
    'shift_not_yours':
        'Open shift first: that shift belongs to someone else. Open your own '
        'shift, then press Retry.',
    'paid_at_in_future':
        'The payment date is in the future. Check the date and time on this '
        'computer, then discard this item and record it again.',
    'online_only_operation':
        'This can only be done online. Discard this item, connect to the '
        'internet and do it there.',
    'demo_read_only': 'This is a demo, this action is disabled',
    'internal_error': 'The server had a problem. It will be tried again.',
  };

  /// Refusals of a cash in / cash out. Each is final: the same entry can
  /// never be accepted, so it is not offered for a retry.
  static const _cashMovement = <String, String>{
    'shift_already_closed':
        'The shift was already closed when this cash moved. Record it in your '
        'open shift.',
    'shift_not_yours':
        'That shift was opened by someone else. Record it in your own shift.',
    'occurred_before_open':
        'It is timed before the shift opened. Check the date and time on this '
        'device, then record it again.',
    'id_exists':
        'The server already has a different cash entry under this number. '
        'Record it again.',
  };

  /// Refusals of an expense that sending it again cannot change.
  static const _expense = <String, String>{
    'no_open_shift':
        'No shift was open for this cash. Discard this expense and add it '
        'again with "Cash outside till", or open a shift first.',
    'shift_not_yours':
        'That drawer belongs to someone else. Discard this expense and add it '
        'again from your own shift.',
    'shift_branch_mismatch':
        'That shift is in another branch. Discard this expense and add it '
        'again from a shift of this branch.',
    'shift_closed':
        'That shift is closed. Discard this expense and add it again from an '
        'open shift.',
    'shift_already_closed':
        'The shift was already closed when this was spent. Discard it and add '
        'it again from an open shift.',
    'occurred_before_open':
        'It is timed before the shift opened. Check the date and time on this '
        'device, discard it and add it again.',
    'payment_source_mismatch':
        'The way it was paid does not match where the money came from. Discard '
        'it and add it again.',
    'payment_source_required':
        'It does not say where the money came from. Discard it and add it '
        'again.',
    'invalid_reference':
        'The category or supplier on this expense is not available any more. '
        'Discard it and add it again.',
    'id_exists':
        'The server already has a different expense under this number. Discard '
        'it and add it again.',
  };

  static Map<String, String> _finalRefusals(String? opType) => switch (opType) {
        OpTypes.cashMovementCreate => _cashMovement,
        OpTypes.expenseCreate => _expense,
        _ => const {},
      };

  /// False when sending the same item again cannot succeed.
  static bool canRetry(String opType, String? code) =>
      !_finalRefusals(opType).containsKey(code);

  static String explain(String? code, [String? serverMessage, String? opType]) {
    final refusal = _finalRefusals(opType)[code];
    if (refusal != null) return refusal;
    final text = _known[code];
    if (text != null) return text;
    if (serverMessage != null && serverMessage.trim().isNotEmpty) {
      return serverMessage.trim();
    }
    return 'The server did not accept this item ($code).';
  }

  /// Plain explanations of the sale flags (README, "Offline sale acceptance").
  static const flagText = <String, String>{
    'price_mismatch':
        'A price on the receipt differs from the current catalog price. The receipt amount was kept.',
    'tax_mismatch':
        'The tax on a line differs from the product tax rate. The receipt amount was kept.',
    'oversold':
        'Stock went below zero because this was sold while offline. Check the stock count.',
    'credit_limit_exceeded':
        "The credit portion took the customer past their credit limit.",
    'credit_limit_overridden':
        'This sale took the customer past their credit limit. Someone with that '
        'permission chose "Allow anyway".',
    'credit_override_denied':
        'This sale was sent as "Allow anyway" by someone who is not allowed to '
        'pass a credit limit. The sale is kept; check what the customer owes.',
    'cost_estimated':
        'There was not enough costed stock, so the last known cost was used for profit figures.',
    'shift_mismatch':
        'The shift on this sale was not open for you at that time. The sale is kept but no cash was posted to a drawer.',
    'subscription_expired':
        'This sale was accepted while the subscription was expired.',
    'underpaid_unreconciled': KhataText.underpaidFlagExplain,
  };

  /// Flags of a customer payment, where the wording differs from a sale.
  static const paymentFlagText = <String, String>{
    'shift_mismatch':
        'This cash payment had no open shift of yours behind it. The payment is '
        'kept as cash outside the drawer: no shift counts this money, so check '
        'where it went.',
  };

  static String paymentFlag(String code) =>
      paymentFlagText[code] ??
      flagText[code] ??
      'The server flagged this payment ($code).';

  /// Flags of a payment to a supplier.
  static const supplierPaymentFlagText = <String, String>{
    'shift_mismatch':
        'This supplier payment was marked as paid from the cash drawer, but no '
        'open shift of yours was behind it. The supplier is paid, but no shift '
        'counts this cash going out, so check the drawer.',
    'subscription_expired':
        'This supplier payment was accepted while the subscription was expired.',
  };

  static String supplierPaymentFlag(String code) =>
      supplierPaymentFlagText[code] ??
      'The server flagged this supplier payment. Check the supplier account.';

  /// Short names for the flags that need a clearer title than the code.
  static const flagTitle = <String, String>{
    'credit_limit_overridden': 'Credit limit passed (allowed)',
    'credit_override_denied': 'Credit override refused',
    'shift_mismatch': 'No open shift for this cash',
    'underpaid_unreconciled': KhataText.underpaidFlagTitle,
  };

  static String flag(String code) =>
      flagText[code] ?? 'The server flagged this sale ($code).';
}
