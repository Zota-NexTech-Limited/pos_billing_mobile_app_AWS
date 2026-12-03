part of 'login_bloc.dart';

sealed class LoginEvent extends Equatable {
  const LoginEvent();
  @override
  List<Object?> get props => [];
}

///********************************************************
/// Sign in (POST /auth/login)
class LoginSubmitEvent extends LoginEvent {
  final String email;
  final String password;

  /// Required – the store this session bills from.
  final String warehouseCode;

  const LoginSubmitEvent({
    required this.email,
    required this.password,
    required this.warehouseCode,
  });

  @override
  List<Object?> get props => [email, warehouseCode];
}
