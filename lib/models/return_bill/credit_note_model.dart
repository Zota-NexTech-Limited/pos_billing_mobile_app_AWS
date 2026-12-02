import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/models/billing/pos_sale_model.dart';

/// POS credit note (Return Bill) header – row of GET /pos/credit-notes or
/// `data.creditNote` of GET /pos/credit-notes/:id.
class CreditNoteModel {
  final String id;
  final String pcnNumber;
  final String posSaleId;
  final String customerPartyId;
  final String customerPhone;
  final String warehouseId;
  final double totalAmount;
  final String status;
  final String reason;
  final String remarks;
  final String createdBy;
  final String updatedBy;
  final DateTime? created;
  final DateTime? updated;

  // resolved
  String customerName;
  String billInvoice;

  CreditNoteModel({
    required this.id,
    required this.pcnNumber,
    required this.posSaleId,
    required this.customerPartyId,
    required this.customerPhone,
    required this.warehouseId,
    required this.totalAmount,
    required this.status,
    required this.reason,
    required this.remarks,
    required this.createdBy,
    required this.updatedBy,
    required this.created,
    required this.updated,
    this.customerName = '',
    this.billInvoice = '',
  });

  factory CreditNoteModel.fromJson(Map<String, dynamic> json) => CreditNoteModel(
        id: json['id']?.toString() ?? '',
        pcnNumber: json['pcn_number']?.toString() ?? '',
        posSaleId: json['pos_sale_id']?.toString() ?? '',
        customerPartyId: json['customer_party_id']?.toString() ?? '',
        customerPhone: json['customer_phone']?.toString() ?? '',
        warehouseId: json['warehouse_id']?.toString() ?? '',
        totalAmount: BillingCalc.toDouble(json['total_amount']),
        status: json['status']?.toString() ?? '',
        reason: json['reason']?.toString() ?? '',
        remarks: json['remarks']?.toString() ?? '',
        createdBy: json['created_by']?.toString() ?? '',
        updatedBy: json['updated_by']?.toString() ?? '',
        created: DateTime.tryParse(json['created']?.toString() ?? ''),
        updated: DateTime.tryParse(json['updated']?.toString() ?? ''),
      );

  /// Statuses the backend uses for a voided return (POST /pos/credit-notes/:id/void).
  static const voidedStatuses = {'voided', 'void', 'cancelled', 'canceled'};

  static bool isVoidedStatus(String status) => voidedStatuses.contains(status.trim().toLowerCase());

  bool get isVoided => isVoidedStatus(status);

  /// A voided return always reads "Cancelled".
  String get statusLabel {
    if (isVoided) return 'Cancelled';
    return status.isEmpty ? '—' : status[0].toUpperCase() + status.substring(1);
  }

  String get displayCustomer {
    if (customerName.isNotEmpty) return customerName;
    if (customerPhone.isNotEmpty) return customerPhone;
    return 'Walk-in customer';
  }
}

/// Line of GET /pos/credit-notes/:id. Same shape as a sale line, so names are resolved the same way.
class CreditNoteDetailModel {
  final CreditNoteModel note;
  final List<PosSaleLineModel> lines;
  final List<SalePaymentModel> refunds;

  const CreditNoteDetailModel({required this.note, required this.lines, required this.refunds});
}

/// One line of the bill being returned (built from the original sale line).
class ReturnRow {
  final String posSaleLineId;
  final String itemId;
  final String itemCode;
  final String itemName;
  final String batchNumber;
  final DateTime? expiryDate;
  final String uomName;
  final String locationId;
  final String locationPath;
  final double billedQty;
  final double billedFreeQty;
  final double price;
  final double mrp;
  final double discountAmount;
  final double gstPercentage;
  final double lineTotal;

  /// The original bill line (for the details sheet).
  final PosSaleLineModel? source;
  double returnQty;
  double freeQty;

  ReturnRow({
    required this.posSaleLineId,
    required this.itemId,
    required this.itemCode,
    required this.itemName,
    required this.batchNumber,
    required this.expiryDate,
    required this.uomName,
    required this.locationId,
    required this.locationPath,
    required this.billedQty,
    required this.billedFreeQty,
    required this.price,
    required this.mrp,
    required this.discountAmount,
    required this.gstPercentage,
    required this.lineTotal,
    required this.returnQty,
    this.source,
    this.freeQty = 0,
  });

  /// Defaults to a full return of the billed quantity.
  factory ReturnRow.fromSaleLine(PosSaleLineModel l) => ReturnRow(
        posSaleLineId: l.id,
        itemId: l.itemId,
        itemCode: l.itemCode,
        itemName: l.itemName,
        batchNumber: l.batchNumber,
        expiryDate: l.expiryDate,
        uomName: l.uomName,
        locationId: l.locationId,
        locationPath: l.locationPath,
        billedQty: l.quantity,
        billedFreeQty: l.freeQuantity,
        price: l.unitPrice,
        mrp: l.mrp,
        discountAmount: l.discountAmount,
        gstPercentage: l.gstPercentage,
        lineTotal: l.totalAmount,
        returnQty: l.quantity,
        source: l,
      );

  String get displayName => itemName.isNotEmpty ? itemName : itemCode;

  bool get isSelected => returnQty > 0 || freeQty > 0;

  /// The backend only accepts lines it can trace back and put back into a location.
  bool get canSubmit => isSelected && posSaleLineId.isNotEmpty && locationId.isNotEmpty;

  Map<String, dynamic> toLineJson(String reason) => {
        'pos_sale_line_id': posSaleLineId,
        'quantity': returnQty,
        'free_quantity': freeQty,
        'location_id': locationId,
        'reason': reason,
      };
}

/// Refund total – mirrors the backend's createPosReturn exactly, otherwise it rejects the
/// return with "Refunds must equal the credit note total":
///   per returned line: gross = qty × price, discount = line discount × (qty / billed)
///   invoice discount pro-rated once over the returned net vs the whole bill's net
///   grand total rounded to the nearest RUPEE.
class ReturnTotals {
  final double subtotal;
  final double lineDiscount;
  final double invoiceDiscount;
  final double total;
  final double itemCount;

  const ReturnTotals({
    required this.subtotal,
    required this.lineDiscount,
    required this.invoiceDiscount,
    required this.total,
    required this.itemCount,
  });

  factory ReturnTotals.compute(List<ReturnRow> rows, {required double saleInvoiceDiscount, required double billNetTotal}) {
    double subtotal = 0, lineDisc = 0, returnedNet = 0, count = 0;
    for (final r in rows) {
      if (r.returnQty <= 0 || r.billedQty <= 0) continue;
      final gross = r.returnQty * r.price;
      final disc = r.discountAmount * (r.returnQty / r.billedQty);
      subtotal += BillingCalc.round2(gross);
      lineDisc += BillingCalc.round2(disc);
      returnedNet += gross - disc;
      count += r.returnQty;
    }
    final invDisc = saleInvoiceDiscount > 0 && billNetTotal > 0
        ? BillingCalc.round2(saleInvoiceDiscount * returnedNet / billNetTotal)
        : 0.0;
    final total = (subtotal - lineDisc - invDisc).roundToDouble();
    return ReturnTotals(
      subtotal: BillingCalc.round2(subtotal),
      lineDiscount: BillingCalc.round2(lineDisc),
      invoiceDiscount: invDisc,
      total: total < 0 ? 0.0 : total,
      itemCount: count,
    );
  }
}
