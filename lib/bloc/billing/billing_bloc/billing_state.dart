part of 'billing_bloc.dart';

sealed class BillingState extends Equatable {
  const BillingState();
  @override
  List<Object?> get props => [];
}

final class BillingInitial extends BillingState {}

///********************************************************
/// Get Bill List

class GetBillListLoadingState extends BillingState {
  const GetBillListLoadingState();
}

class GetBillListSuccessState extends BillingState {
  final List<PosSaleModel> bills;
  final int limit;
  final int offset;
  final int? total;

  const GetBillListSuccessState({
    required this.bills,
    required this.limit,
    required this.offset,
    required this.total,
  });

  /// fewer than a page back → no more pages
  bool get isLastPage =>
      bills.length < limit ||
      (total != null && offset + bills.length >= total!);

  @override
  List<Object?> get props => [bills, limit, offset, total];
}

class GetBillListFailedState extends BillingState {
  final String message;

  const GetBillListFailedState({required this.message});

  @override
  List<Object?> get props => [message];
}

///********************************************************
/// Get Bill Detail

class GetBillDetailLoadingState extends BillingState {
  const GetBillDetailLoadingState();
}

class GetBillDetailSuccessState extends BillingState {
  final SaleDetailModel detail;

  const GetBillDetailSuccessState({required this.detail});

  @override
  List<Object?> get props => [
    detail.sale.id,
    detail.sale.updated,
    detail.lines.length,
  ];
}

class GetBillDetailFailedState extends BillingState {
  final String message;

  const GetBillDetailFailedState({required this.message});

  @override
  List<Object?> get props => [message];
}

///********************************************************
/// Create Draft

class CreateDraftBillLoadingState extends BillingState {
  const CreateDraftBillLoadingState();
}

class CreateDraftBillSuccessState extends BillingState {
  final String saleId;
  final String invoiceNumber;
  final String priceListId;

  const CreateDraftBillSuccessState({
    required this.saleId,
    required this.invoiceNumber,
    required this.priceListId,
  });

  @override
  List<Object?> get props => [saleId, invoiceNumber, priceListId];
}

class CreateDraftBillFailedState extends BillingState {
  final String message;

  const CreateDraftBillFailedState({required this.message});

  @override
  List<Object?> get props => [message];
}

///********************************************************
/// Update Draft

class UpdateDraftBillLoadingState extends BillingState {
  final int requestId;

  const UpdateDraftBillLoadingState({required this.requestId});

  @override
  List<Object?> get props => [requestId];
}

class UpdateDraftBillSuccessState extends BillingState {
  final int requestId;
  final List<PosSaleLineModel> lines;
  final double? totalAmount;

  const UpdateDraftBillSuccessState({
    required this.requestId,
    required this.lines,
    required this.totalAmount,
  });

  @override
  List<Object?> get props => [requestId];
}

class UpdateDraftBillFailedState extends BillingState {
  final int requestId;
  final String message;

  const UpdateDraftBillFailedState({
    required this.requestId,
    required this.message,
  });

  @override
  List<Object?> get props => [requestId, message];
}

///********************************************************
/// Pay Bill

class PayBillLoadingState extends BillingState {
  const PayBillLoadingState();
}

class PayBillSuccessState extends BillingState {
  final String saleId;
  final String invoiceNumber;
  final double totalAmount;

  const PayBillSuccessState({
    required this.saleId,
    required this.invoiceNumber,
    required this.totalAmount,
  });

  @override
  List<Object?> get props => [saleId, invoiceNumber, totalAmount];
}

class PayBillFailedState extends BillingState {
  final String message;

  const PayBillFailedState({required this.message});

  @override
  List<Object?> get props => [message];
}
