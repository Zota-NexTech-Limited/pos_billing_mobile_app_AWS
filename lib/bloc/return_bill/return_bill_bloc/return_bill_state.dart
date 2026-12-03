part of 'return_bill_bloc.dart';

sealed class ReturnBillState extends Equatable {
  const ReturnBillState();
  @override
  List<Object?> get props => [];
}

final class ReturnBillInitial extends ReturnBillState {}

///********************************************************
/// Get Return Bill List

class GetReturnBillListLoadingState extends ReturnBillState {
  const GetReturnBillListLoadingState();
}

class GetReturnBillListSuccessState extends ReturnBillState {
  final List<CreditNoteModel> returns;
  final int limit;
  final int offset;
  final int? total;

  const GetReturnBillListSuccessState({
    required this.returns,
    required this.limit,
    required this.offset,
    required this.total,
  });

  bool get isLastPage =>
      returns.length < limit ||
      (total != null && offset + returns.length >= total!);

  @override
  List<Object?> get props => [returns, limit, offset, total];
}

class GetReturnBillListFailedState extends ReturnBillState {
  final String message;

  const GetReturnBillListFailedState({required this.message});

  @override
  List<Object?> get props => [message];
}

///********************************************************
/// Get Return Bill Detail

class GetReturnBillDetailLoadingState extends ReturnBillState {
  const GetReturnBillDetailLoadingState();
}

class GetReturnBillDetailSuccessState extends ReturnBillState {
  final CreditNoteDetailModel detail;

  const GetReturnBillDetailSuccessState({required this.detail});

  @override
  List<Object?> get props => [
    detail.note.id,
    detail.note.status,
    detail.note.updated,
  ];
}

class GetReturnBillDetailFailedState extends ReturnBillState {
  final String message;

  const GetReturnBillDetailFailedState({required this.message});

  @override
  List<Object?> get props => [message];
}

///********************************************************
/// Load Bill For Return

class LoadBillForReturnLoadingState extends ReturnBillState {
  final String saleId;

  const LoadBillForReturnLoadingState({required this.saleId});

  @override
  List<Object?> get props => [saleId];
}

class LoadBillForReturnSuccessState extends ReturnBillState {
  final SaleDetailModel detail;

  const LoadBillForReturnSuccessState({required this.detail});

  @override
  List<Object?> get props => [detail.sale.id];
}

class LoadBillForReturnFailedState extends ReturnBillState {
  final String message;

  const LoadBillForReturnFailedState({required this.message});

  @override
  List<Object?> get props => [message];
}

///********************************************************
/// Create Return Bill

class CreateReturnBillLoadingState extends ReturnBillState {
  const CreateReturnBillLoadingState();
}

class CreateReturnBillSuccessState extends ReturnBillState {
  final String id;
  final String pcnNumber;
  final double totalAmount;

  const CreateReturnBillSuccessState({
    required this.id,
    required this.pcnNumber,
    required this.totalAmount,
  });

  @override
  List<Object?> get props => [id, pcnNumber, totalAmount];
}

class CreateReturnBillFailedState extends ReturnBillState {
  final String message;

  const CreateReturnBillFailedState({required this.message});

  @override
  List<Object?> get props => [message];
}

///********************************************************
/// Void Return Bill

class VoidReturnBillLoadingState extends ReturnBillState {
  const VoidReturnBillLoadingState();
}

class VoidReturnBillSuccessState extends ReturnBillState {
  final String id;

  const VoidReturnBillSuccessState({required this.id});

  @override
  List<Object?> get props => [id];
}

class VoidReturnBillFailedState extends ReturnBillState {
  final String message;

  const VoidReturnBillFailedState({required this.message});

  @override
  List<Object?> get props => [message];
}
