part of 'get_warehouse_by_id_bloc.dart';

sealed class GetWarehouseByIdState extends Equatable {
  const GetWarehouseByIdState();
  @override
  List<Object> get props => [];
}

final class GetWarehouseByIdInitial extends GetWarehouseByIdState {}

///********************************************************
/// Get Warehouses By Ids

class GetWarehouseByIdLoadingState extends GetWarehouseByIdState {
  const GetWarehouseByIdLoadingState();

  @override
  List<Object> get props => [];
}

class GetWarehouseByIdSuccessState extends GetWarehouseByIdState {
  final List<WarehouseModel> warehouseList;
  final List<String> failedIds;

  const GetWarehouseByIdSuccessState({
    required this.warehouseList,
    required this.failedIds,
  });

  @override
  List<Object> get props => [warehouseList, failedIds];
}

class GetWarehouseByIdFailedState extends GetWarehouseByIdState {
  final String message;
  final List<String> failedIds;

  const GetWarehouseByIdFailedState({
    required this.message,
    required this.failedIds,
  });

  @override
  List<Object> get props => [message, failedIds];
}
