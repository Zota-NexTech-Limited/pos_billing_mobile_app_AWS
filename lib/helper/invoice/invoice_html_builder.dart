import 'dart:convert';

import 'package:intl/intl.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/invoice/amount_in_words.dart';
import 'package:pos_billing/models/billing/pos_sale_model.dart';
import 'package:pos_billing/models/return_bill/credit_note_model.dart';

/// Shop / seller details printed on the invoice (from GET /warehouse/:id).
class InvoiceShop {
  final String name;
  final String address;
  final String phone;
  final String gstin;
  final String pan;
  final String state;
  final String stateCode;

  const InvoiceShop({
    this.name = '',
    this.address = '',
    this.phone = '',
    this.gstin = '',
    this.pan = '',
    this.state = '',
    this.stateCode = '',
  });
}

/// Bill To / Patient block.
class InvoiceCustomer {
  final String name;
  final String mobile;
  final String address;

  const InvoiceCustomer({
    this.name = '',
    this.mobile = '',
    this.address = '',
  });
}

/// What is being printed – a sale (tax invoice) or a return (credit note).
/// Both use the same template; only the header labels and the total label change.
class InvoiceDocument {
  final String title; // "TAX INVOICE" / "CREDIT NOTE"
  final String numberLabel; // "Invoice No." / "Credit Note No."
  final String number;
  final DateTime? date;
  final String paymentMode;
  final List<PosSaleLineModel> lines;
  final String remarks;
  final double netAmount;
  final String netLabel; // "Net Payable" / "Net Refund"
  final String referenceLabel; // extra header row, e.g. "Against Inv."
  final String referenceValue;

  const InvoiceDocument({
    required this.title,
    required this.numberLabel,
    required this.number,
    required this.date,
    required this.paymentMode,
    required this.lines,
    required this.remarks,
    required this.netAmount,
    required this.netLabel,
    this.referenceLabel = '',
    this.referenceValue = '',
  });

  /// A sale → tax invoice.
  factory InvoiceDocument.sale(SaleDetailModel d) => InvoiceDocument(
    title: 'TAX INVOICE',
    numberLabel: 'Invoice No.',
    number: d.sale.invoiceNumber,
    date: d.sale.created,
    paymentMode: d.paymentSummary,
    lines: [...d.paidLines, ...d.freeLines],
    remarks: d.sale.remarks,
    netAmount: d.sale.totalAmount,
    netLabel: 'Net Payable',
  );

  /// A return bill → credit note, same layout.
  factory InvoiceDocument.creditNote(CreditNoteDetailModel d) => InvoiceDocument(
    title: 'CREDIT NOTE',
    numberLabel: 'Credit Note No.',
    number: d.note.pcnNumber,
    date: d.note.created,
    paymentMode: d.refunds.map((r) => r.label).join(' + '),
    lines: d.lines,
    remarks: [
      if (d.note.reason.trim().isNotEmpty) 'Reason: ${d.note.reason.trim()}',
      d.note.remarks.trim(),
    ].where((r) => r.isNotEmpty).join(' · '),
    netAmount: d.note.totalAmount,
    netLabel: 'Net Refund',
    referenceLabel: 'Against Inv.',
    referenceValue: d.note.billInvoice,
  );
}

/// Fills `assets/billing_invoice_templet/pos_tax_invoice.html` with one bill.
///
/// Every value is HTML-escaped. The row between ITEM_ROW_START / ITEM_ROW_END is repeated
/// once per line. Lines that would print empty ("Mob: ", "Terms") are dropped.
class InvoiceHtmlBuilder {
  InvoiceHtmlBuilder._();

  static const _rowStart = '<!-- ITEM_ROW_START -->';
  static const _rowEnd = '<!-- ITEM_ROW_END -->';

  static final NumberFormat _money = NumberFormat('#,##,##0.00', 'en_IN');

  /// GST amounts are printed at 4 decimals.
  static final NumberFormat _tax = NumberFormat('#,##,##0.0000', 'en_IN');
  static final DateFormat _invoiceDate = DateFormat('dd-MM-yyyy hh:mm a');
  static final DateFormat _expiry = DateFormat('MM/yy');
  static const HtmlEscape _esc = HtmlEscape();

  static String build({
    required String template,
    required InvoiceDocument doc,
    required InvoiceShop shop,
    required InvoiceCustomer customer,
    required String logoSrc,
    String terms = '',
  }) {
    var html = template;

    // ---------- labels (sale vs return) ----------
    html = html.replaceFirst(
      _loose('<div class="doc-title">TAX INVOICE</div>'),
      '<div class="doc-title">${_esc.convert(doc.title)}</div>',
    );
    final numberRow = _loose(
      '<tr><td class="k">Invoice No.</td><td class="c">:</td><td>{{invoice_no}}</td></tr>',
    );
    html = html.replaceFirst(
      numberRow,
      '<tr><td class="k">${_esc.convert(doc.numberLabel)}</td><td class="c">:</td><td>{{invoice_no}}</td></tr>'
      '${doc.referenceValue.isEmpty ? '' : '<tr><td class="k">${_esc.convert(doc.referenceLabel)}</td><td class="c">:</td><td>${_esc.convert(doc.referenceValue)}</td></tr>'}',
    );
    html = html.replaceFirst(
      _loose('Net Payable (&#8377;)'),
      '${_esc.convert(doc.netLabel)} (&#8377;)',
    );

    // ---------- optional lines (removed when empty) ----------
    html = _keepIf(
      html,
      '<p class="shop-line">Ph: {{shop_phone}}</p>',
      shop.phone.isNotEmpty,
    );
    html = _replaceLine(
      html,
      'GSTIN: {{shop_gstin}} | PAN: {{shop_pan}} | State: {{shop_state}} ({{shop_state_code}})',
      _join([
        if (shop.gstin.isNotEmpty) 'GSTIN: ${shop.gstin}',
        if (shop.pan.isNotEmpty) 'PAN: ${shop.pan}',
        if (shop.state.isNotEmpty)
          shop.stateCode.isNotEmpty
              ? 'State: ${shop.state} (${shop.stateCode})'
              : 'State: ${shop.state}',
      ], ' | '),
      wrapper: '<p class="shop-line">',
    );
    html = _keepIf(
      html,
      '<p>Mob: {{customer_mobile}}</p>',
      customer.mobile.isNotEmpty,
    );
    html = _keepIf(
      html,
      '<p>{{customer_address}}</p>',
      customer.address.isNotEmpty,
    );
    html = _replaceLine(
      html,
      '{{seller_address}} · Ph: {{seller_phone}}',
      _join([
        shop.address,
        if (shop.phone.isNotEmpty) 'Ph: ${shop.phone}',
      ], ' · '),
      wrapper: '<p>',
    );
    html = _replaceLine(
      html,
      'GSTIN: {{seller_gstin}} · PAN: {{seller_pan}}',
      _join([
        if (shop.gstin.isNotEmpty) 'GSTIN: ${shop.gstin}',
        if (shop.pan.isNotEmpty) 'PAN: ${shop.pan}',
      ], ' · '),
      wrapper: '<p>',
    );
    html = _keepIf(
      html,
      '<p class="words-h">Terms</p>\n<p class="words-p">{{terms}}</p>',
      terms.trim().isNotEmpty,
    );
    html = _keepIf(
      html,
      '<p class="words-h">Remarks</p>\n<p class="words-p">{{remarks}}</p>',
      doc.remarks.trim().isNotEmpty,
    );

    // ---------- item rows ----------
    final lines = doc.lines;
    double taxable = 0, cgst = 0, sgst = 0, igst = 0;
    final rows = StringBuffer();
    final start = html.indexOf(_rowStart);
    final end = html.indexOf(_rowEnd);
    final rowTemplate = (start >= 0 && end > start)
        ? html.substring(start + _rowStart.length, end)
        : '';

    for (int i = 0; i < lines.length; i++) {
      final l = lines[i];
      final lineIgst = l.igstAmount ?? 0;
      // an inter-state line carries IGST only
      final lineCgst = lineIgst > 0 && l.cgstAmount == null ? 0.0 : l.cgst;
      final lineSgst = lineIgst > 0 && l.sgstAmount == null ? 0.0 : l.sgst;
      taxable += l.taxable;
      cgst += lineCgst;
      sgst += lineSgst;
      igst += lineIgst;

      if (rowTemplate.isEmpty) continue;
      rows.write(
        _fill(rowTemplate, {
          'sno': '${i + 1}',
          'item_name': l.displayName,
          'pack': l.uomName,
          'hsn': l.hsnCode,
          'batch': l.batchNumber,
          'exp': l.expiryDate == null ? '' : _expiry.format(l.expiryDate!),
          'qty': _qty(l),
          'rate': _money.format(l.unitPrice),
          'gst_percent': _rate(l.gstPercentage),
          'cgst': _tax.format(lineCgst),
          'sgst': _tax.format(lineSgst),
          'igst': _tax.format(lineIgst),
          'amount': _money.format(l.totalAmount),
        }),
      );
    }
    if (rowTemplate.isNotEmpty) {
      html = html.replaceRange(start, end + _rowEnd.length, rows.toString());
    }

    // ---------- totals: CGST / SGST rate only when every taxed line shares it ----------
    final rates = lines
        .where((l) => l.gstPercentage > 0)
        .map((l) => l.gstPercentage)
        .toSet();
    if (rates.length == 1) {
      final half = _rate(rates.first / 2);
      html = html
          .replaceAll('{{cgst_rate}}', half)
          .replaceAll('{{sgst_rate}}', half);
    } else {
      html = html
          .replaceAll(' @ {{cgst_rate}}%', '')
          .replaceAll(' @ {{sgst_rate}}%', '');
    }

    // ---------- everything else ----------
    html = _fill(html, {
      'logo_src': logoSrc,
      'shop_name': shop.name,
      'shop_address': shop.address,
      'shop_phone': shop.phone,
      'shop_gstin': shop.gstin,
      'shop_pan': shop.pan,
      'shop_state': shop.state,
      'shop_state_code': shop.stateCode,
      'invoice_no': doc.number,
      'invoice_date': doc.date == null
          ? ''
          : _invoiceDate.format(doc.date!.toLocal()),
      'payment_mode': doc.paymentMode,
      'customer_name': customer.name.isNotEmpty
          ? customer.name
          : 'Walk-in Customer',
      'customer_mobile': customer.mobile,
      'customer_address': customer.address,
      'seller_name': shop.name,
      'seller_address': shop.address,
      'seller_phone': shop.phone,
      'seller_gstin': shop.gstin,
      'seller_pan': shop.pan,
      'amount_in_words': AmountInWords.rupees(doc.netAmount),
      'terms': terms,
      'remarks': doc.remarks,
      'taxable_amount': _tax.format(BillingCalc.round4(taxable)),
      'total_cgst': _tax.format(BillingCalc.round4(cgst)),
      'total_sgst': _tax.format(BillingCalc.round4(sgst)),
      'total_igst': _tax.format(BillingCalc.round4(igst)),
      'net_payable': _money.format(doc.netAmount),
    });

    // any placeholder the template has that we don't know → blank
    return html.replaceAll(RegExp(r'\{\{\s*[a-zA-Z0-9_]+\s*\}\}'), '');
  }

  ///****************************************************
  /// Helpers

  /// Replace {{key}} with the escaped value. logo_src is a data URI, kept as is.
  static String _fill(String html, Map<String, String> values) {
    return html.replaceAllMapped(RegExp(r'\{\{\s*([a-zA-Z0-9_]+)\s*\}\}'), (m) {
      final key = m.group(1)!;
      if (!values.containsKey(key)) return m.group(0)!;
      final v = values[key]!;
      return key == 'logo_src' ? v.replaceAll('"', '%22') : _esc.convert(v);
    });
  }

  /// Drop [snippet] (whitespace-tolerant) when [keep] is false.
  static String _keepIf(String html, String snippet, bool keep) {
    if (keep) return html;
    return html.replaceFirst(_loose(snippet), '');
  }

  /// Swap a composite line's placeholder text for a ready-made, escaped string.
  /// When [text] is empty the whole `<p>` is removed.
  static String _replaceLine(
    String html,
    String placeholderText,
    String text, {
    required String wrapper,
  }) {
    final line = _loose('$wrapper$placeholderText</p>');
    if (!line.hasMatch(html)) return html; // template changed – fall back to plain fill
    return html.replaceFirst(
      line,
      text.isEmpty ? '' : '$wrapper${_esc.convert(text)}</p>',
    );
  }

  /// Matches [s] with any run of whitespace where it has whitespace.
  static RegExp _loose(String s) {
    final parts = s.trim().split(RegExp(r'\s+')).map(RegExp.escape);
    return RegExp(parts.join(r'\s+'));
  }

  static String _join(List<String> parts, String sep) =>
      parts.where((p) => p.trim().isNotEmpty).join(sep);

  static String _qty(PosSaleLineModel l) {
    final paid = l.quantity > 0 ? Money.qty(l.quantity) : '';
    final free = l.freeQuantity > 0 ? '${Money.qty(l.freeQuantity)} free' : '';
    if (paid.isEmpty) return free.isEmpty ? '0' : free;
    return free.isEmpty ? paid : '$paid + $free';
  }

  /// 12 → "12", 2.5 → "2.5"
  static String _rate(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : _trim(v.toStringAsFixed(2));

  static String _trim(String s) =>
      s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
}
