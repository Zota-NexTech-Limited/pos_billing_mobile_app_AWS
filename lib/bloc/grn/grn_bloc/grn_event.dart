part of 'grn_bloc.dart';

sealed class GrnEvent extends Equatable {
  const GrnEvent();
  @override
  List<Object?> get props => [];
}

///********************************************************
/// GRN list (GET /purchase/receipts, every page)
class GetGrnListEvent extends GrnEvent {
  final int seq;
  const GetGrnListEvent({required this.seq});

  @override
  List<Object?> get props => [seq];
}

///********************************************************
/// GRN detail (GET /purchase/receipts/:id)
class GetGrnDetailEvent extends GrnEvent {
  final String id;
  const GetGrnDetailEvent({required this.id});

  @override
  List<Object?> get props => [id];
}

///********************************************************
/// New GRN: the store's receiving bin / type / GST state
class LoadGrnStoreEvent extends GrnEvent {
  const LoadGrnStoreEvent();
}

///********************************************************
/// New GRN against a PO: its open lines (GET /purchase/orders/:id)
class LoadGrnPoEvent extends GrnEvent {
  final String poId;
  const LoadGrnPoEvent({required this.poId});

  @override
  List<Object?> get props => [poId];
}

///********************************************************
/// Standalone GRN: vendor picked → its state decides IGST vs CGST + SGST
class SelectGrnVendorEvent extends GrnEvent {
  final PoVendor vendor;
  final List<GrnReceiveRow> rows;
  const SelectGrnVendorEvent({required this.vendor, required this.rows});

  @override
  List<Object?> get props => [vendor.id, rows];
}

///********************************************************
/// Standalone GRN: a searched product becomes a row
class AddGrnProductEvent extends GrnEvent {
  final PoCatalogItem item;
  final bool? sameState;
  const AddGrnProductEvent({required this.item, required this.sameState});

  @override
  List<Object?> get props => [item.id, sameState];
}

///********************************************************
/// Store transfer: the supplying store by its code (GET /warehouse/code/{code})
class FindGrnStoreEvent extends GrnEvent {
  final String code;
  final int seq;
  const FindGrnStoreEvent({required this.code, required this.seq});

  @override
  List<Object?> get props => [code, seq];
}

///********************************************************
/// Store transfer: draft the receipt from the sales invoice
/// (POST /purchase/receipts/from-sales-invoice)
class FetchGrnInvoiceEvent extends GrnEvent {
  final GrnSourceStore source;
  final String invoiceNumber;
  const FetchGrnInvoiceEvent({required this.source, required this.invoiceNumber});

  @override
  List<Object?> get props => [source.id, invoiceNumber];
}

///********************************************************
/// Save the GRN (POST /purchase/receipts/from-po or /purchase/receipts; a sales-invoice
/// draft is confirmed with POST /purchase/receipts/:id/save)
class SaveGrnEvent extends GrnEvent {
  final GrnMode mode;
  final List<GrnReceiveRow> rows;
  final String poId;
  final String vendorId;
  final String vendorDeliveryNumber;
  final String remarks;
  final GrnModel? invoiceDraft; // salesInvoice mode

  const SaveGrnEvent({
    required this.mode,
    required this.rows,
    this.invoiceDraft,
    this.poId = '',
    this.vendorId = '',
    this.vendorDeliveryNumber = '',
    this.remarks = '',
  });

  @override
  List<Object?> get props =>
      [mode, rows, poId, vendorId, vendorDeliveryNumber, remarks, invoiceDraft?.id];
}

///********************************************************
/// Draft receipt: confirm (POST /purchase/receipts/:id/save)
class ConfirmGrnDraftEvent extends GrnEvent {
  final GrnDetailModel detail;
  final Map<String, double> qtyByLine;
  const ConfirmGrnDraftEvent({required this.detail, required this.qtyByLine});

  @override
  List<Object?> get props => [detail, qtyByLine];
}

///********************************************************
/// Draft receipt: void (POST /purchase/receipts/:id/void)
class VoidGrnEvent extends GrnEvent {
  final String id;
  const VoidGrnEvent({required this.id});

  @override
  List<Object?> get props => [id];
}
