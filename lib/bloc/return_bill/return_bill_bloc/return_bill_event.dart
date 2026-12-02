part of 'return_bill_bloc.dart';

sealed class ReturnBillEvent extends Equatable {
  const ReturnBillEvent();
  @override
  List<Object?> get props => [];
}


///********************************************************
/// Get Return Bill List (GET /pos/credit-notes)
class GetReturnBillListEvent extends ReturnBillEvent {

  final int limit;
  final int offset;

  const GetReturnBillListEvent({required this.limit, required this.offset});

  @override
  List<Object?> get props => [limit, offset];
}


///********************************************************
/// Get Return Bill Detail (GET /pos/credit-notes/:id)
class GetReturnBillDetailEvent extends ReturnBillEvent {

  final String id;

  const GetReturnBillDetailEvent({required this.id});

  @override
  List<Object?> get props => [id];
}


///********************************************************
/// Load the original bill's lines to return against
class LoadBillForReturnEvent extends ReturnBillEvent {

  final String saleId;

  const LoadBillForReturnEvent({required this.saleId});

  @override
  List<Object?> get props => [saleId];
}


///********************************************************
/// Create Return Bill (POST /pos/credit-notes)
class CreateReturnBillEvent extends ReturnBillEvent {

  final Map<String, dynamic> body;

  const CreateReturnBillEvent({required this.body});

  @override
  List<Object?> get props => [body];
}


///********************************************************
/// Void Return Bill (POST /pos/credit-notes/:id/void)
class VoidReturnBillEvent extends ReturnBillEvent {

  final String id;

  const VoidReturnBillEvent({required this.id});

  @override
  List<Object?> get props => [id];
}
