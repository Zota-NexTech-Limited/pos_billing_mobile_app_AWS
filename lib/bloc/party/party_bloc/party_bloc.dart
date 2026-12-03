import 'dart:convert';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:pos_billing/dao/party_dao.dart';
import 'package:pos_billing/models/party/party_list_model.dart';
import 'package:pos_billing/helper/app_log.dart';

part 'party_event.dart';
part 'party_state.dart';

class PartyBloc extends Bloc<PartyEvent, PartyState> {
  late PartyDao partyDao;
  PartyBloc() : super(PartyInitial()) {
    partyDao = PartyDao();

    on<GetPartyListEvent>((event, emit) async {
      await mapGetPartyListEvent(event, emit);
    });

    on<CreatePartyEvent>((event, emit) async {
      await mapCreatePartyEvent(event, emit);
    });

    on<GetPartyByCodeEvent>((event, emit) async {
      await mapGetPartyByCodeEvent(event, emit);
    });

    on<UpdatePartyEvent>((event, emit) async {
      await mapUpdatePartyEvent(event, emit);
    });
  }

  ///****************************************************
  Future<void> mapGetPartyListEvent(
    GetPartyListEvent event,
    Emitter<PartyState> emit,
  ) async {
    try {
      emit(const GetPartyListLoadingState());

      var response = event.isSearch
          ? await partyDao.searchParties(
              name: event.name,
              partyType: event.partyType,
              limit: event.limit,
              offset: event.offset,
            )
          : await partyDao.getPartyList(
              partyType: event.partyType,
              limit: event.limit,
              offset: event.offset,
            );

      Map<String, dynamic> jsonDecoded = jsonDecode(response.body);

      if (response.statusCode == 200) {
        List<PartyListModel> partyList = [];

        for (var item in jsonDecoded['data'] ?? []) {
          partyList.add(PartyListModel.fromJson(item));
        }

        int limit =
            int.tryParse(jsonDecoded['meta']?["limit"]?.toString() ?? '') ??
            event.limit;
        int offset =
            int.tryParse(jsonDecoded['meta']?["offset"]?.toString() ?? '') ??
            event.offset;
        int count =
            int.tryParse(jsonDecoded['meta']?["count"]?.toString() ?? '') ??
            partyList.length;

        emit(
          GetPartyListSuccessState(
            partyList: partyList,
            limit: limit,
            offset: offset,
            count: count,
            name: event.name,
            partyType: event.partyType,
          ),
        );
      } else {
        emit(
          GetPartyListFailedState(
            message: jsonDecoded["message"]?.toString() ?? "Failed",
          ),
        );
      }
    } catch (error) {
      AppLog.d("The error of GetPartyListFailedState : $error");
      emit(const GetPartyListFailedState(message: "Something went wrong"));
    }
  }

  ///****************************************************
  Future<void> mapCreatePartyEvent(
    CreatePartyEvent event,
    Emitter<PartyState> emit,
  ) async {
    try {
      emit(const CreatePartyLoadingState());

      var response = await partyDao.createParty(body: event.body);

      dynamic jsonDecoded;
      try {
        jsonDecoded = jsonDecode(response.body);
      } catch (_) {
        jsonDecoded = null;
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        // API may return the party at root or inside "data"
        PartyListModel? party;
        final data = jsonDecoded is Map
            ? (jsonDecoded['data'] ?? jsonDecoded)
            : null;
        if (data is Map<String, dynamic> && data['id'] != null) {
          party = PartyListModel.fromJson(data);
        }

        emit(
          CreatePartySuccessState(
            party: party,
            message: _message(jsonDecoded) ?? "Party created successfully",
          ),
        );
      } else {
        emit(
          CreatePartyFailedState(
            message:
                _message(jsonDecoded) ??
                "Failed to create party (${response.statusCode})",
          ),
        );
      }
    } catch (error) {
      AppLog.d("The error of CreatePartyFailedState : $error");
      emit(const CreatePartyFailedState(message: "Something went wrong"));
    }
  }

  ///****************************************************
  Future<void> mapGetPartyByCodeEvent(
    GetPartyByCodeEvent event,
    Emitter<PartyState> emit,
  ) async {
    try {
      emit(const GetPartyByCodeLoadingState());

      var response = await partyDao.getPartyByCode(partyCode: event.partyCode);

      dynamic jsonDecoded;
      try {
        jsonDecoded = jsonDecode(response.body);
      } catch (_) {
        jsonDecoded = null;
      }

      final data = jsonDecoded is Map ? jsonDecoded['data'] : null;

      if (response.statusCode == 200 && data is Map<String, dynamic>) {
        emit(GetPartyByCodeSuccessState(party: PartyListModel.fromJson(data)));
      } else {
        emit(
          GetPartyByCodeFailedState(
            message:
                _message(jsonDecoded) ??
                "Couldn't load party details (${response.statusCode})",
          ),
        );
      }
    } catch (error) {
      AppLog.d("The error of GetPartyByCodeFailedState : $error");
      emit(const GetPartyByCodeFailedState(message: "Something went wrong"));
    }
  }

  ///****************************************************
  Future<void> mapUpdatePartyEvent(
    UpdatePartyEvent event,
    Emitter<PartyState> emit,
  ) async {
    try {
      emit(const UpdatePartyLoadingState());

      var response = await partyDao.updateParty(
        partyId: event.partyId,
        body: event.body,
      );

      dynamic jsonDecoded;
      try {
        jsonDecoded = jsonDecode(response.body);
      } catch (_) {
        jsonDecoded = null;
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        PartyListModel? party;
        final data = jsonDecoded is Map
            ? (jsonDecoded['data'] ?? jsonDecoded)
            : null;
        if (data is Map<String, dynamic> && data['id'] != null) {
          party = PartyListModel.fromJson(data);
        }

        emit(
          UpdatePartySuccessState(
            party: party,
            message: _message(jsonDecoded) ?? "Party updated successfully",
          ),
        );
      } else {
        emit(
          UpdatePartyFailedState(
            message:
                _message(jsonDecoded) ??
                "Failed to update party (${response.statusCode})",
          ),
        );
      }
    } catch (error) {
      AppLog.d("The error of UpdatePartyFailedState : $error");
      emit(const UpdatePartyFailedState(message: "Something went wrong"));
    }
  }

  /// Reads "message" / "error" / first of "errors" from the API response.
  String? _message(dynamic json) {
    if (json is! Map) return null;
    final m = json['message'] ?? json['error'];
    if (m is String && m.isNotEmpty) return m;
    if (m is Map && m['message'] != null) return m['message'].toString();
    final errors = json['errors'];
    if (errors is List && errors.isNotEmpty) {
      final first = errors.first;
      return first is Map
          ? (first['message'] ?? first['msg'])?.toString()
          : first.toString();
    }
    return null;
  }
}
