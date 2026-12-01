part of 'get_warehouse_by_code_bloc.dart';

sealed class GetWarehouseByCodeEvent extends Equatable {
  const GetWarehouseByCodeEvent();
  @override
  List<Object> get props => [];
}


///********************************************************
/// Get Warehouse By Code
class FetchWarehouseByCodeEvent extends GetWarehouseByCodeEvent {

  final String warehouseCode;

  const FetchWarehouseByCodeEvent({required this.warehouseCode});

  @override
  List<Object> get props => [warehouseCode];
}
