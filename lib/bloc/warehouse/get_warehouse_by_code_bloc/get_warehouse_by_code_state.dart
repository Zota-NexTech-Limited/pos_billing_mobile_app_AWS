part of 'get_warehouse_by_code_bloc.dart';

sealed class GetWarehouseByCodeState extends Equatable {
  const GetWarehouseByCodeState();
  @override
  List<Object> get props => [];
}

final class GetWarehouseByCodeInitial extends GetWarehouseByCodeState {}

///********************************************************
/// Get Warehouse By Code
/// [warehouseCode] is kept in every state so the UI can ignore
/// responses for an older search text.

class GetWarehouseByCodeLoadingState extends GetWarehouseByCodeState {
  final String warehouseCode;

  const GetWarehouseByCodeLoadingState({required this.warehouseCode});

  @override
  List<Object> get props => [warehouseCode];
}

class GetWarehouseByCodeSuccessState extends GetWarehouseByCodeState {
  final String warehouseCode;
  final WarehouseModel warehouse;

  const GetWarehouseByCodeSuccessState({
    required this.warehouseCode,
    required this.warehouse,
  });

  @override
  List<Object> get props => [warehouseCode, warehouse];
}

class GetWarehouseByCodeFailedState extends GetWarehouseByCodeState {
  final String warehouseCode;
  final String message;

  const GetWarehouseByCodeFailedState({
    required this.warehouseCode,
    required this.message,
  });

  @override
  List<Object> get props => [warehouseCode, message];
}
