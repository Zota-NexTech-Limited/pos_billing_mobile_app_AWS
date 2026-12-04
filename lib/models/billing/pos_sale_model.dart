import 'package:pos_billing/helper/billing_calc.dart';

enum BillOrderStatus { completed, draft, cancelled }

enum BillPaymentStatus { paid, unpaid, partial }

extension BillOrderStatusX on BillOrderStatus {
  String get label => switch (this) {
    BillOrderStatus.completed => 'Completed',
    BillOrderStatus.draft => 'Draft',
    BillOrderStatus.cancelled => 'Cancelled',
  };
}

extension BillPaymentStatusX on BillPaymentStatus {
  String get label => switch (this) {
    BillPaymentStatus.paid => 'Paid',
    BillPaymentStatus.unpaid => 'Unpaid',
    BillPaymentStatus.partial => 'Partial',
  };
}

/// One POS sale (bill) header – a row of GET /pos/sales, or `data.sale` of GET /pos/sales/:id.
class PosSaleModel {
  final String id;
  final String invoiceNumber;
  final String customerPartyId;
  final String customerPhone;
  final String warehouseId;
  final String priceListId;
  final String doctorId;
  final String doctorName;
  final String prescriptionUrl;
  final String status;
  final String paymentStatusRaw;
  final String paymentMethod;
  final String remarks;
  final double invoiceDiscountPercentage;
  final double invoiceDiscountAmount;
  final double schemeDiscountAmount;
  final double totalAmount;
  final String createdBy;
  final String updatedBy;
  final DateTime? created;
  final DateTime? updated;

  /// Resolved after loading (GET /parties/:id) – the list API only carries the id.
  String customerName;

  PosSaleModel({
    required this.id,
    required this.invoiceNumber,
    required this.customerPartyId,
    required this.customerPhone,
    required this.warehouseId,
    required this.priceListId,
    required this.doctorId,
    required this.doctorName,
    required this.prescriptionUrl,
    required this.status,
    required this.paymentStatusRaw,
    required this.paymentMethod,
    required this.remarks,
    required this.invoiceDiscountPercentage,
    required this.invoiceDiscountAmount,
    required this.schemeDiscountAmount,
    required this.totalAmount,
    required this.createdBy,
    required this.updatedBy,
    required this.created,
    required this.updated,
    this.customerName = '',
  });

  factory PosSaleModel.fromJson(Map<String, dynamic> json) => PosSaleModel(
    id: json['id']?.toString() ?? '',
    invoiceNumber: json['invoice_number']?.toString() ?? '',
    customerPartyId: json['customer_party_id']?.toString() ?? '',
    customerPhone: json['customer_phone']?.toString() ?? '',
    warehouseId: json['warehouse_id']?.toString() ?? '',
    priceListId: json['price_list_id']?.toString() ?? '',
    doctorId: json['doctor_id']?.toString() ?? '',
    doctorName: json['doctor_name']?.toString() ?? '',
    prescriptionUrl: json['prescription_url']?.toString() ?? '',
    status: json['status']?.toString() ?? '',
    paymentStatusRaw: json['payment_status']?.toString() ?? '',
    paymentMethod: json['payment_method']?.toString() ?? '',
    remarks: json['remarks']?.toString() ?? '',
    invoiceDiscountPercentage: BillingCalc.toDouble(
      json['invoice_discount_percentage'],
    ),
    invoiceDiscountAmount: BillingCalc.toDouble(
      json['invoice_discount_amount'],
    ),
    schemeDiscountAmount: BillingCalc.toDouble(json['scheme_discount_amount']),
    totalAmount: BillingCalc.toDouble(json['total_amount']),
    createdBy: json['created_by']?.toString() ?? '',
    updatedBy: json['updated_by']?.toString() ?? '',
    created: DateTime.tryParse(json['created']?.toString() ?? ''),
    updated: DateTime.tryParse(json['updated']?.toString() ?? ''),
  );

  /// 'voided' is as dead as 'cancelled'.
  BillOrderStatus get orderStatus {
    final s = status.toLowerCase();
    if (s.contains('cancel') || s.contains('void'))
      return BillOrderStatus.cancelled;
    if (s.contains('draft')) return BillOrderStatus.draft;
    return BillOrderStatus.completed;
  }

  BillPaymentStatus get paymentStatus {
    final s = paymentStatusRaw.toLowerCase();
    if (s.contains('partial')) return BillPaymentStatus.partial;
    if (s.contains('unpaid')) return BillPaymentStatus.unpaid;
    if (s.contains('paid')) return BillPaymentStatus.paid;
    return orderStatus == BillOrderStatus.completed
        ? BillPaymentStatus.paid
        : BillPaymentStatus.unpaid;
  }

  /// The backend moves a sale to returned / partially_returned once a credit note is posted.
  /// Only one return is allowed per bill.
  bool get isReturned => status == 'returned' || status == 'partially_returned';

  bool get canBeReturned =>
      orderStatus == BillOrderStatus.completed && !isReturned;

  bool get hasPrescription =>
      doctorName.isNotEmpty || prescriptionUrl.isNotEmpty;

  /// Customer name → phone → "Walk-in".
  String get displayCustomer {
    if (customerName.isNotEmpty) return customerName;
    if (customerPhone.isNotEmpty) return customerPhone;
    return 'Walk-in customer';
  }

  String get paymentMethodLabel {
    final m = paymentMethod.trim();
    if (m.isEmpty) return '';
    if (m.toLowerCase() == 'split') return 'Split';
    return m[0].toUpperCase() + m.substring(1);
  }
}

/// A line of GET /pos/sales/:id (or the PATCH / save responses). Only ids come from the API –
/// display names are filled in by BillingRepository.
class PosSaleLineModel {
  final String id;
  final String itemId;
  final String batchId;
  final String locationId;
  final String uomGroupLineId;
  final double quantity;
  final double freeQuantity;
  final double unitPrice;
  final double discountPercentage;
  final double discountAmount;
  final String hsnCode;
  final double gstPercentage;
  final double taxAmount;
  final double? taxableAmount;
  final double? cgstAmount;
  final double? sgstAmount;
  final double? igstAmount;
  final double totalAmount;
  final String itemSchedule;
  final String manufacturerName;
  final String schemeId;

  /// The raw line, kept so scheme free-goods lines can be re-sent exactly as the draft holds them.
  final Map<String, dynamic> raw;

  // resolved
  String itemCode = '';
  String itemName = '';
  String genericName = '';
  String uomGroupId = '';
  String uomName = '';
  String batchNumber = '';
  DateTime? expiryDate;
  double mrp = 0;
  String locationPath = '';

  PosSaleLineModel({
    required this.id,
    required this.itemId,
    required this.batchId,
    required this.locationId,
    required this.uomGroupLineId,
    required this.quantity,
    required this.freeQuantity,
    required this.unitPrice,
    required this.discountPercentage,
    required this.discountAmount,
    required this.hsnCode,
    required this.gstPercentage,
    required this.taxAmount,
    required this.taxableAmount,
    required this.cgstAmount,
    required this.sgstAmount,
    required this.igstAmount,
    required this.totalAmount,
    required this.itemSchedule,
    required this.manufacturerName,
    required this.schemeId,
    required this.raw,
  });

  factory PosSaleLineModel.fromJson(Map<String, dynamic> json) =>
      PosSaleLineModel(
        id: json['id']?.toString() ?? '',
        itemId: json['item_id']?.toString() ?? '',
        batchId: json['batch_id']?.toString() ?? '',
        locationId: json['location_id']?.toString() ?? '',
        uomGroupLineId: json['uom_group_line_id']?.toString() ?? '',
        quantity: BillingCalc.toDouble(json['quantity']),
        freeQuantity: BillingCalc.toDouble(json['free_quantity']),
        unitPrice: BillingCalc.toDouble(json['unit_price']),
        discountPercentage: BillingCalc.toDouble(json['discount_percentage']),
        discountAmount: BillingCalc.toDouble(json['discount_amount']),
        hsnCode: json['hsn_code']?.toString() ?? '',
        gstPercentage: BillingCalc.toDouble(json['gst_percentage']),
        taxAmount: BillingCalc.toDouble(json['tax_amount']),
        taxableAmount: BillingCalc.toDoubleOrNull(json['taxable_amount']),
        cgstAmount: BillingCalc.toDoubleOrNull(json['cgst_amount']),
        sgstAmount: BillingCalc.toDoubleOrNull(json['sgst_amount']),
        igstAmount: BillingCalc.toDoubleOrNull(json['igst_amount']),
        totalAmount: BillingCalc.toDouble(json['total_amount']),
        itemSchedule: json['item_schedule']?.toString() ?? '',
        manufacturerName: json['manufacturer_name']?.toString() ?? '',
        schemeId: json['scheme_id']?.toString() ?? '',
        raw: json,
      );

  /// A scheme's free-goods line: quantity 0, free_quantity > 0, scheme_id set.
  bool get isFreeGoods => schemeId.isNotEmpty && quantity == 0;

  double get gross => BillingCalc.round2(unitPrice * quantity);

  double get taxable =>
      taxableAmount ?? BillingCalc.round4(totalAmount - taxAmount);

  double get cgst => cgstAmount ?? BillingCalc.round4(taxAmount / 2);

  double get sgst => sgstAmount ?? BillingCalc.round4(taxAmount / 2);

  String get displayName => itemName.isNotEmpty
      ? itemName
      : (itemCode.isNotEmpty ? itemCode : 'Item');
}

class SalePaymentModel {
  final String paymentMode;
  final double amount;

  const SalePaymentModel({required this.paymentMode, required this.amount});

  factory SalePaymentModel.fromJson(Map<String, dynamic> json) =>
      SalePaymentModel(
        paymentMode: json['payment_mode']?.toString() ?? '',
        amount: BillingCalc.toDouble(json['amount']),
      );

  String get label =>
      paymentMode == 'loyalty_points' ? 'Loyalty Points' : paymentMode;
}

/// GET /pos/sales/:id with every id resolved to a display name.
class SaleDetailModel {
  final PosSaleModel sale;
  final List<PosSaleLineModel> lines;
  final List<SalePaymentModel> payments;

  const SaleDetailModel({
    required this.sale,
    required this.lines,
    required this.payments,
  });

  List<PosSaleLineModel> get paidLines =>
      lines.where((l) => !l.isFreeGoods).toList();

  List<PosSaleLineModel> get freeLines =>
      lines.where((l) => l.isFreeGoods).toList();

  double get grossTotal => lines.fold(0.0, (s, l) => s + l.gross);

  double get lineDiscountTotal =>
      lines.fold(0.0, (s, l) => s + l.discountAmount);

  double get linesTotal => lines.fold(0.0, (s, l) => s + l.totalAmount);

  double get taxableTotal =>
      BillingCalc.round4(lines.fold(0.0, (s, l) => s + l.taxable));

  double get cgstTotal =>
      BillingCalc.round4(lines.fold(0.0, (s, l) => s + l.cgst));

  double get sgstTotal =>
      BillingCalc.round4(lines.fold(0.0, (s, l) => s + l.sgst));

  double get taxTotal => lines.fold(0.0, (s, l) => s + l.taxAmount);

  /// What the invoice-level discount took off – the stored amount, or the % of the lines.
  double get invoiceDiscount {
    if (sale.invoiceDiscountAmount > 0) return sale.invoiceDiscountAmount;
    if (sale.invoiceDiscountPercentage > 0) {
      return BillingCalc.round2(
        (linesTotal - sale.schemeDiscountAmount) *
            sale.invoiceDiscountPercentage /
            100,
      );
    }
    return 0;
  }

  double get roundOff => BillingCalc.round2(
    sale.totalAmount -
        (linesTotal - sale.schemeDiscountAmount - invoiceDiscount),
  );

  String get paymentSummary {
    if (payments.isNotEmpty) return payments.map((p) => p.label).join(' + ');
    return sale.paymentMethodLabel;
  }
}
