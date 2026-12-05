// Credit (Udhaar) sales: what was paid, what is still due, on the sale detail
// and on the receipt / PDF (shared ReceiptModelBuilder).
import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/features/receipts/domain/receipt_layout.dart';
import 'package:frantend/features/receipts/domain/receipt_model.dart';
import 'package:frantend/features/receipts/domain/receipt_model_builder.dart';
import 'package:frantend/features/receipts/domain/receipt_samples.dart';
import 'package:frantend/features/sales/data/models/sale_response_model.dart';
import 'package:frantend/features/sales/presentation/utils/sale_calculations.dart';

SaleResponseModel _sale(
  List<(String, String)> payments, {
  String total = '120',
  String? totalPaid,
}) =>
    SaleResponseModel(
      id: 's1',
      branchId: 'b1',
      saleNumber: 'INV-20261204-0002',
      saleType: 'pos',
      saleStatus: 'completed',
      subtotal: total,
      totalAmount: total,
      totalPaid: totalPaid,
      lines: [
        SaleLineModel(
          id: 'l1',
          productId: 'p1',
          productName: 'Panadol 500mg',
          qty: '1',
          unitPrice: total,
          lineTotal: total,
        ),
      ],
      payments: [
        for (var i = 0; i < payments.length; i++)
          SalePaymentModel(
            id: 'pay$i',
            paymentMethod: payments[i].$1,
            amount: payments[i].$2,
          ),
      ],
    );

Decimal d(String v) => Decimal.parse(v);

ReceiptModel _receipt(
  SaleResponseModel sale,
  ReceiptDesign design, {
  String? customerName,
}) {
  final layout = ReceiptLayout(
    id: 'layout-1',
    name: design.title,
    design: design,
    paper: design.defaultPaper,
    config: ReceiptLayoutConfig.defaultsFor(design, pharmacy: true),
  );
  return ReceiptModelBuilder.build(
    sale,
    layout,
    ReceiptChannel.print,
    context: ReceiptSamples.context().copyWith(customerName: customerName),
    now: DateTime(2026, 12, 4, 10, 30),
  );
}

String? _row(List<ReceiptTotalRow> rows, String key) {
  for (final r in rows) {
    if (r.key == key) return r.value;
  }
  return null;
}

void main() {
  group('SaleCalculations: Udhaar is owed, not paid', () {
    test('full credit sale (server detail: one credit payment row)', () {
      final sale = _sale([('credit', '120.00')]);
      expect(SaleCalculations.totalPaid(sale), d('0'));
      expect(SaleCalculations.creditAmount(sale), d('120'));
      expect(SaleCalculations.balanceDue(sale), d('120'));
    });

    test('partial: cash now, the rest on khata', () {
      final sale = _sale([('cash', '50.00'), ('credit', '70.00')]);
      expect(SaleCalculations.totalPaid(sale), d('50'));
      expect(SaleCalculations.creditAmount(sale), d('70'));
      expect(SaleCalculations.balanceDue(sale), d('70'));
    });

    test("the device's own record stores total_paid WITH Udhaar: rows decide", () {
      final sale = _sale([('credit', '120.00')], totalPaid: '120.00');
      expect(SaleCalculations.totalPaid(sale), d('0'));
      expect(SaleCalculations.balanceDue(sale), d('120'));
    });

    test('cash sale is unchanged', () {
      final sale = _sale([('cash', '120.00')]);
      expect(SaleCalculations.totalPaid(sale), d('120'));
      expect(SaleCalculations.creditAmount(sale), d('0'));
      expect(SaleCalculations.balanceDue(sale), d('0'));
    });

    test('a summary without payment rows uses its total_paid', () {
      final sale = _sale(const [], totalPaid: '0.00');
      expect(SaleCalculations.totalPaid(sale), d('0'));
      expect(SaleCalculations.balanceDue(sale), d('120'));
    });

    test('credit method is matched without case', () {
      final sale = _sale([('CREDIT', '120')]);
      expect(SaleCalculations.balanceDue(sale), d('120'));
    });
  });

  group('receipt / PDF agree with the sale detail', () {
    test('credit sale: thermal shows the Udhaar line, A4 says Paid 0', () {
      final sale = _sale([('credit', '120.00')]);
      final thermal = _receipt(sale, ReceiptDesign.thermalClassic);
      expect(thermal.payments.where((r) => r.key == 'payment'), hasLength(1));
      expect(thermal.payments.single.value, contains('120'));
      expect(_row(thermal.payments, 'balance_due'), isNull,
          reason: 'the Udhaar line already says what is owed');

      final a4 = _receipt(sale, ReceiptDesign.a4TaxInvoice);
      expect(_row(a4.payments, 'paid'), contains('0.00'));
    });

    test("server sale (customer id only) prints the customer's name", () {
      final sale = _sale([('cash', '50.00'), ('credit', '70.00')])
          .copyWith(customerId: 'c1');
      final m = _receipt(sale, ReceiptDesign.thermalClassic, customerName: 'Usman Tariq');
      final customer = m.meta.where((r) => r.key == 'customer').map((r) => r.value);
      expect(customer, ['Usman Tariq']);
    });

    test('partial sale: A4 Paid is the cash part only', () {
      final sale = _sale([('cash', '50.00'), ('credit', '70.00')]);
      final a4 = _receipt(sale, ReceiptDesign.a4TaxInvoice);
      expect(_row(a4.payments, 'paid'), contains('50.00'));
      expect(a4.payments.where((r) => r.key == 'payment'), hasLength(2));
    });
  });
}
