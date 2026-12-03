part of 'authentication_bloc.dart';

sealed class AuthenticationState extends Equatable {
  const AuthenticationState();
  @override
  List<Object?> get props => [];
}

/// Splash – checking the saved session / loading the active store.
final class AuthCheckingState extends AuthenticationState {
  const AuthCheckingState();
}

final class AuthenticatedState extends AuthenticationState {
  final AuthSessionModel session;

  const AuthenticatedState({required this.session});

  @override
  List<Object?> get props => [
    session.token,
    session.activeWarehouseId,
    session.warehouseName,
  ];
}

/// Show the login screen. [message] = why (logged out, session expired …).
final class UnauthenticatedState extends AuthenticationState {
  final String? message;

  const UnauthenticatedState({this.message});

  @override
  List<Object?> get props => [message];
}

/// Session or store couldn't be loaded (network …) – Retry or Back to login, like the web.
final class AuthFailedState extends AuthenticationState {
  final String title;
  final String message;

  const AuthFailedState({required this.title, required this.message});

  @override
  List<Object?> get props => [title, message];
}
