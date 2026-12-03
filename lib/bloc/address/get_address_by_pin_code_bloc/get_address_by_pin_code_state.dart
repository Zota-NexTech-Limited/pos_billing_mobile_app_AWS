part of 'get_address_by_pin_code_bloc.dart';

abstract class GetAddressByPinCodeState extends Equatable {
  const GetAddressByPinCodeState();
  @override
  List<Object> get props => [];
}

class GetAddressByPinCodeInitial extends GetAddressByPinCodeState {}

class FetchAddressByPinCodeLoadingState extends GetAddressByPinCodeState {
  const FetchAddressByPinCodeLoadingState();
  @override
  List<Object> get props => [];
}

class FetchAddressByPinCodeSuccessState extends GetAddressByPinCodeState {
  final String pinCode;
  final List<String> areaList;
  final List<String> stateList;
  final List<String> cityList;
  final List<String> regionList;

  const FetchAddressByPinCodeSuccessState({
    required this.pinCode,
    required this.areaList,
    required this.stateList,
    required this.cityList,
    required this.regionList,
  });

  @override
  List<Object> get props => [
    pinCode,
    areaList,
    stateList,
    cityList,
    regionList,
  ];
}

class FetchAddressByPinCodeFailedState extends GetAddressByPinCodeState {
  final String message;
  const FetchAddressByPinCodeFailedState({required this.message});
  @override
  List<Object> get props => [message];
}
