import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/jwt_helper.dart';
import 'package:pos_billing/models/billing/pos_sale_model.dart';
import 'package:pos_billing/models/return_bill/credit_note_model.dart';

/// The parts where a mistake costs money: line maths, return refunds and status mapping.
void main() {
  group('BillingCalc.lineAmounts (tax-inclusive prices)', () {
    test('discount first, then GST is backed out of the net', () {
      final a = BillingCalc.lineAmounts(
        qty: 2,
        price: 50,
        discountPercentage: 10,
        gstPercentage: 12,
      );
      expect(a.gross, 100.0);
      expect(a.discount, 10.0);
      expect(a.total, 90.0);
      expect(a.taxable, 80.3572);
      expect(a.tax, 9.6428);
      expect(a.cgst, 4.8214);
      expect(a.sgst, 4.8214);
      expect(a.finalPrice, 45.0);
    });

    test('GST is kept at 4 decimals, split equally', () {
      final a = BillingCalc.lineAmounts(
        qty: 1,
        price: 1.05,
        discountPercentage: 0,
        gstPercentage: 5,
      );
      expect(a.taxable, 1.0);
      expect(a.tax, 0.05);
      expect(a.cgst, 0.025);
      expect(a.sgst, 0.025);
    });

    test('no GST: taxable equals the net', () {
      final a = BillingCalc.lineAmounts(
        qty: 3,
        price: 10,
        discountPercentage: 0,
        gstPercentage: 0,
      );
      expect(a.total, 30.0);
      expect(a.taxable, 30.0);
      expect(a.tax, 0.0);
    });

    test('a discount above 100% never makes the line negative', () {
      final a = BillingCalc.lineAmounts(
        qty: 1,
        price: 100,
        discountPercentage: 150,
        gstPercentage: 12,
      );
      expect(a.total, 0.0);
      expect(a.tax, 0.0);
    });

    test('zero quantity has no per-unit price', () {
      final a = BillingCalc.lineAmounts(
        qty: 0,
        price: 100,
        discountPercentage: 0,
        gstPercentage: 12,
      );
      expect(a.finalPrice, 0.0);
    });
  });

  group('BillingCalc parsing', () {
    test('toDouble accepts num, numeric strings and junk', () {
      expect(BillingCalc.toDouble(3), 3.0);
      expect(BillingCalc.toDouble('12.50'), 12.5);
      expect(BillingCalc.toDouble(null), 0.0);
      expect(BillingCalc.toDouble('abc'), 0.0);
    });

    test('toDoubleOrNull keeps "missing" apart from zero', () {
      expect(BillingCalc.toDoubleOrNull(null), isNull);
      expect(BillingCalc.toDoubleOrNull('0'), 0.0);
    });

    test('round2 rounds to paise', () {
      expect(BillingCalc.round2(80.357), 80.36);
      expect(BillingCalc.round2(1.004), 1.0);
    });

    test('Money.qty drops a whole number\'s decimals', () {
      expect(Money.qty(2), '2');
      expect(Money.qty(2.5), '2.50');
    });
  });

  group('ReturnTotals (must match the backend or the refund is rejected)', () {
    ReturnRow row({
      required double billed,
      required double returned,
      double price = 50,
      double discount = 10,
    }) => ReturnRow(
      posSaleLineId: 'line-1',
      itemId: 'item-1',
      itemCode: 'I-1',
      itemName: 'Item',
      batchNumber: 'B1',
      expiryDate: null,
      uomName: 'Strip',
      locationId: 'loc-1',
      locationPath: 'A/1',
      billedQty: billed,
      billedFreeQty: 0,
      price: price,
      mrp: price,
      discountAmount: discount,
      gstPercentage: 12,
      lineTotal: billed * price - discount,
      returnQty: returned,
    );

    test(
      'line discount and invoice discount are pro-rated, total rounded to the rupee',
      () {
        final t = ReturnTotals.compute(
          [row(billed: 2, returned: 1)],
          saleInvoiceDiscount: 9,
          billNetTotal: 90,
        );
        expect(t.subtotal, 50.0);
        expect(t.lineDiscount, 5.0);
        expect(t.invoiceDiscount, 4.5);
        expect(t.total, 41.0); // 40.50 → nearest rupee
        expect(t.itemCount, 1.0);
      },
    );

    test('rows not being returned are ignored', () {
      final t = ReturnTotals.compute(
        [row(billed: 2, returned: 0)],
        saleInvoiceDiscount: 0,
        billNetTotal: 90,
      );
      expect(t.total, 0.0);
      expect(t.itemCount, 0.0);
    });

    test('a full return refunds the full line', () {
      final t = ReturnTotals.compute(
        [row(billed: 2, returned: 2)],
        saleInvoiceDiscount: 0,
        billNetTotal: 90,
      );
      expect(t.total, 90.0);
    });

    test('only traceable rows can be submitted', () {
      expect(row(billed: 2, returned: 1).canSubmit, isTrue);
      expect(row(billed: 2, returned: 0).canSubmit, isFalse);
    });
  });

  group('Status mapping', () {
    PosSaleModel sale(String status) => PosSaleModel.fromJson({
      'id': 's1',
      'status': status,
      'total_amount': '100.00',
    });

    test('bill statuses', () {
      expect(sale('draft').orderStatus, BillOrderStatus.draft);
      expect(sale('voided').orderStatus, BillOrderStatus.cancelled);
      expect(sale('cancelled').orderStatus, BillOrderStatus.cancelled);
      expect(sale('completed').orderStatus, BillOrderStatus.completed);
      expect(sale('completed').canBeReturned, isTrue);
      expect(sale('returned').isReturned, isTrue);
      expect(sale('returned').canBeReturned, isFalse);
      expect(sale('completed').totalAmount, 100.0);
    });

    test('a voided return always reads "Cancelled"', () {
      for (final s in ['voided', 'void', 'Cancelled', 'canceled']) {
        expect(CreditNoteModel.isVoidedStatus(s), isTrue, reason: s);
      }
      expect(CreditNoteModel.isVoidedStatus('completed'), isFalse);
      final note = CreditNoteModel.fromJson({'id': 'c1', 'status': 'voided'});
      expect(note.statusLabel, 'Cancelled');
    });
  });

  group('JwtHelper', () {
    String token(Map<String, dynamic> claims) {
      final body = base64Url
          .encode(utf8.encode(jsonEncode(claims)))
          .replaceAll('=', '');
      return 'Bearer header.$body.signature';
    }

    test('reads the user and warehouse ids', () {
      final t = token({'sub': 'user-1', 'wid': 'wh-1'});
      expect(JwtHelper.userId(t), 'user-1');
      expect(JwtHelper.warehouseId(t), 'wh-1');
    });

    test('a malformed token gives nothing instead of throwing', () {
      expect(JwtHelper.payload('not-a-token'), isEmpty);
      expect(JwtHelper.userId(''), isNull);
    });
  });
}
