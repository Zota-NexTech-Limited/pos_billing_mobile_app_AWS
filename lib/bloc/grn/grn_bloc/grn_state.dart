part of 'grn_bloc.dart';

sealed class GrnState extends Equatable {
  const GrnState();
  @override
  List<Object?> get props => [];
}

final class GrnInitial extends GrnState {}

///********************************************************
/// List

class GetGrnListLoadingState extends GrnState {
  final int seq;
  const GetGrnListLoadingState({required this.seq});
  @override
  List<Object?> get props => [seq];
}

class GetGrnListSuccessState extends GrnState {
  final List<GrnModel> receipts;
  final List<PurchaseOrderModel> receivablePos;
  final int seq;
  const GetGrnListSuccessState({
    required this.receipts,
    required this.receivablePos,
    required this.seq,
  });
  @override
  List<Object?> get props => [receipts, receivablePos, seq];
}

class GetGrnListFailedState extends GrnState {
  final String message;
  final int seq;
  const GetGrnListFailedState({required this.message, required this.seq});
  @override
  List<Object?> get props => [message, seq];
}

///********************************************************
/// Detail

class GetGrnDetailLoadingState extends GrnState {
  const GetGrnDetailLoadingState();
}

class GetGrnDetailSuccessState extends GrnState {
  final GrnDetailModel detail;
  const GetGrnDetailSuccessState({required this.detail});
  @override
  List<Object?> get props => [detail];
}

class GetGrnDetailFailedState extends GrnState {
  final String message;
  const GetGrnDetailFailedState({required this.message});
  @override
  List<Object?> get props => [message];
}

///********************************************************
/// Store context

class LoadGrnStoreSuccessState extends GrnState {
  final GrnStoreContext store;
  const LoadGrnStoreSuccessState({required this.store});
  @override
  List<Object?> get props => [store];
}

///********************************************************
/// PO source

class LoadGrnPoLoadingState extends GrnState {
  const LoadGrnPoLoadingState();
}

class LoadGrnPoSuccessState extends GrnState {
  final GrnPoSource source;
  const LoadGrnPoSuccessState({required this.source});
  @override
  List<Object?> get props => [source];
}

class LoadGrnPoFailedState extends GrnState {
  final String message;
  const LoadGrnPoFailedState({required this.message});
  @override
  List<Object?> get props => [message];
}

///********************************************************
/// Vendor (standalone)

class SelectGrnVendorSuccessState extends GrnState {
  final PoVendor vendor;
  final bool? sameState;
  const SelectGrnVendorSuccessState({required this.vendor, required this.sameState});
  @override
  List<Object?> get props => [vendor.id, sameState];
}

///********************************************************
/// Add product (standalone)

class AddGrnProductLoadingState extends GrnState {
  const AddGrnProductLoadingState();
}

class AddGrnProductSuccessState extends GrnState {
  final GrnReceiveRow row;
  const AddGrnProductSuccessState({required this.row});
  @override
  List<Object?> get props => [row.key];
}

class AddGrnProductFailedState extends GrnState {
  final String message;
  const AddGrnProductFailedState({required this.message});
  @override
  List<Object?> get props => [message];
}

///********************************************************
/// Store transfer: source store lookup

class FindGrnStoreLoadingState extends GrnState {
  final int seq;
  const FindGrnStoreLoadingState({required this.seq});
  @override
  List<Object?> get props => [seq];
}

class FindGrnStoreDoneState extends GrnState {
  final GrnSourceStore? store; // null = no store with that code
  final String? error;
  final int seq;
  const FindGrnStoreDoneState({required this.store, required this.seq, this.error});
  @override
  List<Object?> get props => [store?.id, error, seq];
}

///********************************************************
/// Store transfer: draft from the sales invoice

class FetchGrnInvoiceLoadingState extends GrnState {
  const FetchGrnInvoiceLoadingState();
}

class FetchGrnInvoiceSuccessState extends GrnState {
  final GrnInvoiceDraft draft;
  const FetchGrnInvoiceSuccessState({required this.draft});
  @override
  List<Object?> get props => [draft.receipt.id];
}

class FetchGrnInvoiceFailedState extends GrnState {
  final String message;
  const FetchGrnInvoiceFailedState({required this.message});
  @override
  List<Object?> get props => [message];
}

///********************************************************
/// Save

class SaveGrnLoadingState extends GrnState {
  const SaveGrnLoadingState();
}

class SaveGrnSuccessState extends GrnState {
  final GrnSaveResult result;
  const SaveGrnSuccessState({required this.result});
  @override
  List<Object?> get props => [result.id];
}

class SaveGrnFailedState extends GrnState {
  final String message;
  const SaveGrnFailedState({required this.message});
  @override
  List<Object?> get props => [message];
}

///********************************************************
/// Confirm draft

class ConfirmGrnDraftLoadingState extends GrnState {
  const ConfirmGrnDraftLoadingState();
}

class ConfirmGrnDraftSuccessState extends GrnState {
  final List<String> warnings;
  const ConfirmGrnDraftSuccessState({required this.warnings});
  @override
  List<Object?> get props => [warnings];
}

class ConfirmGrnDraftFailedState extends GrnState {
  final String message;
  const ConfirmGrnDraftFailedState({required this.message});
  @override
  List<Object?> get props => [message];
}

///********************************************************
/// Void draft

class VoidGrnLoadingState extends GrnState {
  const VoidGrnLoadingState();
}

class VoidGrnSuccessState extends GrnState {
  const VoidGrnSuccessState();
}

class VoidGrnFailedState extends GrnState {
  final String message;
  const VoidGrnFailedState({required this.message});
  @override
  List<Object?> get props => [message];
}
