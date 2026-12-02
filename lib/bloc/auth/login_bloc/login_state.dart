part of 'login_bloc.dart';

sealed class LoginState extends Equatable {
  const LoginState();
  @override
  List<Object?> get props => [];
}

final class LoginInitial extends LoginState {}

class LoginLoadingState extends LoginState {
  const LoginLoadingState();
}

class LoginSuccessState extends LoginState {

  final AuthSessionModel session;

  const LoginSuccessState({required this.session});

  @override
  List<Object?> get props => [session.token];
}

class LoginFailedState extends LoginState {

  final String message;

  const LoginFailedState({required this.message});

  @override
  List<Object?> get props => [message];
}
