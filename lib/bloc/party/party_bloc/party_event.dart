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
