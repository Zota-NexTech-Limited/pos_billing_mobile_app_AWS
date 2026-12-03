import 'dart:convert';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:pos_billing/dao/warehouse_dao.dart';
import 'package:pos_billing/models/warehouse/warehouse_model.dart';
import 'package:pos_billing/helper/app_log.dart';

part 'get_warehouse_by_id_event.dart';
part 'get_warehouse_by_id_state.dart';

class GetWarehouseByIdBloc
    extends Bloc<GetWarehouseByIdEvent, GetWarehouseByIdState> {
  late WarehouseDao warehouseDao;
  GetWarehouseByIdBloc() : super(GetWarehouseByIdInitial()) {
    warehouseDao = WarehouseDao();

    on<FetchWarehousesByIdsEvent>((event, emit) async {
      await mapFetchWarehousesByIdsEvent(event, emit);
    });
  }

  ///****************************************************
  /// Calls GET /warehouse/{id} for every id in parallel (party "vendor_for").
  Future<void> mapFetchWarehousesByIdsEvent(
    FetchWarehousesByIdsEvent event,
    Emitter<GetWarehouseByIdState> emit,
  ) async {
    try {
      emit(const GetWarehouseByIdLoadingState());

      final results = await Future.wait(event.warehouseIds.map(_fetchOne));

      List<WarehouseModel> warehouseList = results
          .whereType<WarehouseModel>()
          .toList();
      List<String> failedIds = [
        for (int i = 0; i < results.length; i++)
          if (results[i] == null) event.warehouseIds[i],
      ];

      if (warehouseList.isEmpty && failedIds.isNotEmpty) {
        emit(
          GetWarehouseByIdFailedState(
            message: "Couldn't load warehouse details",
            failedIds: failedIds,
          ),
        );
      } else {
        emit(
          GetWarehouseByIdSuccessState(
            warehouseList: warehouseList,
            failedIds: failedIds,
          ),
        );
      }
    } catch (error) {
      AppLog.d("The error of GetWarehouseByIdFailedState : $error");
      emit(
        GetWarehouseByIdFailedState(
          message: "Something went wrong",
          failedIds: event.warehouseIds,
        ),
      );
    }
  }

  /// One warehouse, or null when it fails.
  Future<WarehouseModel?> _fetchOne(String id) async {
    try {
      var response = await warehouseDao.getWarehouseById(warehouseId: id);
      Map<String, dynamic> jsonDecoded = jsonDecode(response.body);
      if (response.statusCode == 200 &&
          jsonDecoded['data'] is Map<String, dynamic>) {
        return WarehouseModel.fromJson(jsonDecoded['data']);
      }
    } catch (error) {
      AppLog.d("The error of getWarehouseById ($id) : $error");
    }
    return null;
  }
}
