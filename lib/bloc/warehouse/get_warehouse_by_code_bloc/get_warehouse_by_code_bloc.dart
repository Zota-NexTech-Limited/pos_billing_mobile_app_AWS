import 'dart:convert';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:pos_billing/dao/warehouse_dao.dart';
import 'package:pos_billing/models/warehouse/warehouse_model.dart';
import 'package:pos_billing/helper/app_log.dart';

part 'get_warehouse_by_code_event.dart';
part 'get_warehouse_by_code_state.dart';

class GetWarehouseByCodeBloc
    extends Bloc<GetWarehouseByCodeEvent, GetWarehouseByCodeState> {
  late WarehouseDao warehouseDao;
  GetWarehouseByCodeBloc() : super(GetWarehouseByCodeInitial()) {
    warehouseDao = WarehouseDao();

    on<FetchWarehouseByCodeEvent>((event, emit) async {
      await mapFetchWarehouseByCodeEvent(event, emit);
    });
  }

  ///****************************************************
  Future<void> mapFetchWarehouseByCodeEvent(
    FetchWarehouseByCodeEvent event,
    Emitter<GetWarehouseByCodeState> emit,
  ) async {
    try {
      emit(GetWarehouseByCodeLoadingState(warehouseCode: event.warehouseCode));

      var response = await warehouseDao.getWarehouseByCode(
        warehouseCode: event.warehouseCode,
      );

      dynamic jsonDecoded;
      try {
        jsonDecoded = jsonDecode(response.body);
      } catch (_) {
        jsonDecoded = null;
      }

      final data = jsonDecoded is Map ? jsonDecoded['data'] : null;

      if (response.statusCode == 200 && data is Map<String, dynamic>) {
        emit(
          GetWarehouseByCodeSuccessState(
            warehouseCode: event.warehouseCode,
            warehouse: WarehouseModel.fromJson(data),
          ),
        );
      } else if (response.statusCode == 404 ||
          (response.statusCode == 200 && data == null)) {
        emit(
          GetWarehouseByCodeFailedState(
            warehouseCode: event.warehouseCode,
            message: "No warehouse found for \"${event.warehouseCode}\"",
          ),
        );
      } else {
        final message = jsonDecoded is Map
            ? (jsonDecoded['message'] ?? jsonDecoded['error'])?.toString()
            : null;
        emit(
          GetWarehouseByCodeFailedState(
            warehouseCode: event.warehouseCode,
            message:
                message ??
                "Failed to search warehouse (${response.statusCode})",
          ),
        );
      }
    } catch (error) {
      AppLog.d("The error of GetWarehouseByCodeFailedState : $error");
      emit(
        GetWarehouseByCodeFailedState(
          warehouseCode: event.warehouseCode,
          message: "Something went wrong",
        ),
      );
    }
  }
}
