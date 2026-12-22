import 'package:frantend/core/sync/outbox_op.dart';
import 'package:frantend/core/utils/currency_label.dart';
import 'package:frantend/features/khata/domain/payment_source.dart';

/// A queued op in words a cashier understands.
class OpDescription {
  const OpDescription(this.title, this.subtitle);
  final String title;
  final String subtitle;
}

abstract final class OpDescriber {
  static OpDescription describe(OutboxOp op) {
    final p = op.payload;
    final when = _when(op.occurredAt);
    switch (op.type) {
      case OpTypes.saleCreate:
        final lines = (p['lines'] as List?)?.length ?? 0;
        return OpDescription(
          'Sale ${p['client_receipt_no'] ?? ''}'.trim(),
          '$lines item(s) - $when',
        );
      case OpTypes.saleVoid:
        return OpDescription('Void a sale', when);
      case OpTypes.customerCreate:
        return OpDescription('New customer ${p['name'] ?? ''}'.trim(), when);
      case OpTypes.customerPayment:
        return OpDescription('Customer payment $currencyLabel ${p['amount'] ?? ''}'.trim(), when);
      case OpTypes.supplierPayment:
        final from = PaymentSource.describe(p['payment_source']?.toString());
        return OpDescription(
          'Supplier payment $currencyLabel ${p['amount'] ?? ''}'.trim(),
          from.isEmpty ? when : '$from - $when',
        );
      case OpTypes.supplierCreate:
        return OpDescription('New supplier ${p['name'] ?? ''}'.trim(), when);
      case OpTypes.supplierUpdate:
        final fields = p['fields'];
        final what = [
          if (fields is Map)
            for (final key in fields.keys)
              '$key' == 'payment_terms_days'
                  ? 'payment terms'
                  : '$key'.replaceAll('_', ' '),
        ].join(', ');
        return OpDescription(
          'Supplier details changed',
          what.isEmpty ? when : '$what - $when',
        );
      case OpTypes.shiftOpen:
        return OpDescription('Shift opened', when);
      case OpTypes.shiftClose:
        return OpDescription('Shift closed', when);
      case OpTypes.cashMovementCreate:
        final reason = '${p['notes'] ?? ''}'.trim();
        return OpDescription(
          '${p['tx_type'] == 'cash_in' ? 'Cash in' : 'Cash out'} '
          '$currencyLabel ${p['amount'] ?? ''}',
          reason.isEmpty ? when : '$reason - $when',
        );
      case OpTypes.expenseCreate:
        final note = '${p['description'] ?? ''}'.trim();
        return OpDescription(
          'Expense $currencyLabel ${p['amount'] ?? ''}'.trim(),
          note.isEmpty ? when : '$note - $when',
        );
      case OpTypes.returnCreate:
        return OpDescription('Return', when);
      case OpTypes.followupCreate:
        final what = switch ('${p['kind']}') {
          'promise' => 'Promise to pay',
          'reminder' => 'Reminder',
          _ => 'Note',
        };
        return OpDescription(what, when);
      default:
        return OpDescription(op.type, when);
    }
  }

  static String _when(String iso) {
    final t = DateTime.tryParse(iso)?.toLocal();
    if (t == null) return '';
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.day)}/${two(t.month)}/${t.year} ${two(t.hour)}:${two(t.minute)}';
  }

  static String statusLabel(OutboxOp op) => switch (op.status) {
        OutboxStatus.pending =>
          op.nextAttemptAt != null ? 'Waiting to retry' : 'Waiting to send',
        OutboxStatus.sending => 'Sending',
        OutboxStatus.applied => 'Sent',
        OutboxStatus.failed => 'Needs attention',
        OutboxStatus.rejected => 'Rejected by the server',
        _ => op.status,
      };
}
