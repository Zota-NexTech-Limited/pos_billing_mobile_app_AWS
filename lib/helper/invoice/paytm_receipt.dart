import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/invoice/invoice_html_builder.dart';
import 'package:pos_billing/helper/paytm_edc.dart';
import 'package:pos_billing/models/billing/pos_sale_model.dart';

/// The short receipt printed on the Paytm machine's built-in (58 mm) printer after a bill is
/// paid: shop, bill no. / date / customer, items, totals and how it was paid.
class PaytmReceipt {
  PaytmReceipt._();

  static const String _rule = '--------------------------------';

  static List<PaytmPrintLine> forSale(SaleDetailModel d, InvoiceShop shop) {
    final s = d.sale;
    final lines = <PaytmPrintLine>[
      if (shop.name.isNotEmpty)
        PaytmPrintLine(shop.name, bold: true, size: 'big', align: 'center'),
      if (shop.address.isNotEmpty)
        PaytmPrintLine(shop.address, size: 'small', align: 'center'),
      if (shop.phone.isNotEmpty)
        PaytmPrintLine('Ph: ${shop.phone}', size: 'small', align: 'center'),
      if (shop.gstin.isNotEmpty)
        PaytmPrintLine('GSTIN: ${shop.gstin}', size: 'small', align: 'center'),
      const PaytmPrintLine('TAX INVOICE', bold: true, align: 'center'),
      const PaytmPrintLine(_rule),
      PaytmPrintLine('Bill No', right: s.invoiceNumber.isEmpty ? '—' : s.invoiceNumber),
      PaytmPrintLine('Date', right: BillDateFormat.dateTime(s.created)),
      if (s.customerName.isNotEmpty) PaytmPrintLine('Customer', right: s.customerName),
      if (s.customerPhone.isNotEmpty) PaytmPrintLine('Mobile', right: s.customerPhone),
      const PaytmPrintLine(_rule),
    ];

    for (final l in d.lines) {
      final name = l.itemName.isNotEmpty ? l.itemName : l.itemCode;
      lines.add(PaytmPrintLine(l.isFreeGoods ? '$name (FREE)' : name, bold: true));
      final qty = '${Money.qty(l.isFreeGoods ? l.freeQuantity : l.quantity)}${l.uomName.isEmpty ? '' : ' ${l.uomName}'}';
      lines.add(
        PaytmPrintLine(
          '  $qty x ${Money.format(l.unitPrice)}'
          '${l.batchNumber.isEmpty ? '' : ' B:${l.batchNumber}'}',
          right: Money.format(l.totalAmount),
          size: 'small',
        ),
      );
    }

    lines.add(const PaytmPrintLine(_rule));
    lines.add(PaytmPrintLine('Items total', right: Money.format(d.linesTotal)));
    if (s.schemeDiscountAmount > 0) {
      lines.add(PaytmPrintLine('Scheme discount', right: '-${Money.format(s.schemeDiscountAmount)}'));
    }
    if (d.invoiceDiscount > 0) {
      lines.add(PaytmPrintLine('Discount', right: '-${Money.format(d.invoiceDiscount)}'));
    }
    if (d.roundOff.abs() >= 0.01) {
      lines.add(PaytmPrintLine('Round off', right: Money.format(d.roundOff)));
    }
    lines.add(PaytmPrintLine('TOTAL', right: Money.format(s.totalAmount), bold: true, size: 'big'));
    if (d.taxTotal > 0) {
      lines.add(PaytmPrintLine('Incl. GST', right: Money.format(d.taxTotal), size: 'small'));
    }
    lines.add(const PaytmPrintLine(_rule));
    if (d.payments.isNotEmpty) {
      for (final p in d.payments) {
        lines.add(PaytmPrintLine('Paid · ${p.label}', right: Money.format(p.amount)));
      }
    } else {
      lines.add(PaytmPrintLine('Paid by', right: d.paymentSummary));
    }
    lines.add(const PaytmPrintLine(_rule));
    lines.add(const PaytmPrintLine('Thank you! Visit again', align: 'center'));
    lines.add(const PaytmPrintLine(' '));
    lines.add(const PaytmPrintLine(' '));
    return lines;
  }
}
