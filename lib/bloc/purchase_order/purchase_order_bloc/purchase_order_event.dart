part of 'purchase_order_bloc.dart';

sealed class PurchaseOrderEvent extends Equatable {
  const PurchaseOrderEvent();
  @override
  List<Object?> get props => [];
}

///********************************************************
/// Purchase order list (GET /purchase/orders, every page)
class GetPurchaseOrderListEvent extends PurchaseOrderEvent {
  final int seq;
  const GetPurchaseOrderListEvent({required this.seq});

  @override
  List<Object?> get props => [seq];
}

///********************************************************
/// Purchase order detail (GET /purchase/orders/:id/documents)
class GetPurchaseOrderDetailEvent extends PurchaseOrderEvent {
  final String id;
  const GetPurchaseOrderDetailEvent({required this.id});

  @override
  List<Object?> get props => [id];
}

///********************************************************
/// Items below their min level (GET /warehouse/replenishment-shortfalls)
class LoadBelowMinItemsEvent extends PurchaseOrderEvent {
  final bool refresh;
  final int seq;
  const LoadBelowMinItemsEvent({required this.seq, this.refresh = false});

  @override
  List<Object?> get props => [seq, refresh];
}

///********************************************************
/// All Items tab: GET /items when nothing is typed, GET /items/search when a name / code is
/// typed – both paged – with the picker's filters
class BrowsePoItemsEvent extends PurchaseOrderEvent {
  final ItemSearchField field;
  final String term;
  final PoItemFilter filter;
  final int limit;
  final int offset;
  final int seq; // newest request wins – older results are dropped by the screen

  const BrowsePoItemsEvent({
    required this.field,
    required this.term,
    required this.filter,
    required this.limit,
    required this.offset,
    required this.seq,
  });

  @override
  List<Object?> get props => [field, term, filter.key, limit, offset, seq];
}

///********************************************************
/// Vendors / manufacturers / categories for the filter sheet
class LoadPoFilterOptionsEvent extends PurchaseOrderEvent {
  const LoadPoFilterOptionsEvent();
}

///********************************************************
/// Vendors of this store (GET /vendors)
class LoadPoVendorsEvent extends PurchaseOrderEvent {
  final bool refresh;
  const LoadPoVendorsEvent({this.refresh = false});

  @override
  List<Object?> get props => [refresh];
}

///********************************************************
/// Vendor picked → GST, addresses, supplier warehouse
class SelectPoVendorEvent extends PurchaseOrderEvent {
  final PoVendor vendor;
  const SelectPoVendorEvent({required this.vendor});

  @override
  List<Object?> get props => [vendor.id];
}

///********************************************************
/// Place the PO (create + send)
class PlacePurchaseOrderEvent extends PurchaseOrderEvent {
  final PoVendorSetup setup;
  final List<PoCartItem> cart;
  final DateTime expectedDelivery;
  final String gstNumber;
  final String remarks;
  final bool asDraft; // true = "Save draft": create only, don't send to the vendor

  const PlacePurchaseOrderEvent({
    required this.setup,
    required this.cart,
    required this.expectedDelivery,
    required this.gstNumber,
    required this.remarks,
    this.asDraft = false,
  });

  @override
  List<Object?> get props =>
      [setup.vendor.id, cart.length, expectedDelivery, gstNumber, remarks, asDraft];
}

///********************************************************
/// GST Number typed with no vendor picked → find the vendor (GET /gstin/:number)
class LookupPoGstinEvent extends PurchaseOrderEvent {
  final String gstin;
  final int seq;
  const LookupPoGstinEvent({required this.gstin, required this.seq});

  @override
  List<Object?> get props => [gstin, seq];
}

///********************************************************
/// Send a draft PO / cancel a PO (detail screen)
class SendPurchaseOrderEvent extends PurchaseOrderEvent {
  final PurchaseOrderModel order;
  const SendPurchaseOrderEvent({required this.order});

  @override
  List<Object?> get props => [order.id];
}

class CancelPurchaseOrderEvent extends PurchaseOrderEvent {
  final String id;
  const CancelPurchaseOrderEvent({required this.id});

  @override
  List<Object?> get props => [id];
}
