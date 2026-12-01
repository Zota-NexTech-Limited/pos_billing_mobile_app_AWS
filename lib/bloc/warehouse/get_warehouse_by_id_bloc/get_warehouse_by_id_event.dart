part of 'get_warehouse_by_id_bloc.dart';

sealed class GetWarehouseByIdEvent extends Equatable {
  const GetWarehouseByIdEvent();
  @override
  List<Object> get props => [];
}


///********************************************************
/// Get Warehouses By Ids
class FetchWarehousesByIdsEvent extends GetWarehouseByIdEvent {

  final List<String> warehouseIds;

  const FetchWarehousesByIdsEvent({required this.warehouseIds});

  @override
  List<Object> get props => [warehouseIds];
}
