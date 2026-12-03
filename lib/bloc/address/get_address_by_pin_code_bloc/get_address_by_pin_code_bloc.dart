import 'dart:convert';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:pos_billing/dao/address_dao.dart';
import 'package:pos_billing/helper/app_log.dart';

part 'get_address_by_pin_code_event.dart';
part 'get_address_by_pin_code_state.dart';

class GetAddressByPinCodeBloc
    extends Bloc<GetAddressByPinCodeEvent, GetAddressByPinCodeState> {
  late AddressDao addressDao;
  GetAddressByPinCodeBloc() : super(GetAddressByPinCodeInitial()) {
    addressDao = AddressDao();
    on<FetchAddressByPinCodeEvent>((event, emit) async {
      await mapFetchAddressByPinCodeEvent(event, emit);
    });
  }

  Future<void> mapFetchAddressByPinCodeEvent(
    FetchAddressByPinCodeEvent event,
    Emitter<GetAddressByPinCodeState> emit,
  ) async {
    try {
      emit(const FetchAddressByPinCodeLoadingState());

      var response = await addressDao.getAddressByPincode(
        pinCode: event.pinCode,
      );

      List jsonDecoded = jsonDecode(response.body);
      if (jsonDecoded[0]["Status"] == "Success" &&
          jsonDecoded[0]["PostOffice"] != null) {
        List<String> areaList = [];
        List<String> stateList = [];
        List<String> cityList = [];
        List<String> regionList = [];
        stateList.add(
          jsonDecoded[0]["PostOffice"][0]["State"]?.toString() ?? "",
        );
        cityList.add(
          jsonDecoded[0]["PostOffice"][0]["District"]?.toString() ?? "",
        );
        regionList.add(
          jsonDecoded[0]["PostOffice"][0]["Region"]?.toString() ?? "",
        );
        for (int i = 0; i < jsonDecoded[0]["PostOffice"].length; i++) {
          areaList.add(jsonDecoded[0]["PostOffice"][i]["Name"].toString());
        }

        emit(
          FetchAddressByPinCodeSuccessState(
            pinCode: event.pinCode,
            areaList: areaList,
            cityList: cityList,
            stateList: stateList,
            regionList: regionList,
          ),
        );
      } else {
        String message =
            jsonDecoded[0]["Message"]?.toString() ?? "Invalid pincode";
        AppLog.d("The failure reason: $message");
        emit(
          FetchAddressByPinCodeFailedState(
            message: message == "No records found"
                ? "Invalid pincode"
                : message,
          ),
        );
      }
    } catch (error) {
      AppLog.d("The error of FetchAddressByPinCode : $error");
      emit(
        const FetchAddressByPinCodeFailedState(message: "Something went wrong"),
      );
    }
  }
}
