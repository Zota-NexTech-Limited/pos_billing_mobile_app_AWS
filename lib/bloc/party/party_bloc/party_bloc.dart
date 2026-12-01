import 'dart:convert';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:pos_billing/dao/party_dao.dart';
import 'package:pos_billing/models/party/party_list_model.dart';

part 'party_event.dart';
part 'party_state.dart';

class PartyBloc extends Bloc<PartyEvent, PartyState> {
  late PartyDao partyDao;
  PartyBloc() : super(PartyInitial()) {
    partyDao = PartyDao();

    on<GetPartyListEvent>((event, emit) async {
      await mapGetPartyListEvent(event, emit);
    });
  }

  ///****************************************************
  Future<void> mapGetPartyListEvent(
      GetPartyListEvent event,
      Emitter<PartyState> emit) async {

    try {

      emit(const GetPartyListLoadingState());

      var response = await partyDao.getPartyList(
        limit: event.limit,
        offset: event.offset,
      );

      Map<String, dynamic> jsonDecoded = jsonDecode(response.body);

      if (response.statusCode == 200) {

        List<PartyListModel> partyList = [];

        for (var item in jsonDecoded['data'] ?? []) {
          partyList.add(PartyListModel.fromJson(item));
        }

        int limit = int.tryParse(jsonDecoded['meta']?["limit"]?.toString() ?? '') ?? event.limit;
        int offset = int.tryParse(jsonDecoded['meta']?["offset"]?.toString() ?? '') ?? event.offset;
        int count = int.tryParse(jsonDecoded['meta']?["count"]?.toString() ?? '') ?? partyList.length;

        emit(GetPartyListSuccessState(
          partyList: partyList,
          limit: limit,
          offset: offset,
          count: count,
        ));

      } else {

        emit(GetPartyListFailedState(
            message: jsonDecoded["message"]?.toString() ?? "Failed"));

      }

    } catch (error) {

      print("The error of GetPartyListFailedState : $error");
      emit(const GetPartyListFailedState(
          message: "Something went wrong"));

    }

  }
}
