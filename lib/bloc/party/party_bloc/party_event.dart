part of 'party_bloc.dart';

sealed class PartyEvent extends Equatable {
  const PartyEvent();
  @override
  List<Object> get props => [];
}


///********************************************************
/// Get Party List
class GetPartyListEvent extends PartyEvent {

  final int limit;
  final int offset;

  const GetPartyListEvent({
    required this.limit,
    required this.offset,
  });

  @override
  List<Object> get props => [limit, offset];
}


///********************************************************
/// Create Party
class CreatePartyEvent extends PartyEvent {

  final Map<String, dynamic> body;

  const CreatePartyEvent({required this.body});

  @override
  List<Object> get props => [body];
}


///********************************************************
/// Get Party By Code
class GetPartyByCodeEvent extends PartyEvent {

  final String partyCode;

  const GetPartyByCodeEvent({required this.partyCode});

  @override
  List<Object> get props => [partyCode];
}


///********************************************************
/// Update Party (PATCH)
class UpdatePartyEvent extends PartyEvent {

  final String partyId;
  final Map<String, dynamic> body;

  const UpdatePartyEvent({required this.partyId, required this.body});

  @override
  List<Object> get props => [partyId, body];
}
