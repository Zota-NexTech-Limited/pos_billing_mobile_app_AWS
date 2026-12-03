part of 'billing_bloc.dart';

sealed class BillingEvent extends Equatable {
  const BillingEvent();
  @override
  List<Object?> get props => [];
}

///********************************************************
/// Get Bill List (GET /pos/sales)
class GetBillListEvent extends BillingEvent {
  final int limit;
  final int offset;

  const GetBillListEvent({required this.limit, required this.offset});

  @override
  List<Object?> get props => [limit, offset];
}

///********************************************************
/// Get Bill Detail (GET /pos/sales/:id)
class GetBillDetailEvent extends BillingEvent {
  final String saleId;

  const GetBillDetailEvent({required this.saleId});

  @override
  List<Object?> get props => [saleId];
}

///********************************************************
/// Start a new bill (POST /pos/sales/draft) – mints the invoice number
class CreateDraftBillEvent extends BillingEvent {
  const CreateDraftBillEvent();
}

///********************************************************
/// Save the draft basket (PATCH /pos/sales/:id)
class UpdateDraftBillEvent extends BillingEvent {
  final String saleId;
  final Map<String, dynamic> body;

  /// Increments per request so two identical saves are still two events.
  final int requestId;

  const UpdateDraftBillEvent({
    required this.saleId,
    required this.body,
    required this.requestId,
  });

  @override
  List<Object?> get props => [saleId, requestId];
}

///********************************************************
/// Finalise with payments (POST /pos/sales/:id/save)
class PayBillEvent extends BillingEvent {
  final String saleId;
  final Map<String, dynamic> body;

  const PayBillEvent({required this.saleId, required this.body});

  @override
  List<Object?> get props => [saleId, body];
}
