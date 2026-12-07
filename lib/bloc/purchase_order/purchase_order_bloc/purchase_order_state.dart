part of 'purchase_order_bloc.dart';

sealed class PurchaseOrderState extends Equatable {
  const PurchaseOrderState();
  @override
  List<Object?> get props => [];
}

final class PurchaseOrderInitial extends PurchaseOrderState {}

///********************************************************
/// List

class GetPurchaseOrderListLoadingState extends PurchaseOrderState {
  final int seq;
  const GetPurchaseOrderListLoadingState({required this.seq});
  @override
  List<Object?> get props => [seq];
}

class GetPurchaseOrderListSuccessState extends PurchaseOrderState {
  final List<PurchaseOrderModel> orders;
  final int seq;
  const GetPurchaseOrderListSuccessState({required this.orders, required this.seq});
  @override
  List<Object?> get props => [orders, seq];
}

class GetPurchaseOrderListFailedState extends PurchaseOrderState {
  final String message;
  final int seq;
  const GetPurchaseOrderListFailedState({required this.message, required this.seq});
  @override
  List<Object?> get props => [message, seq];
}

///********************************************************
/// Detail

class GetPurchaseOrderDetailLoadingState extends PurchaseOrderState {
  const GetPurchaseOrderDetailLoadingState();
}

class GetPurchaseOrderDetailSuccessState extends PurchaseOrderState {
  final PurchaseOrderDetailModel detail;
  const GetPurchaseOrderDetailSuccessState({required this.detail});
  @override
  List<Object?> get props => [detail];
}

class GetPurchaseOrderDetailFailedState extends PurchaseOrderState {
  final String message;
  const GetPurchaseOrderDetailFailedState({required this.message});
  @override
  List<Object?> get props => [message];
}

///********************************************************
/// Below-min items

class LoadBelowMinLoadingState extends PurchaseOrderState {
  final int seq;
  const LoadBelowMinLoadingState({required this.seq});
  @override
  List<Object?> get props => [seq];
}

class LoadBelowMinSuccessState extends PurchaseOrderState {
  final List<PoCatalogItem> items;
  final int hubItemCount;
  final int seq;
  const LoadBelowMinSuccessState({
    required this.items,
    required this.hubItemCount,
    required this.seq,
  });
  @override
  List<Object?> get props => [items, hubItemCount, seq];
}

class LoadBelowMinFailedState extends PurchaseOrderState {
  final String message;
  final int seq;
  const LoadBelowMinFailedState({required this.message, required this.seq});
  @override
  List<Object?> get props => [message, seq];
}

///********************************************************
/// All Items (browse / search)

class BrowsePoItemsLoadingState extends PurchaseOrderState {
  final int offset;
  final int seq;
  const BrowsePoItemsLoadingState({required this.offset, required this.seq});
  @override
  List<Object?> get props => [offset, seq];
}

class BrowsePoItemsSuccessState extends PurchaseOrderState {
  final PoCatalogPage page;
  final int offset; // where this page started
  final int seq;
  const BrowsePoItemsSuccessState({required this.page, required this.offset, required this.seq});
  @override
  List<Object?> get props => [page, offset, seq];
}

class BrowsePoItemsFailedState extends PurchaseOrderState {
  final String message;
  final int offset;
  final int seq;
  const BrowsePoItemsFailedState({required this.message, required this.offset, required this.seq});
  @override
  List<Object?> get props => [message, offset, seq];
}

///********************************************************
/// Filter options

class LoadPoFilterOptionsSuccessState extends PurchaseOrderState {
  final PoFilterOptions options;
  const LoadPoFilterOptionsSuccessState({required this.options});
  @override
  List<Object?> get props => [options];
}

///********************************************************
/// Vendors

class LoadPoVendorsLoadingState extends PurchaseOrderState {
  const LoadPoVendorsLoadingState();
}

class LoadPoVendorsSuccessState extends PurchaseOrderState {
  final List<PoVendor> vendors;
  const LoadPoVendorsSuccessState({required this.vendors});
  @override
  List<Object?> get props => [vendors];
}

class LoadPoVendorsFailedState extends PurchaseOrderState {
  final String message;
  const LoadPoVendorsFailedState({required this.message});
  @override
  List<Object?> get props => [message];
}

class SelectPoVendorLoadingState extends PurchaseOrderState {
  final String vendorId;
  const SelectPoVendorLoadingState({required this.vendorId});
  @override
  List<Object?> get props => [vendorId];
}

class SelectPoVendorSuccessState extends PurchaseOrderState {
  final PoVendorSetup setup;
  const SelectPoVendorSuccessState({required this.setup});
  @override
  List<Object?> get props => [setup.vendor.id, setup];
}

class SelectPoVendorFailedState extends PurchaseOrderState {
  final String vendorId;
  final String message;
  const SelectPoVendorFailedState({required this.vendorId, required this.message});
  @override
  List<Object?> get props => [vendorId, message];
}

///********************************************************
/// GST number lookup

class LookupPoGstinLoadingState extends PurchaseOrderState {
  final int seq;
  const LookupPoGstinLoadingState({required this.seq});
  @override
  List<Object?> get props => [seq];
}

class LookupPoGstinDoneState extends PurchaseOrderState {
  final GstinLookupResult result;
  final int seq;
  const LookupPoGstinDoneState({required this.result, required this.seq});
  @override
  List<Object?> get props => [result.gstin, seq];
}

///********************************************************
/// Place order

class PlacePurchaseOrderLoadingState extends PurchaseOrderState {
  final bool asDraft;
  const PlacePurchaseOrderLoadingState({this.asDraft = false});
  @override
  List<Object?> get props => [asDraft];
}

class PlacePurchaseOrderSuccessState extends PurchaseOrderState {
  final PlacedPurchaseOrder placed;
  const PlacePurchaseOrderSuccessState({required this.placed});
  @override
  List<Object?> get props => [placed.id];
}

class PlacePurchaseOrderFailedState extends PurchaseOrderState {
  final String message;
  const PlacePurchaseOrderFailedState({required this.message});
  @override
  List<Object?> get props => [message];
}

///********************************************************
/// Send / cancel

class SendPurchaseOrderLoadingState extends PurchaseOrderState {
  const SendPurchaseOrderLoadingState();
}

class SendPurchaseOrderSuccessState extends PurchaseOrderState {
  final String salesOrderNumber;
  const SendPurchaseOrderSuccessState({required this.salesOrderNumber});
  @override
  List<Object?> get props => [salesOrderNumber];
}

class SendPurchaseOrderFailedState extends PurchaseOrderState {
  final String message;
  const SendPurchaseOrderFailedState({required this.message});
  @override
  List<Object?> get props => [message];
}

class CancelPurchaseOrderLoadingState extends PurchaseOrderState {
  const CancelPurchaseOrderLoadingState();
}

class CancelPurchaseOrderSuccessState extends PurchaseOrderState {
  const CancelPurchaseOrderSuccessState();
}

class CancelPurchaseOrderFailedState extends PurchaseOrderState {
  final String message;
  const CancelPurchaseOrderFailedState({required this.message});
  @override
  List<Object?> get props => [message];
}
