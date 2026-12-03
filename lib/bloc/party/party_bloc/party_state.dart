part of 'party_bloc.dart';

sealed class PartyState extends Equatable {
  const PartyState();
  @override
  List<Object> get props => [];
}

final class PartyInitial extends PartyState {}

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

  /// The search this page answers – lets the screen drop pages of an older search.
  final String name;
  final String partyType;

  const GetPartyListSuccessState({
    required this.partyList,
    required this.limit,
    required this.offset,
    required this.count,
    this.name = '',
    this.partyType = '',
  });

  /// count < limit  ->  this was the last page.
  bool get isLastPage => count < limit;

  @override
  List<Object> get props => [partyList, limit, offset, count, name, partyType];
}

class GetPartyListFailedState extends PartyState {
  final String message;

  const GetPartyListFailedState({required this.message});

  @override
  List<Object> get props => [message];
}

///********************************************************
/// Create Party

class CreatePartyLoadingState extends PartyState {
  const CreatePartyLoadingState();

  @override
  List<Object> get props => [];
}

class CreatePartySuccessState extends PartyState {
  final PartyListModel? party;
  final String message;

  const CreatePartySuccessState({required this.party, required this.message});

  @override
  List<Object> get props => [message, if (party != null) party!];
}

class CreatePartyFailedState extends PartyState {
  final String message;

  const CreatePartyFailedState({required this.message});

  @override
  List<Object> get props => [message];
}

///********************************************************
/// Get Party By Code

class GetPartyByCodeLoadingState extends PartyState {
  const GetPartyByCodeLoadingState();

  @override
  List<Object> get props => [];
}

class GetPartyByCodeSuccessState extends PartyState {
  final PartyListModel party;

  const GetPartyByCodeSuccessState({required this.party});

  @override
  List<Object> get props => [party];
}

class GetPartyByCodeFailedState extends PartyState {
  final String message;

  const GetPartyByCodeFailedState({required this.message});

  @override
  List<Object> get props => [message];
}

///********************************************************
/// Update Party

class UpdatePartyLoadingState extends PartyState {
  const UpdatePartyLoadingState();

  @override
  List<Object> get props => [];
}

class UpdatePartySuccessState extends PartyState {
  final PartyListModel? party;
  final String message;

  const UpdatePartySuccessState({required this.party, required this.message});

  @override
  List<Object> get props => [message, if (party != null) party!];
}

class UpdatePartyFailedState extends PartyState {
  final String message;

  const UpdatePartyFailedState({required this.message});

  @override
  List<Object> get props => [message];
}
