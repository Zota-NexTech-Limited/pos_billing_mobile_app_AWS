part of 'party_bloc.dart';

sealed class PartyState extends Equatable {
  const PartyState();
  @override
  List<Object> get props => [];
}

final class PartyInitial extends PartyState {

}


///********************************************************
/// Get Party List

class GetPartyListLoadingState extends PartyState {
  const GetPartyListLoadingState();

  @override
  List<Object> get props => [];
}

class GetPartyListSuccessState extends PartyState {

  final List<PartyListModel> partyList;
  final int limit;
  final int offset;
  final int count;

  const GetPartyListSuccessState({
    required this.partyList,
    required this.limit,
    required this.offset,
    required this.count,
  });

  /// count < limit  ->  this was the last page.
  bool get isLastPage => count < limit;

  @override
  List<Object> get props => [partyList, limit, offset, count];
}

class GetPartyListFailedState extends PartyState {

  final String message;

  const GetPartyListFailedState({required this.message});

  @override
  List<Object> get props => [message];
}
