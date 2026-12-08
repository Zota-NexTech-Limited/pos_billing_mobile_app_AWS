import 'package:flutter/material.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/models/billing/pos_sale_model.dart';

int _uidSeed = 0;

/// One editable item line on the bill being built.
///
/// [price] / [gstPercentage] start as an estimate from the item master and are replaced by the
/// server's price-list figures after every draft save (lines never send unit_price – the server
/// prices them).
class BillRow {
  final int uid;
  final String itemId;
  final String itemCode;
  final String itemName;
  final String genericName;
  final String batchId;
  final String batchNumber;
  final DateTime? expiryDate;
  final String locationId;
  final String locationPath;
  final String uomGroupLineId;
  final String uomName;
  final String hsnCode;
  final String mfgName;
  final String schedule;
  double? availQty;
  double qty;
  double freeQty;
  double price;
  double mrp;
  double discountPercentage;
  double gstPercentage;

  /// True once the server has priced this line.
  bool priced;

  BillRow({
    int? uid,
    required this.itemId,
    required this.itemCode,
    required this.itemName,
    this.genericName = '',
    required this.batchId,
    required this.batchNumber,
    required this.expiryDate,
    required this.locationId,
    required this.locationPath,
    required this.uomGroupLineId,
    required this.uomName,
    required this.hsnCode,
    required this.mfgName,
    this.schedule = '',
    required this.availQty,
    required this.qty,
    this.freeQty = 0,
    required this.price,
    required this.mrp,
    required this.discountPercentage,
    this.gstPercentage = 0,
    this.priced = false,
  }) : uid = uid ?? ++_uidSeed;

  /// Resume a saved draft line.
  factory BillRow.fromSaleLine(PosSaleLineModel l) => BillRow(
    itemId: l.itemId,
    itemCode: l.itemCode,
    itemName: l.itemName,
    genericName: l.genericName,
    batchId: l.batchId,
    batchNumber: l.batchNumber,
    expiryDate: l.expiryDate,
    locationId: l.locationId,
    locationPath: l.locationPath,
    uomGroupLineId: l.uomGroupLineId,
    uomName: l.uomName,
    hsnCode: l.hsnCode,
    mfgName: l.manufacturerName,
    schedule: l.itemSchedule,
    availQty: null,
    qty: l.quantity,
    freeQty: l.freeQuantity,
    price: l.unitPrice,
    mrp: l.mrp,
    discountPercentage: l.discountPercentage,
    gstPercentage: l.gstPercentage,
    priced: true,
  );

  LineAmounts get amounts => BillingCalc.lineAmounts(
    qty: qty,
    price: price,
    discountPercentage: discountPercentage,
    gstPercentage: gstPercentage,
  );

  String get displayName => itemName.isNotEmpty ? itemName : itemCode;

  bool get isNearExpiry {
    if (expiryDate == null) return false;
    return expiryDate!.difference(DateTime.now()).inDays < 90;
  }

  /// Same key the web app matches server lines with.
  bool matches(PosSaleLineModel l) =>
      l.itemId == itemId && l.batchId == batchId && l.locationId == locationId;

  /// POST /pos/sales/:id/save and PATCH /pos/sales/:id line shape.
  ///
  /// [headerPct] = the bill's Header Discount as a % – it has no field of its own, it rides on
  /// every line by adding its percentage points to the line's own Disc % (same as the web).
  Map<String, dynamic> toLineJson({double headerPct = 0}) {
    final gross = BillingCalc.round2(qty * price);
    final pct = BillingCalc.round2(discountPercentage + headerPct);
    return {
      'item_id': itemId,
      'batch_id': batchId.isEmpty ? null : batchId,
      'location_id': locationId,
      'uom_group_line_id': uomGroupLineId,
      'quantity': qty,
      'free_quantity': freeQty,
      'discount_percentage': pct,
      'discount_amount': BillingCalc.round2(gross * pct / 100),
      'gst_percentage': gstPercentage,
    };
  }

  /// Copy the server's price / tax onto this row after a draft save. The discount stays the
  /// cashier's own (the server's copy also carries the header discount folded in).
  /// [keepQty]: the cashier changed the quantity after this save was sent, so the reply's
  /// quantity is stale – keep the cashier's (the queued save sends it).
  void syncFrom(PosSaleLineModel l, {bool keepQty = false}) {
    if (!keepQty) {
      qty = l.quantity;
      freeQty = l.freeQuantity;
    }
    price = l.unitPrice;
    gstPercentage = l.gstPercentage;
    priced = true;
  }

  /// Change the batch (and so the stock location) of this line.
  BillRow withBatch({
    required String batchId,
    required String batchNumber,
    required DateTime? expiryDate,
    required String locationId,
    required String locationPath,
    required double mrp,
    required double? availQty,
  }) => BillRow(
    uid: uid,
    itemId: itemId,
    itemCode: itemCode,
    itemName: itemName,
    genericName: genericName,
    batchId: batchId,
    batchNumber: batchNumber,
    expiryDate: expiryDate,
    locationId: locationId,
    locationPath: locationPath,
    uomGroupLineId: uomGroupLineId,
    uomName: uomName,
    hsnCode: hsnCode,
    mfgName: mfgName,
    schedule: schedule,
    availQty: availQty,
    qty: qty,
    freeQty: freeQty,
    price: price,
    mrp: mrp > 0 ? mrp : this.mrp,
    discountPercentage: discountPercentage,
    gstPercentage: gstPercentage,
    priced: false,
  );
}

/// How the invoice discount was typed in.
enum DiscountUnit { percent, amount }

/// Whole-bill totals – the same chain as the web screen:
/// lines (own Disc %) → Header Discount (folded into every line) → Invoice Discount → rounded
/// to the rupee.
class BillTotals {
  final double gross;
  final double lineDiscount;
  final double linesTotal;
  final double headerPct;
  final double headerDiscount;
  final double afterHeader;
  final double taxable;
  final double cgst;
  final double sgst;
  final double tax;
  final double invoiceDiscount;
  final double grandTotal;
  final double roundOff;
  final double itemCount;

  const BillTotals({
    required this.gross,
    required this.lineDiscount,
    required this.linesTotal,
    required this.headerPct,
    required this.headerDiscount,
    required this.afterHeader,
    required this.taxable,
    required this.cgst,
    required this.sgst,
    required this.tax,
    required this.invoiceDiscount,
    required this.grandTotal,
    required this.roundOff,
    required this.itemCount,
  });

  /// Header Discount always becomes a % – typed in ₹ it's re-expressed as a share of the lines.
  static double headerPercent(
    double linesTotal,
    double value,
    DiscountUnit unit,
  ) {
    if (unit == DiscountUnit.percent) return value;
    return linesTotal > 0 ? BillingCalc.round2(value / linesTotal * 100) : 0.0;
  }

  factory BillTotals.compute(
    List<BillRow> rows, {
    double headerValue = 0,
    DiscountUnit headerUnit = DiscountUnit.percent,
    double invoiceValue = 0,
    DiscountUnit invoiceUnit = DiscountUnit.amount,
  }) {
    double gross = 0, lineDisc = 0, lines = 0, count = 0;
    for (final r in rows) {
      final a = r.amounts;
      gross += a.gross;
      lineDisc += a.discount;
      lines += a.total;
      count += r.qty;
    }
    final hPct = headerPercent(lines, headerValue, headerUnit);

    // what the server will store per line, header discount included
    double after = 0, taxable = 0, cgst = 0, sgst = 0, tax = 0;
    for (final r in rows) {
      final a = BillingCalc.lineAmounts(
        qty: r.qty,
        price: r.price,
        discountPercentage: BillingCalc.round2(r.discountPercentage + hPct),
        gstPercentage: r.gstPercentage,
      );
      after += a.total;
      taxable += a.taxable;
      cgst += a.cgst;
      sgst += a.sgst;
      tax += a.tax;
    }

    final invDisc = BillingCalc.round2(
      invoiceUnit == DiscountUnit.percent
          ? after * invoiceValue / 100
          : invoiceValue,
    );
    final preRound = (after - invDisc) < 0 ? 0.0 : after - invDisc;
    final grand = preRound.roundToDouble();
    return BillTotals(
      gross: BillingCalc.round2(gross),
      lineDiscount: BillingCalc.round2(lineDisc),
      linesTotal: BillingCalc.round2(lines),
      headerPct: hPct,
      headerDiscount: BillingCalc.round2(lines - after),
      afterHeader: BillingCalc.round2(after),
      taxable: BillingCalc.round4(taxable),
      cgst: BillingCalc.round4(cgst),
      sgst: BillingCalc.round4(sgst),
      tax: BillingCalc.round4(tax),
      invoiceDiscount: invDisc,
      grandTotal: grand,
      roundOff: BillingCalc.round2(grand - preRound),
      itemCount: count,
    );
  }
}

/// Payment / refund modes – the first four are the web app's, in the same order.
/// [online] exists only on a Paytm machine (Config.isForPaytmDevice): it is paid on the
/// machine and recorded as the Card / UPI the machine reports (see PaymentEntry.apiMode).
enum PaymentMode { cash, card, upi, credit, online }

extension PaymentModeX on PaymentMode {
  /// Value sent as payment_mode.
  String get apiValue => switch (this) {
    PaymentMode.cash => 'Cash',
    PaymentMode.card => 'Card',
    PaymentMode.upi => 'UPI',
    PaymentMode.credit => 'Credit',
    PaymentMode.online => 'UPI', // replaced by what the Paytm machine reports
  };

  String get label => this == PaymentMode.online ? 'Online' : apiValue;

  IconData get icon => switch (this) {
    PaymentMode.cash => Icons.payments_rounded,
    PaymentMode.card => Icons.credit_card_rounded,
    PaymentMode.upi => Icons.qr_code_2_rounded,
    PaymentMode.credit => Icons.account_balance_rounded,
    PaymentMode.online => Icons.contactless_rounded,
  };

  /// Card / UPI can carry a reference number.
  bool get hasReference => this == PaymentMode.card || this == PaymentMode.upi;
}

class PaymentEntry {
  final PaymentMode mode;
  final double amount;
  final String reference;

  /// Overrides [mode]'s payment_mode – the Card / UPI a Paytm machine payment was made with.
  final String? apiMode;

  const PaymentEntry({
    required this.mode,
    required this.amount,
    this.reference = '',
    this.apiMode,
  });

  Map<String, dynamic> toJson({bool withReference = true}) => {
    'payment_mode': apiMode ?? mode.apiValue,
    'amount': BillingCalc.round2(amount),
    if (withReference && reference.trim().isNotEmpty)
      'transaction_id': reference.trim(),
  };
}
