part of 'authentication_bloc.dart';

sealed class AuthenticationEvent extends Equatable {
  const AuthenticationEvent();
  @override
  List<Object?> get props => [];
}


///********************************************************
/// App opened – restore the saved session (GET /auth/me + active store)
class AppStartedEvent extends AuthenticationEvent {
  const AppStartedEvent();
}


///********************************************************
/// Login succeeded
class LoggedInEvent extends AuthenticationEvent {

  final AuthSessionModel session;

  /// "Keep me signed in"
  final bool persist;

  const LoggedInEvent({required this.session, required this.persist});

  @override
  List<Object?> get props => [session.token, persist];
}


///********************************************************
/// User tapped Log out
class LogoutEvent extends AuthenticationEvent {
  const LogoutEvent();
}


///********************************************************
/// An API answered 401
class SessionExpiredEvent extends AuthenticationEvent {
  const SessionExpiredEvent();
}
